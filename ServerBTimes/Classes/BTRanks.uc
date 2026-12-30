// Copyright 2014-2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTRanks extends Info
    dependson(BTServer_RankingsDataCache);

const MAX_MAP_RECORDS = 15;
const MAX_RANKED_RECORDS = 15;
const MIN_PLAYER_RECORDS = 10;

var BTRanksList
	OverallTopList,
	QuarterlyTopList,
	DailyTopList;

var private MutBestTimes BT;
var protected BTServer_PlayersData PDat;
var protected BTServer_RecordsData RDat;

const MaxWorkSteps = 96;
const MaxPlayerPublicationsPerTick = 12;
const MaxRankingNoticesPerTick = 4;

struct RankedRecord
{
    var int MapIndex, Slot, Day;
    var float Points, Time;
    var bool bRanked, bLeading;
};

struct MapCalibration
{
    var float Mean, StdDev, MedianScore, LeadTime;
    var bool bRanked;
    var int NextSlot; // Zero when no full-map scan is queued.
};

struct PlayerUpdate
{
    var int Count[3], Leads[3];
    var float Points[3];
};

var private transient array<RankedRecord> RecordCache;
var private transient array<int> FreeRecordHandles;
var private transient int RecordHandlesUsed;
var private transient array<MapCalibration> Calibrations;
var private transient array<int> PendingMaps, PendingPlayers;
// On 3374, dynamic bool array writes failed to suppress duplicate player scans.
var private transient array<byte> PlayerQueued;
var private transient int PlayerCursor, PlayerHead, RefreshCursor;
var private transient int Today, FirstOfYear, NextYear, FirstOfMonth, NextMonth;
var private transient int InactivityDays;
var private transient PlayerUpdate Totals;
var private transient bool bPublishPending, bQualificationPending, bRankingsCacheDirty, bRankingsCacheBlocked;
var private transient int PublishedPlayerCount;
var private transient Controller RankUpdateCursor;

// Don't need to call CheckReplacement.
event PreBeginPlay();
event PostBeginPlay()
{
    BT = MutBestTimes(Owner);
    PDat = BT.PDat;
    RDat = BT.RDat;
    Disable('Tick');
}

private function CacheRecords(bool bRecalculate)
{
    local int mapIndex, rankedRecords;
    local bool bUseSavedPoints;

    BT.MRI.RecordsCount = 0;
    ++BT.MedalTarget.Revision;
    Calibrations.Length = RDat.Rec.Length;
    for (mapIndex = 0; mapIndex < RDat.Rec.Length; ++mapIndex) {
        if (RDat.IsRankedMap(mapIndex)) {
            rankedRecords += RDat.BoardCount(mapIndex);
        }
    }
    PDat.GroupPlayerIds.Length = 0;
    if (RDat.HasRoster()) {
        PDat.GroupPlayerIds.Length = PDat.Player.Length;
    }
    RecordCache.Length = rankedRecords;
    for (mapIndex = 0; mapIndex < RDat.Rec.Length; ++mapIndex) {
        if (!RDat.bUseGroupRankings && !RDat.Rec[mapIndex].bMapIsActive && !BT.bDebugMode) {
            continue;
        }
        UpdateCalibration(mapIndex, RDat.Rec[mapIndex].PSRL);
        bUseSavedPoints = !bRecalculate && !RDat.HasPendingRankPoints(mapIndex);
        BT.MRI.RecordsCount += int(Calibrations[mapIndex].bRanked);
        CacheMapRows(mapIndex, RDat.Rec[mapIndex].PSRL, bUseSavedPoints);
        if (RDat.HasRoster() && Calibrations[mapIndex].bRanked) {
            CacheGroupRows(mapIndex, RDat.Rec[mapIndex].GroupRuns);
        }
        RDat.SetPendingRankPoints(mapIndex, false);
    }
    BT.MedalTarget.CacheMapParents();
}

private function CacheMapRows(int mapIndex, out array<BTServer_RecordsData.sSoloRecord> records, bool bUseSavedPoints)
{
    local int slot, playerIndex;

    for (slot = 0; slot < records.Length; ++slot) {
        playerIndex = records[slot].PLs - 1;
        if (playerIndex >= 0 && playerIndex < PDat.Player.Length) {
            PDat.AppendCachedRecord(playerIndex, mapIndex, slot);
            records[slot].RankCacheId = 0;
            if (!RDat.HasRoster()) {
                RefreshRecord(mapIndex, slot, records[slot], false, bUseSavedPoints);
            }
        }
    }
}

// Gameplay caches keep local slots. Ranking handles refer only to the
// published group rows and are rebuilt together when a revision is complete.
private function CacheGroupRows(int mapIndex, out array<BTServer_RecordsData.GroupRun> runs)
{
    local int i, player, position;
    local RankedRecord item;

    item.MapIndex = mapIndex;
    item.bRanked = true;
    for (i = 0; i < runs.Length; ++i) {
        player = runs[i].PlayerId - 1;
        if (player < 0 || player >= PDat.Player.Length) {
            continue;
        }
        PDat.GroupPlayerIds[player] = runs[i].ServerPlayerId;
        item.Slot = i;
        item.Time = float(runs[i].Millis) / 1000.0;
        item.Points = runs[i].Hundredths;
        item.Day = class'BTUnixTime'.static.GetUnixDay(runs[i].Stamp);
        item.bLeading = runs[i].Millis == runs[0].Millis;
        RecordCache[RecordHandlesUsed++] = item;
        position = FindRecordPosition(player, RecordHandlesUsed);
        PDat.Player[player].RankedRecords.Insert(position, 1);
        PDat.Player[player].RankedRecords[position] = RecordHandlesUsed;
    }
}

// Order stable handles by descending score, with a reproducible tie order.
private function int FindRecordPosition(int playerIndex, int handle)
{
    local int first, last, middle, other;
    local float points;

    points = RecordCache[handle - 1].Points;
    last = PDat.Player[playerIndex].RankedRecords.Length;
    while (first < last) {
        middle = (first + last)/2;
        other = PDat.Player[playerIndex].RankedRecords[middle];
        if (RecordCache[other - 1].Points > points || (RecordCache[other - 1].Points == points && other < handle)) {
            first = middle + 1;
        } else {
            last = middle;
        }
    }

    return first;
}

private function RemoveRankedHandle(int playerIndex, int handle)
{
    local int position;

    position = FindRecordPosition(playerIndex, handle);
    if (position < PDat.Player[playerIndex].RankedRecords.Length
        && PDat.Player[playerIndex].RankedRecords[position] == handle) {
        PDat.Player[playerIndex].RankedRecords.Remove(position, 1);
    }
}

private function RefreshRecord(
    int mapIndex,
    int slot,
    out BTServer_RecordsData.sSoloRecord record,
    bool bQueuePlayer,
    optional bool bUseSavedPoints)
{
    local int playerIndex, handle, position, freeCount;
    local RankedRecord previous, current;

    current.Time = record.SRT;
    current.bRanked = Calibrations[mapIndex].bRanked;
    if (current.bRanked) {
        if (bUseSavedPoints) {
            current.Points = record.Points;
        } else {
            current.Points = GetPointsForTime(mapIndex, current.Time);
        }
    }
    record.Points = current.Points;
    playerIndex = record.PLs - 1;
    if (playerIndex < 0 || playerIndex >= PDat.Player.Length) {
        return;
    }

    handle = record.RankCacheId;
    if (handle == 0) {
        if (!current.bRanked) {
            return;
        }
        freeCount = FreeRecordHandles.Length;
        if (freeCount > 0) {
            handle = FreeRecordHandles[freeCount - 1];
            FreeRecordHandles.Length = freeCount - 1;
        } else {
            ++RecordHandlesUsed;
            handle = RecordHandlesUsed;
            if (handle > RecordCache.Length) {
                RecordCache.Length = RecordCache.Length + 256;
            }
        }
        record.RankCacheId = handle;
    }

    current.MapIndex = mapIndex;
    current.Slot = slot;
    current.Day = class'BTUnixTime'.static.GetUnixDay(record.RecordedAt);
    current.bLeading = current.bRanked && current.Time == Calibrations[mapIndex].LeadTime;
    previous = RecordCache[handle - 1];
    if (previous.bRanked && (!current.bRanked || previous.Points != current.Points)) {
        RemoveRankedHandle(playerIndex, handle);
    }
    RecordCache[handle - 1] = current;
    if (current.bRanked && (!previous.bRanked || previous.Points != current.Points)) {
        position = FindRecordPosition(playerIndex, handle);
        PDat.Player[playerIndex].RankedRecords.Insert(position, 1);
        PDat.Player[playerIndex].RankedRecords[position] = handle;
    }
    if (bQueuePlayer && (previous.bRanked != current.bRanked || previous.Points != current.Points
        || previous.Day != current.Day || previous.bLeading != current.bLeading)) {
        QueuePlayer(playerIndex);
    }
}

final function bool ResolveRankedRecord(int playerIndex, int index, out int mapIndex, out int slot)
{
    local int handle;

    if (index < 0 || index >= PDat.Player[playerIndex].RankedRecords.Length) {
        return false;
    }
    handle = PDat.Player[playerIndex].RankedRecords[index];
    mapIndex = RecordCache[handle - 1].MapIndex;
    slot = RecordCache[handle - 1].Slot;
    if (RDat.HasRoster()) {
        return slot < RDat.Rec[mapIndex].GroupRuns.Length && RDat.Rec[mapIndex].GroupRuns[slot].PlayerId == playerIndex + 1;
    }
    if (slot < RDat.Rec[mapIndex].PSRL.Length && RDat.Rec[mapIndex].PSRL[slot].RankCacheId == handle) {
        return true;
    }

    return FindRecordHandle(RDat.Rec[mapIndex].PSRL, handle, slot);
}

private function bool FindRecordHandle(out array<BTServer_RecordsData.sSoloRecord> records, int handle, out int slot)
{
    local int first, last, middle;
    local float time;

    // Only the list position is mutable. Find the time range and verify the handle within ties.
    time = RecordCache[handle - 1].Time;
    last = records.Length;
    while (first < last) {
        middle = (first + last)/2;
        if (records[middle].SRT < time) {
            first = middle + 1;
        } else {
            last = middle;
        }
    }
    for (slot = first; slot < records.Length && records[slot].SRT == time; ++slot) {
        if (records[slot].RankCacheId == handle) {
            RecordCache[handle - 1].Slot = slot;
            return true;
        }
    }

    return false;
}

private function bool UpdateDateWindows()
{
    local int timestamp, day, month, year, currentDay, days;
    local bool bChanged;

    timestamp = BT.GetCurrentTimestamp();
    currentDay = class'BTUnixTime'.static.GetUnixDay(timestamp);
    days = BT.DaysCountToConsiderPlayerInactive;
    if (RDat.bUseGroupRankings && PDat.GroupActivityRevision != "") {
        days = PDat.GroupInactivityDays;
    }
    if (currentDay == Today && InactivityDays == days) {
        return false;
    }
    class'BTUnixTime'.static.ToDate(timestamp, year, month, day);
    bChanged = FirstOfMonth != currentDay - day + 1 || InactivityDays != 0 || days != 0;
    InactivityDays = days;
    Today = currentDay;
    FirstOfMonth = currentDay - day + 1;
    FirstOfYear = class'BTUnixTime'.static.GetUnixDay(class'BTUnixTime'.static.FromDate(year, 1, 1));
    NextYear = class'BTUnixTime'.static.GetUnixDay(class'BTUnixTime'.static.FromDate(year + 1, 1, 1));
    if (NextYear == 0) {
        NextYear = class'BTUnixTime'.static.GetUnixDay(-1) + 1;
    }
    NextMonth = class'BTUnixTime'.static.GetUnixDay(class'BTUnixTime'.static.FromDate(year + int(month == 12), month % 12 + 1, 1));
    if (NextMonth == 0) {
        NextMonth = NextYear;
    }

    return bChanged;
}

private function bool IsActivePlayer(int playerIndex)
{
    local int stamp;

    stamp = PDat.Player[playerIndex].LastPlayedAt;
    if (RDat.bUseGroupRankings && PDat.GroupActivityRevision != "") {
        stamp = 0;
        if (playerIndex < PDat.GroupDates.Length) {
            stamp = PDat.GroupDates[playerIndex];
        }
    }
    return InactivityDays == 0 || (stamp != 0 && Today - class'BTUnixTime'.static.GetUnixDay(stamp) <= InactivityDays);
}

final function GroupActivityChanged()
{
    local int i;

    if (UpdateDateWindows()) {
        RefreshCursor = 1;
        PlayerCursor = 0;
    } else {
        for (i = 0; i < PDat.Player.Length; ++i) {
            if (PDat.Player[i].bIsActive != IsActivePlayer(i)) {
                QueuePlayer(i);
            }
        }
    }
    bRankingsCacheDirty = true;
    Enable('Tick');
}

private function AccumulateRecord(int handle, out PlayerUpdate update)
{
    local RankedRecord record;

    record = RecordCache[handle - 1];
    if (update.Count[0] < MAX_RANKED_RECORDS) {
        update.Points[0] += record.Points;
    }
    ++update.Count[0];
    update.Leads[0] += int(record.bLeading);
    if (record.Day >= FirstOfYear && record.Day < NextYear) {
        if (update.Count[1] < MAX_RANKED_RECORDS) {
            update.Points[1] += record.Points;
        }
        ++update.Count[1];
        update.Leads[1] += int(record.bLeading);
        if (record.Day >= FirstOfMonth && record.Day < NextMonth) {
            if (update.Count[2] < MAX_RANKED_RECORDS) {
                update.Points[2] += record.Points;
            }
            ++update.Count[2];
            update.Leads[2] += int(record.bLeading);
        }
    }
}

private function ApplyPlayerTotals(int playerIndex, PlayerUpdate update, bool bActive, bool bLive)
{
    local int table, minimum, oldRank;
    local float score;
    local bool bQualified;
    local BTRanksList list;

    PDat.TotalActivePlayersCount += int(bActive) - int(PDat.Player[playerIndex].bIsActive);
    PDat.Player[playerIndex].bIsActive = bActive;
    if (bLive && update.Count[0] < MIN_PLAYER_RECORDS
        && PDat.Player[playerIndex].PLRankedRecords[0] != update.Count[0]) {
        bQualificationPending = true;
    }
    for (table = 0; table < 3; ++table) {
        list = GetList(table);
        minimum = 1;
        if (table == 0) {
            minimum = MIN_PLAYER_RECORDS;
        }
        bQualified = bActive && update.Count[table] >= minimum;
        score = 0.0;
        if (bQualified) {
            if (RDat.HasRoster()) {
                // Add exact hundredths first and retain sub-cent precision for ordering.
                score = update.Points[table] / (100.0 * Min(update.Count[table], MIN_PLAYER_RECORDS));
            } else {
                score = update.Points[table] / Min(update.Count[table], MIN_PLAYER_RECORDS);
            }
        }

        if (bLive) {
            oldRank = list.GetPosition(playerIndex);
            if ((oldRank != 0 || bQualified) && ((oldRank != 0) != bQualified
                || PDat.Player[playerIndex].PLPoints[table] != score
                || PDat.Player[playerIndex].PLRankedRecords[table] != update.Count[table]
                || PDat.Player[playerIndex].PLTopRecords[table] != update.Leads[table])) {
                bPublishPending = true;
            }
            if (oldRank > 0 && (!bQualified || PDat.Player[playerIndex].PLPoints[table] != score)) {
                list.Items.Remove(oldRank - 1, 1);
                oldRank = 0;
            }
        }
        PDat.Player[playerIndex].PLPoints[table] = score;
        PDat.Player[playerIndex].PLRankedRecords[table] = update.Count[table];
        PDat.Player[playerIndex].PLTopRecords[table] = update.Leads[table];
        if (bQualified) {
            if (bLive && oldRank == 0) {
                list.InsertPlayer(playerIndex, score);
            } else if (!bLive) {
                list.Items[list.Items.Length] = playerIndex;
            }
        }
    }
}

final function BTRanksList GetList(int table)
{
    switch (table) {
        case 0: return OverallTopList;
        case 1: return QuarterlyTopList;
        case 2: return DailyTopList;
    }

    return none;
}

final function int GetOverallRank(int playerIndex)
{
    if (OverallTopList != none) {
        return OverallTopList.GetRank(playerIndex);
    }

    return 0;
}

final function BackfillAchievementProgress(int firstPlayer, int playerCount)
{
    local int playerIndex, endPlayer;

    if (BT.PDatManager == none) {
        return;
    }

    endPlayer = Min(firstPlayer + playerCount, PDat.Player.Length);
    for (playerIndex = firstPlayer; playerIndex < endPlayer; ++playerIndex) {
        CheckPlayerAchievements(playerIndex);
    }
}

final function CheckPlayerAchievements(int playerIndex)
{
    local int rank, rating;

    rank = GetOverallRank(playerIndex);
    rating = Round(PDat.Player[playerIndex].PLPoints[0]*100.0);
    AwardPlayerAchievements(playerIndex, rank, rating);
}

private function AwardPlayerAchievements(int playerIndex, int rank, int rating)
{
    if (rank > 0) {
        if (rank <= 100) {
            BT.PDatManager.ProgressAchievementByID(playerIndex, 'rank_top_100');
        }
        if (rank <= 50) {
            BT.PDatManager.ProgressAchievementByID(playerIndex, 'rank_top_50');
        }
        if (rank <= 25) {
            BT.PDatManager.ProgressAchievementByID(playerIndex, 'rank_top_25');
        }
        if (rank <= 10) {
            BT.PDatManager.ProgressAchievementByID(playerIndex, 'rank_top_10');
        }
        if (rank <= 3) {
            BT.PDatManager.ProgressAchievementByID(playerIndex, 'rank_top_3');
        }
        if (rank == 1) {
            BT.PDatManager.ProgressAchievementByID(playerIndex, 'rank_champion');
        }
    }

    if (rating >= 180000) {
        BT.PDatManager.ProgressAchievementByID(playerIndex, 'player_rating_1800');
    }
    if (rating >= 190000) {
        BT.PDatManager.ProgressAchievementByID(playerIndex, 'player_rating_1900');
    }
    if (rating >= 200000) {
        BT.PDatManager.ProgressAchievementByID(playerIndex, 'player_rating_2000');
    }
}

// Return the slot for either the first matching map record or an empty bucket.
private function int FindMapBucket(string mapName, out array<int> mapSlots)
{
    local int i, nameLength, bucket, mask;
    local string normalizedName;

    normalizedName = Caps(mapName);
    nameLength = Len(normalizedName);
    mask = mapSlots.Length - 1;
    for (i = 0; i < nameLength; ++i) {
        bucket = (bucket*31 + Asc(Mid(normalizedName, i, 1))) & mask;
    }
    while (mapSlots[bucket] != 0 && !(RDat.Rec[mapSlots[bucket] - 1].TMN ~= mapName)) {
        bucket = (bucket + 1) & mask;
    }
    return bucket;
}

private function CacheActiveMaps()
{
    local array<string> installedMaps;
    local array<int> mapSlots;
    local int i, j, mapIndex, slotCount, bucket;

    BT.GetInstalledMaps(installedMaps);
    slotCount = 1;
    while (slotCount < RDat.Rec.Length*2) {
        slotCount *= 2;
    }
    mapSlots.Length = slotCount;
    for (i = 0; i < RDat.Rec.Length; ++i) {
        bucket = FindMapBucket(RDat.Rec[i].TMN, mapSlots);
        if (mapSlots[bucket] == 0) {
            mapSlots[bucket] = i + 1;
        }
    }
    for (i = 0; i < installedMaps.Length; ++i) {
        bucket = FindMapBucket(installedMaps[i], mapSlots);
        mapIndex = mapSlots[bucket] - 1;
        if (mapIndex < 0) {
            continue;
        }

        RDat.Rec[mapIndex].bMapIsActive = true;
        for (j = 0; j < RDat.Rec[mapIndex].SubLevels.Length; ++j) {
            RDat.Rec[RDat.Rec[mapIndex].SubLevels[j]].bMapIsActive = true;
        }
    }
    RDat.bCachVerified = true;
}

private function int GetCachePeriodStart()
{
    if (InactivityDays != 0) {
        return Today;
    }

    return FirstOfMonth;
}

private function bool MatchesCacheSources(BTServer_RankingsDataCache cache)
{
    return cache != none && cache.SavedDataVersion == class'BTServer_RankingsDataCache'.static.GetDataVersion()
        && PDat.RankingsDataStamp != "" && cache.PlayersStamp == PDat.RankingsDataStamp
        && RDat.RankingsDataStamp != "" && cache.RecordsStamp == RDat.RankingsDataStamp
        && cache.PlayersDataVersion == PDat.SavedDataVersion && cache.RecordsDataVersion == RDat.DataVersion
        && cache.RecordPointsVersion == RDat.SavedPointsVersion;
}

private function bool MatchesRankedMaps(out array<int> rankedMaps)
{
    local int mapIndex, rankedIndex;

    for (mapIndex = 0; mapIndex < RDat.Rec.Length; ++mapIndex) {
        if (RDat.IsRankedMap(mapIndex)) {
            if (rankedIndex >= rankedMaps.Length || rankedMaps[rankedIndex] != mapIndex
                || RDat.HasPendingRankPoints(mapIndex)) {
                return false;
            }
            ++rankedIndex;
        }
    }

    return rankedIndex == rankedMaps.Length;
}

private function bool MatchesCachePeriod(BTServer_RankingsDataCache cache)
{
    return cache.InactivityDays == InactivityDays && cache.PeriodStart == GetCachePeriodStart();
}

private function bool RestoreRankings(BTServer_RankingsDataCache cache)
{
    local int playerIndex, table;
    local BTServer_RankingsDataCache.PlayerSummary summary;

    if (!MatchesCachePeriod(cache) || cache.Players.Length != PDat.Player.Length
        || !cache.HasValidOrder(cache.OverallPlayers, 0, OverallTopList.GroupPlayers) || !cache.HasValidOrder(cache.YearlyPlayers, 1, OverallTopList.GroupPlayers)
        || !cache.HasValidOrder(cache.MonthlyPlayers, 2, OverallTopList.GroupPlayers)) {
        return false;
    }

    for (playerIndex = 0; playerIndex < cache.Players.Length; ++playerIndex) {
        summary = cache.Players[playerIndex];
        PDat.Player[playerIndex].bIsActive = summary.bActive;
        PDat.TotalActivePlayersCount += int(summary.bActive);
        for (table = 0; table < 3; ++table) {
            PDat.Player[playerIndex].PLPoints[table] = summary.Points[table];
            PDat.Player[playerIndex].PLRankedRecords[table] = summary.RecordCounts[table];
            PDat.Player[playerIndex].PLTopRecords[table] = summary.LeadCounts[table];
        }
    }

    OverallTopList.Items = cache.OverallPlayers;
    QuarterlyTopList.Items = cache.YearlyPlayers;
    DailyTopList.Items = cache.MonthlyPlayers;
    OverallTopList.InitializeScores(PDat);
    QuarterlyTopList.InitializeScores(PDat);
    DailyTopList.InitializeScores(PDat);
    return true;
}

final function SaveRankingsCache(BTServer_RankingsDataCache cache)
{
    local int playerIndex, table, mapIndex, nextRankedMap;
    local string packageName;
    local BTServer_RankingsDataCache.PlayerSummary summary;

    // Leave unfinished work for the next map's normal ranking rebuild.
    if (BT.bDebugMode || bRankingsCacheBlocked || IsUpdating()
        || PDat.RankingsDataStamp == "" || RDat.RankingsDataStamp == "") {
        return;
    }
    if (!bRankingsCacheDirty && MatchesCacheSources(cache)
        && MatchesCachePeriod(cache) && MatchesRankedMaps(cache.RankedMaps)) {
        return;
    }

    packageName = class'BTServer_RankingsDataCache'.static.GetPackageName() $ BT.DatabaseSuffix;
    if (cache == none) {
        cache = Level.Game.CreateDataObject(class'BTServer_RankingsDataCache', packageName, packageName);
        if (cache == none) {
            return;
        }
    }

    cache.SavedDataVersion = class'BTServer_RankingsDataCache'.static.GetDataVersion();
    cache.Revision = Max(1, cache.Revision + 1);
    cache.PlayersStamp = PDat.RankingsDataStamp;
    cache.RecordsStamp = RDat.RankingsDataStamp;
    cache.PlayersDataVersion = PDat.SavedDataVersion;
    cache.RecordsDataVersion = RDat.DataVersion;
    cache.RecordPointsVersion = RDat.SavedPointsVersion;
    cache.InactivityDays = InactivityDays;
    cache.PeriodStart = GetCachePeriodStart();
    cache.RankedMaps.Length = BT.MRI.RecordsCount;
    for (mapIndex = 0; mapIndex < RDat.Rec.Length; ++mapIndex) {
        if (RDat.IsRankedMap(mapIndex)) {
            cache.RankedMaps[nextRankedMap++] = mapIndex;
        }
    }
    cache.RankedMaps.Length = nextRankedMap;

    cache.Players.Length = PDat.Player.Length;
    for (playerIndex = 0; playerIndex < cache.Players.Length; ++playerIndex) {
        summary.bActive = PDat.Player[playerIndex].bIsActive;
        for (table = 0; table < 3; ++table) {
            summary.Points[table] = PDat.Player[playerIndex].PLPoints[table];
            summary.RecordCounts[table] = PDat.Player[playerIndex].PLRankedRecords[table];
            summary.LeadCounts[table] = PDat.Player[playerIndex].PLTopRecords[table];
        }
        cache.Players[playerIndex] = summary;
    }
    cache.OverallPlayers = OverallTopList.Items;
    cache.YearlyPlayers = QuarterlyTopList.Items;
    cache.MonthlyPlayers = DailyTopList.Items;
    if (Level.Game.SavePackage(packageName)) {
        bRankingsCacheDirty = false;
    }
}

final function BlockRankingsCacheSave()
{
    // Bulk replacement and removal of map indices need a fresh ranking pass on the next map.
    bRankingsCacheBlocked = true;
}

final function CalcTopLists(optional BTServer_RankingsDataCache cache)
{
    local int playerIndex, i;
    local PlayerUpdate update, empty;
    local bool bRecalculate, bMatchingSources, bMatchingMaps;

    if (!RDat.bCachVerified) {
        CacheActiveMaps();
    }
    if (PDat.bCachedData) {
        PDat.InvalidateCache();
    }
    RecordCache.Length = 0;
    RecordHandlesUsed = 0;
    FreeRecordHandles.Length = 0;
    Calibrations.Length = 0;
    PDat.TotalActivePlayersCount = 0;
    bMatchingSources = MatchesCacheSources(cache);
    if (bMatchingSources) {
        bMatchingMaps = MatchesRankedMaps(cache.RankedMaps);
    }
    bRecalculate = RDat.StatsNeedUpdate();
    CacheRecords(bRecalculate || BT.bDebugMode || (bMatchingSources && !bMatchingMaps));

    OverallTopList = new class'BTRanksList';
    OverallTopList.RanksTable = 0;
    QuarterlyTopList = new class'BTRanksList';
    QuarterlyTopList.RanksTable = 1;
    DailyTopList = new class'BTRanksList';
    DailyTopList.RanksTable = 2;

    if (RDat.bUseGroupRankings) {
        OverallTopList.GroupPlayers = PDat;
        QuarterlyTopList.GroupPlayers = PDat;
        DailyTopList.GroupPlayers = PDat;
    }
    Today = -1;
    UpdateDateWindows();
    bRankingsCacheDirty = !bMatchingMaps || bRecalculate || BT.bDebugMode || !RestoreRankings(cache);
    if (bRankingsCacheDirty) {
        for (playerIndex = 0; playerIndex < PDat.Player.Length; ++playerIndex) {
            if (!IsActivePlayer(playerIndex)) {
                continue;
            }
            update = empty;
            for (i = 0; i < PDat.Player[playerIndex].RankedRecords.Length; ++i) {
                AccumulateRecord(PDat.Player[playerIndex].RankedRecords[i], update);
            }
            ApplyPlayerTotals(playerIndex, update, true, false);
        }
        OverallTopList.Sort(BT);
        QuarterlyTopList.Sort(BT);
        DailyTopList.Sort(BT);
    } else {
        Log("Restored rankings cache revision" @ cache.Revision, 'BestTimes');
    }

    PDat.bCachedData = true;
    BT.MRI.RankedPlayersCount = OverallTopList.Items.Length;
    PublishedPlayerCount = PDat.Player.Length;
    ++BT.MRI.PlayerRankingsRevision;
    SetTimer(5.0, true);
}

private static function float LogRecordTime(float time)
{
    return Loge(Loge(FMax(time, 1.000001)));
}

private function bool UpdateCalibration(int mapIndex, out array<BTServer_RecordsData.sSoloRecord> records)
{
    local int i, count;
    local float sample[15], variance, middle;
    local array<string> groupTimes;
    local MapCalibration previous, current;

    if (mapIndex >= Calibrations.Length) {
        Calibrations.Length = mapIndex + 1;
    }
    previous = Calibrations[mapIndex];
    current.NextSlot = previous.NextSlot;
    current.bRanked = RDat.IsRankedMap(mapIndex);
    if (RDat.bUseGroupRankings && Len(RDat.Rec[mapIndex].GroupRatingSample) > 1) {
        Split(RDat.Rec[mapIndex].GroupRatingSample, ":", groupTimes);
    }
    count = Min(records.Length, MAX_MAP_RECORDS);
    if (groupTimes.Length > 0) {
        count = Min(groupTimes.Length, MAX_MAP_RECORDS);
    }
    if (count > 0) {
        if (records.Length > 0) {
            current.LeadTime = records[0].SRT;
        }
        for (i = 0; i < count; ++i) {
            if (groupTimes.Length > 0) {
                sample[i] = LogRecordTime(float(int(groupTimes[i])) / 1000.0);
            } else {
                sample[i] = LogRecordTime(records[i].SRT);
            }
            current.Mean += sample[i];
        }
        current.Mean /= count;
        for (i = 0; i < count; ++i) {
            variance += Square(sample[i] - current.Mean);
        }
        current.StdDev = FMax(Sqrt(variance/float(Max(1, count - 1))), 0.000001);
        middle = (count - 1)*0.5;
        current.MedianScore = (-100.0*((sample[int(middle)] - current.Mean)/current.StdDev)
            - 100.0*((sample[int(middle + 0.5)] - current.Mean)/current.StdDev))*0.5;
        RDat.Rec[mapIndex].AverageRecordTime = Exp(Exp(current.Mean));
        RDat.Rec[mapIndex].Rating = 1000.0 + FMax(current.Mean - current.MedianScore, -1000.0);
    } else {
        RDat.Rec[mapIndex].AverageRecordTime = 0.0;
        RDat.Rec[mapIndex].Rating = 0.0;
    }
    Calibrations[mapIndex] = current;

    return previous.bRanked != current.bRanked || (current.bRanked && (previous.Mean != current.Mean
        || previous.StdDev != current.StdDev || previous.MedianScore != current.MedianScore
        || previous.LeadTime != current.LeadTime));
}

// Use the current calibration for map queries while its cached points are updated in slices.
final function float GetPointsForTime(int mapIndex, float time)
{
    local int first, last, middle, ms;

    if (RDat.HasRoster() && mapIndex >= 0 && mapIndex < RDat.Rec.Length) {
        ms = Round(time * 1000.0);
        last = RDat.Rec[mapIndex].GroupRuns.Length;
        while (first < last) {
            middle = (first + last) / 2;
            if (RDat.Rec[mapIndex].GroupRuns[middle].Millis < ms) {
                first = middle + 1;
            } else {
                last = middle;
            }
        }
        if (first < RDat.Rec[mapIndex].GroupRuns.Length && RDat.Rec[mapIndex].GroupRuns[first].Millis == ms) {
            return FMax(0.0, float(RDat.Rec[mapIndex].GroupRuns[first].Hundredths) / 100.0);
        }
    }
    if (mapIndex < 0 || mapIndex >= Calibrations.Length || Calibrations[mapIndex].StdDev == 0.0) {
        return 0.0;
    }

    return 1000.0 + FMax(-100.0*((LogRecordTime(time) - Calibrations[mapIndex].Mean)
        /Calibrations[mapIndex].StdDev) - Calibrations[mapIndex].MedianScore, -1000.0);
}

final function RecordChanged(int mapIndex, int slot, int previousSlot)
{
    if (RDat.HasRoster()) {
        return;
    }
    InvalidateMapScores(mapIndex, previousSlot, slot);
    RefreshRecord(mapIndex, slot, RDat.Rec[mapIndex].PSRL[slot], true);
}

final function RecordDeleted(int mapIndex, int slot, int playerIndex, int handle)
{
    if (RDat.HasRoster()) {
        return;
    }
    if (handle > 0) {
        if (RecordCache[handle - 1].bRanked) {
            RemoveRankedHandle(playerIndex, handle);
            RecordCache[handle - 1].bRanked = false;
            QueuePlayer(playerIndex);
        }
        FreeRecordHandles[FreeRecordHandles.Length] = handle;
    }
    InvalidateMapScores(mapIndex, slot, -1);
}

final function MapRecordsImported(int mapIndex)
{
    local bool bWasRanked;

    if (RDat.HasRoster()) {
        return;
    }
    bWasRanked = mapIndex < Calibrations.Length && Calibrations[mapIndex].bRanked;
    if (bWasRanked || RDat.IsRankedMap(mapIndex) || RDat.Rec[mapIndex].bMapIsActive) {
        UpdateCalibration(mapIndex, RDat.Rec[mapIndex].PSRL);
        BT.MRI.RecordsCount += int(Calibrations[mapIndex].bRanked) - int(bWasRanked);
        QueueMapScan(mapIndex);
    }
}

private function QueueMapScan(int mapIndex)
{
    if (Calibrations[mapIndex].NextSlot == 0) {
        PendingMaps[PendingMaps.Length] = mapIndex;
    }
    Calibrations[mapIndex].NextSlot = 1;
    // A save can happen before the scan finishes. Rebuild this map's points on the next load.
    RDat.SetPendingRankPoints(mapIndex, true);
    Enable('Tick');
}

private function InvalidateMapScores(int mapIndex, int oldSlot, int newSlot)
{
    local bool bWasRanked, bRecalibrated;
    local int changedSlot, scanned;

    changedSlot = Max(oldSlot, newSlot);
    if (oldSlot >= 0 && newSlot >= 0) {
        changedSlot = Min(oldSlot, newSlot);
    }
    bWasRanked = mapIndex < Calibrations.Length && Calibrations[mapIndex].bRanked;
    if (mapIndex >= Calibrations.Length || changedSlot < MAX_MAP_RECORDS || bWasRanked != RDat.IsRankedMap(mapIndex)) {
        bRecalibrated = UpdateCalibration(mapIndex, RDat.Rec[mapIndex].PSRL);
    }
    BT.MRI.RecordsCount += int(Calibrations[mapIndex].bRanked) - int(bWasRanked);
    scanned = Calibrations[mapIndex].NextSlot - 1;
    if (bRecalibrated) {
        QueueMapScan(mapIndex);
    } else if (scanned >= 0) {
        // The changed row is updated directly. Preserve the already scanned prefix.
        scanned -= int(oldSlot >= 0 && oldSlot < scanned);
        scanned += int(newSlot >= 0 && newSlot <= scanned);
        Calibrations[mapIndex].NextSlot = scanned + 1;
    }
}

final function PlayerLoggedIn(int playerIndex)
{
    if (PDat.Player.Length != PublishedPlayerCount) {
        bPublishPending = true;
    }
    if (!PDat.Player[playerIndex].bIsActive) {
        QueuePlayer(playerIndex);
    }
}

private function QueuePlayer(int playerIndex)
{
    if (playerIndex >= PlayerQueued.Length) {
        PlayerQueued.Length = playerIndex + 1;
    }
    if (PlayerQueued[playerIndex] == 0) {
        PlayerQueued[playerIndex] = 1;
        PendingPlayers[PendingPlayers.Length] = playerIndex;
    } else if (PendingPlayers[PlayerHead] == playerIndex) {
        PlayerCursor = 0;
    }
    Enable('Tick');
}

event Timer()
{
    if (UpdateDateWindows()) {
        RefreshCursor = 1;
        PlayerCursor = 0;
        Enable('Tick');
    }
}

final function bool IsUpdating()
{
    return PendingMaps.Length != 0 || PendingPlayers.Length != 0 || RefreshCursor != 0 || bPublishPending || bQualificationPending;
}

private function int ProcessMapRecords(int mapIndex, out array<BTServer_RecordsData.sSoloRecord> records, int budget)
{
    local int first, slot, end;

    first = Calibrations[mapIndex].NextSlot - 1;
    end = Min(records.Length, first + budget);
    for (slot = first; slot < end; ++slot) {
        RefreshRecord(mapIndex, slot, records[slot], true);
    }
    Calibrations[mapIndex].NextSlot = end + 1;
    if (end == records.Length) {
        Calibrations[mapIndex].NextSlot = 0;
        PendingMaps.Length = PendingMaps.Length - 1;
        RDat.SetPendingRankPoints(mapIndex, false);
    }

    return Max(1, end - first);
}

private function bool ProcessPlayer()
{
    local int playerIndex;
    local PlayerUpdate empty;
    local bool bActive;

    playerIndex = PendingPlayers[PlayerHead];
    if (PlayerCursor == 0) {
        Totals = empty;
    }
    if (PlayerCursor < PDat.Player[playerIndex].RankedRecords.Length) {
        AccumulateRecord(PDat.Player[playerIndex].RankedRecords[PlayerCursor], Totals);
        ++PlayerCursor;
        return false;
    }
    bActive = IsActivePlayer(playerIndex);
    if (!bActive) {
        Totals = empty;
    }
    ApplyPlayerTotals(playerIndex, Totals, bActive, true);
    PlayerQueued[playerIndex] = 0;
    PlayerCursor = 0;
    ++PlayerHead;
    if (PlayerHead == PendingPlayers.Length) {
        PendingPlayers.Length = 0;
        PlayerHead = 0;
    }

    return true;
}

private function PublishRankings()
{
    BT.MRI.PlayersCount = PDat.TotalActivePlayersCount;
    BT.MRI.RankedPlayersCount = OverallTopList.Items.Length;
    if (bPublishPending || PublishedPlayerCount != PDat.Player.Length) {
        PublishedPlayerCount = PDat.Player.Length;
        ++BT.MRI.PlayerRankingsRevision;
        bPublishPending = false;
        RankUpdateCursor = Level.ControllerList;
    } else if (bQualificationPending) {
        RankUpdateCursor = Level.ControllerList;
    }
    bQualificationPending = false;
}

private function bool RefreshConnectedRank()
{
    local PlayerController player;
    local BTClient_ClientReplication client;
    local int previousRank, previousProgress, progress, previousRating, rating, ratingChange;
    local string result;

    player = PlayerController(RankUpdateCursor);
    RankUpdateCursor = RankUpdateCursor.NextController;
    if (player == none || player.PlayerReplicationInfo == none) {
        return false;
    }

    client = BT.GetRep(player);
    if (client == none || client.PlayerId <= 0 || client.PlayerId > PDat.Player.Length) {
        return false;
    }

    previousRank = client.Rank;
    previousProgress = client.RankingQualificationProgress;
    progress = Min(PDat.Player[client.PlayerId - 1].PLRankedRecords[0], MIN_PLAYER_RECORDS);
    previousRating = client.PublishedRating;
    rating = Round(PDat.Player[client.PlayerId - 1].PLPoints[0]*100.0);
    client.PublishedRating = rating;
    client.Rank = GetOverallRank(client.PlayerId - 1);
    client.RankingQualificationProgress = progress;
    if (client.bOpenTrialBriefing) {
        client.InvalidateTrialBriefing();
    }
    if (previousRank == client.Rank && ((client.Rank > 0 && previousRating == rating) || (client.Rank == 0 && previousProgress == progress))) {
        return false;
    }

    AwardPlayerAchievements(client.PlayerId - 1, client.Rank, rating);

    if (client.Rank == 0) {
        if (previousRank == 0) {
            result = "rank qualification" @ string(progress)$"/"$MIN_PLAYER_RECORDS;
        } else {
            result = "no longer ranked";
        }
    } else if (previousRank == 0) {
        result = "qualified at all-time rank #" $ client.Rank;
    } else if (previousRank != client.Rank) {
        result = "all-time rank #" $ previousRank @ "to #" $ client.Rank;
    }
    if (client.Rank > 0 && previousRank > 0) {
        ratingChange = rating - previousRating;
        if (ratingChange != 0) {
            if (result != "") {
                result = result $ ", ";
            }
            result = result $ "rating" @ class'BTStaticUtils'.static.FormatRatingHundredths(rating)
                @ "(" $ class'BTStaticUtils'.static.FormatRatingHundredths(ratingChange, true) $ ")";
        }
    }
    client.ClientRankingUpdated(previousRank, client.Rank, progress, MIN_PLAYER_RECORDS, rating, ratingChange);
    BT.NotifyPlayers(player, player.GetHumanReadableName() $ ": " $ result, "Ranking update: " $ result);
    return true;
}

event Tick(float deltaTime)
{
    local int steps, publications, notices, mapIndex;

    BT.TrackWork('RankBatch');
    // Also cap list edits separately: one publication can shift up to three ordered arrays.
    while (steps < MaxWorkSteps && publications < MaxPlayerPublicationsPerTick && notices < MaxRankingNoticesPerTick) {
        if (PendingMaps.Length != 0) {
            mapIndex = PendingMaps[PendingMaps.Length - 1];
            steps += ProcessMapRecords(mapIndex, RDat.Rec[mapIndex].PSRL, MaxWorkSteps - steps);
            continue;
        } else if (PendingPlayers.Length != 0) {
            publications += int(ProcessPlayer());
        } else if (RefreshCursor != 0 && RefreshCursor <= PDat.Player.Length) {
            QueuePlayer(RefreshCursor - 1);
            ++RefreshCursor;
        } else if (RefreshCursor != 0 || bPublishPending || bQualificationPending || steps == 0) {
            RefreshCursor = 0;
            PublishRankings();
            if (RankUpdateCursor == none) {
                Disable('Tick');
                return;
            }
        } else if (RankUpdateCursor != none) {
            notices += int(RefreshConnectedRank());
        } else {
            Disable('Tick');
            return;
        }
        ++steps;
    }
}

final function int GetMaxMapRecords()
{
    return MAX_MAP_RECORDS;
}

final function int GetMinPlayerRecords()
{
    return MIN_PLAYER_RECORDS;
}

defaultproperties
{
}
