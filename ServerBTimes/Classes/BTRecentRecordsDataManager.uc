// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTRecentRecordsDataManager extends BTDataManagerBase
    dependson(BTClient_ClientReplication)
    dependson(BTServer_RecentRecordsData)
    dependson(BTServer_RecordsData);

const PlayerHistoryLimit = 5;
const LostRecordDetailLimit = 5;
const PageRowsPerTick = 32;
const PageRowsPerClientPerTick = 8;
const PageSendInterval = 0.10;

struct sSubscriber
{
    var BTClient_ClientReplication Client;
    var int SubscriptionId, TopCursor, PersonalCursor, PageRowsRemaining;
    var bool bTopOnly, bStarted;
};

var private MutBestTimes BT;
var private BTServer_RecentRecordsData History;
var private array<sSubscriber> Subscribers;
var private int NextSubscriber;
var private int PlayerHistoryBuckets[1024];
var private array<int> NextPlayerHistory;
var private bool bSendingPages;

final function Init(string suffix)
{
    local int i, attempt;

    BT = MutBestTimes(Owner);
    DataFileName = default.DataFileName $ suffix;
    while (true) {
        History = Level.Game.LoadDataObject(class'BTServer_RecentRecordsData', DataFileName, DataFileName);
        if (History != none && History.IsCompatible()) {
            break;
        }
        if (History == none && !PackageExists(Level.Game, DataFileName)) {
            History = Level.Game.CreateDataObject(class'BTServer_RecentRecordsData', DataFileName, DataFileName);
            break;
        }
        ++attempt;
        Warn("Incompatible recent records package" @ DataFileName @ "using" @ default.DataFileName $ suffix $ "_History" $ attempt);
        DataFileName = default.DataFileName $ suffix $ "_History" $ attempt;
    }
    if (History != none && History.RingCapacity <= 0) {
        // Keep the stored cap stable so saved ring offsets still work after an upgrade.
        History.RingCapacity = class'BTClient_ClientReplication'.static.GetRecentRecordLimit();
    }
    if (History != none) {
        if (History.NeedsEntryMigration()) {
            ConvertSavedEntries();
        }
        if (History.SavedMedalsVersion < class'BTServer_RecordsData'.static.GetMedalsVersion()) {
            for (i = 0; i < History.TopEntries.Length; ++i) {
                History.TopEntries[i].Flags = class'BTServer_RecordsData'.static.ClearAwardedMedalFlags(History.TopEntries[i].Flags);
            }
            for (i = 0; i < History.PersonalEntries.Length; ++i) {
                History.PersonalEntries[i].Flags = class'BTServer_RecordsData'.static.ClearAwardedMedalFlags(History.PersonalEntries[i].Flags);
            }
            History.SavedMedalsVersion = class'BTServer_RecordsData'.static.GetMedalsVersion();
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

private function PrepareLegacyPlayerNames(out array<string> names)
{
    local int i;

    names.Length = BT.PDat.Player.Length;
    for (i = 0; i < names.Length; ++i) {
        names[i] = Caps(class'GameInfo'.static.StripColor(BT.PDat.Player[i].PLName));
    }
}

private function BTServer_RecentRecordsData.sRecentRecord ConvertLegacyEntry(
    BTServer_RecentRecordsData.sLegacyRecord legacy,
    out array<string> names)
{
    local BTServer_RecentRecordsData.sRecentRecord entry;
    local int i, mapIndex, slot, playerId, recordOwner, matchCount;
    local string playerName;

    entry.Sequence = legacy.Sequence;
    entry.Rank = legacy.Rank;
    entry.Flags = legacy.Flags;
    entry.MapName = legacy.MapName;
    entry.RecordTime = legacy.RecordTime;
    entry.TimeDelta = legacy.TimeDelta;
    entry.Rating = legacy.Rating;
    entry.RecordedAt = legacy.RecordedAt;
    if (entry.RecordedAt == 0) {
        entry.RecordedAt = class'BTUnixTime'.static.ImportPackedDate(legacy.Date);
    }

    playerName = Caps(class'GameInfo'.static.StripColor(legacy.PlayerName));
    mapIndex = BT.RDat.FindRecord(entry.MapName);
    entry.MapId = mapIndex + 1;
    if (mapIndex >= 0) {
        slot = FindTimeStart(BT.RDat.Rec[mapIndex].PSRL, entry.RecordTime - 0.0015);
        for (i = slot; i < BT.RDat.Rec[mapIndex].PSRL.Length; ++i) {
            if (BT.RDat.Rec[mapIndex].PSRL[i].SRT > entry.RecordTime + 0.0015) {
                break;
            }
            playerId = BT.RDat.Rec[mapIndex].PSRL[i].PLs;
            if (playerId <= 0 || playerId > names.Length) {
                continue;
            }
            if (playerName != "" && names[playerId - 1] == playerName) {
                if (entry.PlayerId != 0 && entry.PlayerId != playerId) {
                    entry.PlayerId = 0;
                    return entry;
                }
                entry.PlayerId = playerId;
            }
            if (entry.RecordedAt != 0 && BT.RDat.Rec[mapIndex].PSRL[i].RecordedAt == entry.RecordedAt
                && BT.RDat.Rec[mapIndex].PSRL[i].SRT == entry.RecordTime) {
                recordOwner = playerId;
                ++matchCount;
            }
        }
        if (entry.PlayerId != 0) {
            return entry;
        }
        if (matchCount == 1) {
            entry.PlayerId = recordOwner;
            return entry;
        }
    }

    if (playerName != "") {
        for (i = 0; i < names.Length; ++i) {
            if (names[i] == playerName) {
                if (entry.PlayerId != 0) {
                    entry.PlayerId = 0;
                    return entry;
                }
                entry.PlayerId = i + 1;
            }
        }
    }
    return entry;
}

private function ConvertSavedEntries()
{
    local array<string> names;
    local int i;

    if (History.TopRecords.Length != 0 || History.PersonalRecords.Length != 0) {
        PrepareLegacyPlayerNames(names);
        History.TopEntries.Length = History.TopRecords.Length;
        History.PersonalEntries.Length = History.PersonalRecords.Length;
        for (i = 0; i < History.TopRecords.Length; ++i) {
            History.TopEntries[i] = ConvertLegacyEntry(History.TopRecords[i], names);
        }
        for (i = 0; i < History.PersonalRecords.Length; ++i) {
            History.PersonalEntries[i] = ConvertLegacyEntry(History.PersonalRecords[i], names);
        }
    }

    History.FinishEntryMigration();
    MarkDirty();
}

final function ImportLegacyTopRecords(out array<BTServer_RecentRecordsData.sLegacyRecord> legacy)
{
    local array<BTServer_RecentRecordsData.sRecentRecord> current, imported;
    local array<string> names;
    local int i, j, count;

    if (legacy.Length == 0) {
        return;
    }

    PrepareLegacyPlayerNames(names);
    imported.Length = legacy.Length;
    for (i = 0; i < legacy.Length; ++i) {
        imported[i] = ConvertLegacyEntry(legacy[i], names);
    }
    count = Min(History.RingCapacity, History.TopEntries.Length);
    current.Length = count;
    for (i = 0; i < count; ++i) {
        current[i] = History.TopEntries[(History.TopCount - 1 - i) % History.RingCapacity];
    }
    // The existing feed is newer than the undated config entries.
    for (i = imported.Length - 1; i >= 0; --i) {
        for (j = 0; j < current.Length; ++j) {
            if (imported[i].MapName ~= current[j].MapName && imported[i].PlayerId != 0
                && imported[i].PlayerId == current[j].PlayerId
                && Abs(imported[i].RecordTime - current[j].RecordTime) < 0.0015) {
                imported.Remove(i, 1);
                break;
            }
        }
    }

    count = imported.Length;
    if (count == 0) {
        return;
    }

    History.TopCount = 0;
    History.TopEntries.Length = 0;
    for (i = 0; i < count; ++i) {
        imported[i].Sequence = i + 1;
        AppendTopRecord(imported[i]);
    }
    for (i = current.Length - 1; i >= 0; --i) {
        current[i].Sequence += count;
        AppendTopRecord(current[i]);
    }
    for (i = 0; i < History.PersonalEntries.Length; ++i) {
        History.PersonalEntries[i].Sequence += count;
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

    count = Min(limit, History.TopEntries.Length);
    rows.Length = count;
    for (i = 0; i < count; ++i) {
        rows[i] = MakeClientRow(History.TopEntries[(History.TopCount - 1 - i) % History.RingCapacity]);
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

private function AppendTopRecord(BTServer_RecentRecordsData.sRecentRecord entry)
{
    History.TopEntries[History.TopCount % History.RingCapacity] = entry;
    ++History.TopCount;
}

final function AddRecord(BTServer_RecentRecordsData.sRecentRecord entry, optional float previousTime, optional float previousLeadTime)
{
    local int slot, evictedSequence;

    if (History == none) {
        return;
    }

    AddRecentSetRecordToPlayer(entry.PlayerId, entry.MapName, entry.RecordTime);
    ++History.LastSequence;
    entry.Sequence = History.LastSequence;

    // Separate rings keep the #1 feed deep enough on a busy server.
    if (entry.Rank == 1) {
        slot = History.TopCount % History.RingCapacity;
        if (slot < History.TopEntries.Length) {
            evictedSequence = History.TopEntries[slot].Sequence;
        }
        AppendTopRecord(entry);
    } else {
        slot = History.PersonalCount % History.RingCapacity;
        if (slot < History.PersonalEntries.Length) {
            evictedSequence = History.PersonalEntries[slot].Sequence;
        }
        History.PersonalEntries[slot] = entry;
        ++History.PersonalCount;
    }
    MarkDirty();

    if (Subscribers.Length != 0) {
        BroadcastRecord(MakeClientRow(entry), true, evictedSequence);
        if (previousTime > 0) {
            RefreshMatchingRows(History.TopEntries, entry.MapName, entry.PlayerId, previousTime);
            RefreshMatchingRows(History.PersonalEntries, entry.MapName, entry.PlayerId, previousTime);
        }
        if (entry.Rank == 1 && previousLeadTime > entry.RecordTime) {
            RefreshMatchingRows(History.TopEntries, entry.MapName, 0, previousLeadTime);
        }
    }
}

private function int FindTimeStart(out array<BTServer_RecordsData.sSoloRecord> records, float time)
{
    local int lower, upper, middle;

    upper = records.Length;
    while (lower < upper) {
        middle = lower + (upper - lower)/2;
        if (records[middle].SRT < time) {
            lower = middle + 1;
        } else {
            upper = middle;
        }
    }
    return lower;
}

private function BTClient_ClientReplication.sRecentRecordRow MakeClientRow(out BTServer_RecentRecordsData.sRecentRecord entry)
{
    local BTClient_ClientReplication.sRecentRecordRow row;
    local int playerIndex, mapIndex, slot;

    row.Sequence = entry.Sequence;
    row.PlayerId = entry.PlayerId;
    row.Rank = entry.Rank;
    row.MapName = entry.MapName;
    row.RecordTime = entry.RecordTime;
    row.TimeDelta = entry.TimeDelta;
    row.Rating = entry.Rating;
    row.RecordedAt = entry.RecordedAt;
    row.Flags = class'BTServer_RecordsData'.static.GetPublicRecordFlags(entry.Flags) & ~0x08; // Ghost availability is live.
    row.MedalMask = class'BTServer_RecordsData'.static.GetEarnedMedalMask(entry.Flags);

    playerIndex = entry.PlayerId - 1;
    if (playerIndex < 0 || playerIndex >= BT.PDat.Player.Length) {
        row.PlayerName = "Unknown player";
        return row;
    }
    row.PlayerName = BT.PDat.Player[playerIndex].PLName;
    row.CountryCode = BT.PDat.Player[playerIndex].IpCountry;

    mapIndex = entry.MapId - 1;
    if (mapIndex < 0 || mapIndex >= BT.RDat.Rec.Length || !(BT.RDat.Rec[mapIndex].TMN ~= entry.MapName)) {
        mapIndex = BT.RDat.FindRecord(entry.MapName);
        entry.MapId = mapIndex + 1;
    }
    if (mapIndex >= 0) {
        slot = FindTimeStart(BT.RDat.Rec[mapIndex].PSRL, entry.RecordTime);
        while (slot < BT.RDat.Rec[mapIndex].PSRL.Length && BT.RDat.Rec[mapIndex].PSRL[slot].SRT == entry.RecordTime) {
            if (BT.RDat.Rec[mapIndex].PSRL[slot].PLs == entry.PlayerId) {
                row.Flags = class'BTServer_RecordsData'.static.GetPublicRecordFlags(BT.RDat.Rec[mapIndex].PSRL[slot].Flags);
                row.MedalMask = class'BTMedals'.static.GetDisplayMask(BT.RDat, mapIndex, slot);
                break;
            }
            ++slot;
        }
    }
    return row;
}

final function RefreshRecordGhost(int mapIndex, int recordIndex)
{
    local int playerId;
    local float recordTime;
    local string mapName;

    if (History == none || Subscribers.Length == 0) {
        return;
    }

    mapName = BT.RDat.Rec[mapIndex].TMN;
    playerId = BT.RDat.Rec[mapIndex].PSRL[recordIndex].PLs;
    recordTime = BT.RDat.Rec[mapIndex].PSRL[recordIndex].SRT;
    RefreshMatchingRows(History.TopEntries, mapName, playerId, recordTime);
    RefreshMatchingRows(History.PersonalEntries, mapName, playerId, recordTime);
}

private function RefreshMatchingRows(
    out array<BTServer_RecentRecordsData.sRecentRecord> entries,
    string mapName,
    int playerId,
    float time)
{
    local int i;

    for (i = 0; i < entries.Length; ++i) {
        if ((playerId == 0 || entries[i].PlayerId == playerId) && entries[i].RecordTime == time && entries[i].MapName ~= mapName) {
            BroadcastRecord(MakeClientRow(entries[i]));
        }
    }
}

private function int GetRecentRecordsTotal(bool bTopOnly)
{
    if (History == none) {
        return 0;
    }
    if (bTopOnly) {
        return History.TopEntries.Length;
    }

    return History.TopEntries.Length + History.PersonalEntries.Length;
}

private function BroadcastRecord(
    BTClient_ClientReplication.sRecentRecordRow row,
    optional bool bNewRecord,
    optional int evictedSequence)
{
    local int i, total, topTotal, subscriberTotal;
    local bool bTopRecord;

    bTopRecord = row.Rank == 1;
    if (bNewRecord) {
        total = GetRecentRecordsTotal(false);
        topTotal = GetRecentRecordsTotal(true);
    }

    for (i = Subscribers.Length - 1; i >= 0; --i) {
        if (Subscribers[i].Client == none || Subscribers[i].Client.bDeleteMe) {
            Subscribers.Remove(i, 1);
        } else if (Subscribers[i].bStarted && (!Subscribers[i].bTopOnly || bTopRecord)) {
            subscriberTotal = total;
            if (Subscribers[i].bTopOnly) {
                subscriberTotal = topTotal;
            }
            Subscribers[i].Client.ClientUpdateRecentRecord(Subscribers[i].SubscriptionId, row, subscriberTotal, evictedSequence);
        }
    }
}

final function QueryRecentRecords(BTClient_ClientReplication client, int subscriptionId, bool bTopOnly, bool bUnsubscribe)
{
    local int i;

    if (client == none || client.bDeleteMe) {
        return;
    }

    i = FindSubscriber(client);
    if (bUnsubscribe) {
        if (i < Subscribers.Length && Subscribers[i].SubscriptionId == subscriptionId) {
            Subscribers.Remove(i, 1);
        }
        return;
    }

    if (i == Subscribers.Length) {
        Subscribers.Length = i + 1;
        Subscribers[i].Client = client;
    }
    if (Subscribers[i].SubscriptionId != subscriptionId) {
        Subscribers[i].SubscriptionId = subscriptionId;
        Subscribers[i].bTopOnly = bTopOnly;
        Subscribers[i].bStarted = false;
    } else if (Subscribers[i].PageRowsRemaining > 0) {
        return;
    }

    Subscribers[i].PageRowsRemaining = Max(1, BT.MaxRankedPlayers);
    if (!bSendingPages) {
        bSendingPages = true;
        SetTimer(PageSendInterval, true);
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

    budget = PageRowsPerTick;
    while (budget > 0 && visited < Subscribers.Length) {
        if (NextSubscriber >= Subscribers.Length) {
            NextSubscriber = 0;
        }
        for (rowsSent = 0; rowsSent < PageRowsPerClientPerTick && budget > 0
            && Subscribers[NextSubscriber].PageRowsRemaining > 0; ++rowsSent) {
            SendNextPageRow(Subscribers[NextSubscriber]);
            --budget;
        }
        bMoreWork = bMoreWork || Subscribers[NextSubscriber].PageRowsRemaining > 0;
        ++NextSubscriber;
        ++visited;
    }
    if (visited >= Subscribers.Length && !bMoreWork) {
        bSendingPages = false;
        SetTimer(0.0, false);
    }
}

private function SendNextPageRow(out sSubscriber subscriber)
{
    local bool bTop, bPersonal;
    local int topSlot, personalSlot;

    if (!subscriber.bStarted) {
        subscriber.bStarted = true;
        if (History != none) {
            subscriber.TopCursor = History.TopCount;
            subscriber.PersonalCursor = History.PersonalCount;
        }
        subscriber.Client.ClientBeginRecentRecords(subscriber.SubscriptionId, BT.GetCurrentTimestamp());
    }

    if (History != none) {
        bTop = subscriber.TopCursor > History.TopCount - History.TopEntries.Length;
        bPersonal = !subscriber.bTopOnly
            && subscriber.PersonalCursor > History.PersonalCount - History.PersonalEntries.Length;
        if (bTop) {
            topSlot = (subscriber.TopCursor - 1) % History.RingCapacity;
        }
        if (bPersonal) {
            personalSlot = (subscriber.PersonalCursor - 1) % History.RingCapacity;
        }
    }

    if (bTop && (!bPersonal || History.TopEntries[topSlot].Sequence > History.PersonalEntries[personalSlot].Sequence)) {
        subscriber.Client.ClientAddRecentRecord(subscriber.SubscriptionId, MakeClientRow(History.TopEntries[topSlot]));
        --subscriber.TopCursor;
        --subscriber.PageRowsRemaining;
    } else if (bPersonal) {
        subscriber.Client.ClientAddRecentRecord(subscriber.SubscriptionId, MakeClientRow(History.PersonalEntries[personalSlot]));
        --subscriber.PersonalCursor;
        --subscriber.PageRowsRemaining;
    } else {
        subscriber.PageRowsRemaining = 0;
    }

    if (subscriber.PageRowsRemaining == 0) {
        subscriber.Client.ClientEndRecentRecords(subscriber.SubscriptionId, GetRecentRecordsTotal(subscriber.bTopOnly));
    }
}

defaultproperties
{
    DataFileName="BestTimes_RecentRecordsData"
    RemoteRole=ROLE_None
}
