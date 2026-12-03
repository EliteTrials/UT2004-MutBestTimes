// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTRecentRecordsDataManager extends BTDataManagerBase
    dependson(BTClient_ClientReplication)
    dependson(BTServer_RecentRecordsData);

const PlayerHistoryLimit = 5;
const LostRecordDetailLimit = 5;
const SnapshotRowsPerTick = 32;
const SnapshotRowsPerClientPerTick = 8;
const SnapshotInterval = 0.10;

struct sSubscriber
{
    var BTClient_ClientReplication Client;
    var int SubscriptionId, TopCursor, PersonalCursor;
    var bool bSendingSnapshot, bStarted;
};

var private BTServer_RecentRecordsData History;
var private array<sSubscriber> Subscribers;
var private int NextSubscriber;
var private int PlayerHistoryBuckets[1024];
var private array<int> NextPlayerHistory;
var private bool bPumpingSnapshots;

final function Init()
{
    local int i;

    History = Level.Game.LoadDataObject(class'BTServer_RecentRecordsData', DataFileName, DataFileName);
    if (History == none) {
        History = Level.Game.CreateDataObject(class'BTServer_RecentRecordsData', DataFileName, DataFileName);
    }
    if (History != none && History.RingCapacity <= 0) {
        // Keep the stored cap stable so saved ring offsets still work after an upgrade.
        History.RingCapacity = class'BTClient_ClientReplication'.static.GetRecentRecordLimit();
    }
    if (History != none) {
        if (!History.bUnixDatesMigrated) {
            for (i = 0; i < History.TopRecords.Length; ++i) {
                History.TopRecords[i].RecordedAt = class'BTUnixTime'.static.ImportPackedDate(History.TopRecords[i].Date);
                History.TopRecords[i].Date = 0;
            }
            for (i = 0; i < History.PersonalRecords.Length; ++i) {
                History.PersonalRecords[i].RecordedAt = class'BTUnixTime'.static.ImportPackedDate(History.PersonalRecords[i].Date);
                History.PersonalRecords[i].Date = 0;
            }
            History.bUnixDatesMigrated = true;
            MarkDirty();
        }
        NextPlayerHistory.Length = History.PlayerHistories.Length;
        for (i = 0; i < History.PlayerHistories.Length; ++i) {
            LinkPlayerHistory(i, GetPlayerHistoryBucket(History.PlayerHistories[i].PlayerId));
        }
    }
}

final function bool NeedsLegacyImport()
{
    return History != none && !History.bLegacyImported;
}

final function FinishLegacyImport()
{
    History.bLegacyImported = true;
    MarkDirty();
}

final function bool NeedsLegacyLostImport()
{
    return History != none && !History.bLegacyLostRecordsImported;
}

final function FinishLegacyLostImport()
{
    History.bLegacyLostRecordsImported = true;
    MarkDirty();
}

final function AddLostRecord(int playerId, BTServer_RecentRecordsData.sLostRecord record)
{
    local int index;

    if (History == none || playerId <= 0) {
        return;
    }

    index = FindPendingLostRecords(playerId);
    if (index == History.PendingLostRecords.Length || History.PendingLostRecords[index].PlayerId != playerId) {
        History.PendingLostRecords.Insert(index, 1);
        History.PendingLostRecords[index].PlayerId = playerId;
    }

    ++History.PendingLostRecords[index].Count;
    if (record.MapName != "") {
        History.PendingLostRecords[index].Records.Insert(0, 1);
        History.PendingLostRecords[index].Records[0] = record;
        if (History.PendingLostRecords[index].Records.Length > LostRecordDetailLimit) {
            History.PendingLostRecords[index].Records.Length = LostRecordDetailLimit;
        }
    }
    MarkDirty();
}

final function int ConsumeLostRecords(int playerId, out array<BTServer_RecentRecordsData.sLostRecord> records)
{
    local int index, count;

    records.Length = 0;
    if (History == none || History.PendingLostRecords.Length == 0) {
        return 0;
    }

    index = FindPendingLostRecords(playerId);
    if (index == History.PendingLostRecords.Length || History.PendingLostRecords[index].PlayerId != playerId) {
        return 0;
    }

    records = History.PendingLostRecords[index].Records;
    count = History.PendingLostRecords[index].Count;
    History.PendingLostRecords.Remove(index, 1);
    MarkDirty();
    return count;
}

private function int FindPendingLostRecords(int playerId)
{
    local int lower, upper, mid;

    upper = History.PendingLostRecords.Length;
    while (lower < upper) {
        mid = lower + (upper - lower)/2;
        if (History.PendingLostRecords[mid].PlayerId < playerId) {
            lower = mid + 1;
        } else {
            upper = mid;
        }
    }
    return lower;
}

final function ImportLegacyTopRecords(out array<BTClient_ClientReplication.sRecentRecordRow> legacy)
{
    local array<BTClient_ClientReplication.sRecentRecordRow> current;
    local int i, j, count;

    if (legacy.Length == 0) {
        return;
    }

    GetRecentTopRecords(current, History.RingCapacity);
    // The existing feed is newer than the undated config entries.
    for (i = legacy.Length - 1; i >= 0; --i) {
        for (j = 0; j < current.Length; ++j) {
            if (legacy[i].MapName ~= current[j].MapName
                && legacy[i].PlayerName ~= class'GameInfo'.static.StripColor(current[j].PlayerName)
                && Abs(legacy[i].RecordTime - current[j].RecordTime) < 0.0015) {
                legacy.Remove(i, 1);
                break;
            }
        }
    }

    count = legacy.Length;
    if (count == 0) {
        return;
    }

    History.TopCount = 0;
    History.TopRecords.Length = 0;
    for (i = 0; i < count; ++i) {
        legacy[i].Sequence = i + 1;
        AppendTopRecord(legacy[i]);
    }
    for (i = current.Length - 1; i >= 0; --i) {
        current[i].Sequence += count;
        AppendTopRecord(current[i]);
    }
    for (i = 0; i < History.PersonalRecords.Length; ++i) {
        History.PersonalRecords[i].Sequence += count;
    }
    if (History.LastWebsiteSequence > 0) {
        History.LastWebsiteSequence += count;
    }
    History.LastSequence += count;
}

final function GetRecentTopRecords(out array<BTClient_ClientReplication.sRecentRecordRow> rows, int limit)
{
    local int i, count;

    rows.Length = 0;
    if (History == none) {
        return;
    }

    count = Min(limit, History.TopRecords.Length);
    rows.Length = count;
    for (i = 0; i < count; ++i) {
        rows[i] = History.TopRecords[(History.TopCount - 1 - i) % History.RingCapacity];
    }
}

final function bool NeedsWebsiteUpdate()
{
    return History != none && History.LastSequence > History.LastWebsiteSequence;
}

final function MarkWebsiteUpdated()
{
    if (NeedsWebsiteUpdate()) {
        History.LastWebsiteSequence = History.LastSequence;
        MarkDirty();
    }
}

final function GetPlayerRecentRecords(int playerId, out array<BTServer_RecentRecordsData.sPlayerRecord> rows)
{
    local int index;

    rows.Length = 0;
    if (History != none && playerId > 0) {
        index = FindPlayerHistory(playerId);
        if (index >= 0) {
            rows = History.PlayerHistories[index].Records;
        }
    }
}

final function AddRecentSetRecordToPlayer(int playerId, string mapName, float recordTime)
{
    local int index;
    local BTServer_RecentRecordsData.sPlayerRecord record;

    if (History == none || playerId <= 0) {
        return;
    }

    index = FindPlayerHistory(playerId);
    if (index < 0) {
        index = History.PlayerHistories.Length;
        History.PlayerHistories.Length = index + 1;
        NextPlayerHistory.Length = index + 1;
        History.PlayerHistories[index].PlayerId = playerId;
        LinkPlayerHistory(index, GetPlayerHistoryBucket(playerId));
    }

    record.MapName = mapName;
    record.RecordTime = recordTime;
    History.PlayerHistories[index].Records.Insert(0, 1);
    History.PlayerHistories[index].Records[0] = record;
    if (History.PlayerHistories[index].Records.Length > PlayerHistoryLimit) {
        History.PlayerHistories[index].Records.Length = PlayerHistoryLimit;
    }
    MarkDirty();
}

private function int GetPlayerHistoryBucket(int playerId)
{
    return playerId & (ArrayCount(PlayerHistoryBuckets) - 1);
}

private function LinkPlayerHistory(int index, int bucket)
{
    NextPlayerHistory[index] = PlayerHistoryBuckets[bucket];
    PlayerHistoryBuckets[bucket] = index + 1;
}

private function int FindPlayerHistory(int playerId)
{
    local int index;

    index = PlayerHistoryBuckets[GetPlayerHistoryBucket(playerId)] - 1;
    while (index >= 0 && History.PlayerHistories[index].PlayerId != playerId) {
        index = NextPlayerHistory[index] - 1;
    }

    return index;
}

private function AppendTopRecord(BTClient_ClientReplication.sRecentRecordRow row)
{
    History.TopRecords[History.TopCount % History.RingCapacity] = row;
    ++History.TopCount;
}

final function AddRecord(BTClient_ClientReplication.sRecentRecordRow row, optional int playerId)
{
    local int i, slot;

    if (History == none) {
        return;
    }

    AddRecentSetRecordToPlayer(playerId, row.MapName, row.RecordTime);
    ++History.LastSequence;
    row.Sequence = History.LastSequence;

    // Separate rings keep the #1 feed deep enough on a busy server.
    if (row.Rank == 1) {
        AppendTopRecord(row);
    } else {
        slot = History.PersonalCount % History.RingCapacity;
        History.PersonalRecords[slot] = row;
        ++History.PersonalCount;
    }
    MarkDirty();

    for (i = Subscribers.Length - 1; i >= 0; --i) {
        if (Subscribers[i].Client == none || Subscribers[i].Client.bDeleteMe) {
            Subscribers.Remove(i, 1);
        } else if (Subscribers[i].bStarted) {
            Subscribers[i].Client.ClientAddRecentRecord(Subscribers[i].SubscriptionId, row);
        }
    }
}

final function SetSubscription(BTClient_ClientReplication client, bool bSubscribe, int subscriptionId)
{
    local int i;

    if (client == none || client.bDeleteMe) {
        return;
    }

    i = FindSubscriber(client);
    if (!bSubscribe) {
        if (i < Subscribers.Length && Subscribers[i].SubscriptionId == subscriptionId) {
            Subscribers.Remove(i, 1);
        }
        return;
    }
    if (i < Subscribers.Length && Subscribers[i].SubscriptionId == subscriptionId) {
        return;
    }

    if (i == Subscribers.Length) {
        Subscribers.Length = i + 1;
    }
    Subscribers[i].Client = client;
    Subscribers[i].SubscriptionId = subscriptionId;
    Subscribers[i].bStarted = false;
    Subscribers[i].bSendingSnapshot = true;
    if (!bPumpingSnapshots) {
        bPumpingSnapshots = true;
        SetTimer(SnapshotInterval, true);
    }
}

final function RemoveSubscriber(BTClient_ClientReplication client)
{
    local int i;

    i = FindSubscriber(client);
    if (i < Subscribers.Length) {
        Subscribers.Remove(i, 1);
    }
}

private function int FindSubscriber(BTClient_ClientReplication client)
{
    local int i;

    for (i = 0; i < Subscribers.Length; ++i) {
        if (Subscribers[i].Client == client) {
            break;
        }
    }
    return i;
}

event Timer()
{
    local int i, budget, visited, rowsSent;
    local bool bMoreWork;

    for (i = Subscribers.Length - 1; i >= 0; --i) {
        if (Subscribers[i].Client == none || Subscribers[i].Client.bDeleteMe) {
            Subscribers.Remove(i, 1);
        }
    }

    budget = SnapshotRowsPerTick;
    while (budget > 0 && visited < Subscribers.Length) {
        if (NextSubscriber >= Subscribers.Length) {
            NextSubscriber = 0;
        }
        for (rowsSent = 0; rowsSent < SnapshotRowsPerClientPerTick && budget > 0
            && Subscribers[NextSubscriber].bSendingSnapshot; ++rowsSent) {
            SendNextSnapshotRow(Subscribers[NextSubscriber]);
            --budget;
        }
        bMoreWork = bMoreWork || Subscribers[NextSubscriber].bSendingSnapshot;
        ++NextSubscriber;
        ++visited;
    }
    if (visited >= Subscribers.Length && !bMoreWork) {
        bPumpingSnapshots = false;
        SetTimer(0.0, false);
    }
}

private function SendNextSnapshotRow(out sSubscriber subscriber)
{
    local bool bTop, bPersonal;
    local int serverTimestamp;
    local MutBestTimes mutator;
    local BTClient_ClientReplication.sRecentRecordRow topRow, personalRow;

    if (!subscriber.bStarted) {
        subscriber.bStarted = true;
        if (History != none) {
            subscriber.TopCursor = History.TopCount;
            subscriber.PersonalCursor = History.PersonalCount;
        }
        mutator = MutBestTimes(Owner);
        if (mutator != none) {
            serverTimestamp = mutator.GetCurrentTimestamp();
        }
        subscriber.Client.ClientBeginRecentRecords(subscriber.SubscriptionId, serverTimestamp);
    }

    if (History != none) {
        bTop = subscriber.TopCursor > History.TopCount - History.TopRecords.Length;
        bPersonal = subscriber.PersonalCursor > History.PersonalCount - History.PersonalRecords.Length;
        if (bTop) {
            topRow = History.TopRecords[(subscriber.TopCursor - 1) % History.RingCapacity];
        }
        if (bPersonal) {
            personalRow = History.PersonalRecords[(subscriber.PersonalCursor - 1) % History.RingCapacity];
        }
    }

    if (bTop && (!bPersonal || topRow.Sequence > personalRow.Sequence)) {
        subscriber.Client.ClientAddRecentRecord(subscriber.SubscriptionId, topRow);
        --subscriber.TopCursor;
    } else if (bPersonal) {
        subscriber.Client.ClientAddRecentRecord(subscriber.SubscriptionId, personalRow);
        --subscriber.PersonalCursor;
    } else {
        subscriber.bSendingSnapshot = false;
        subscriber.Client.ClientEndRecentRecords(subscriber.SubscriptionId);
    }
}

defaultproperties
{
    DataFileName="BestTimes_RecentRecordsData"
    RemoteRole=ROLE_None
}
