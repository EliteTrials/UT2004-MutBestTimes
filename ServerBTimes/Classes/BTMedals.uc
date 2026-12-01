// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTMedals extends Info;

enum ERecordMedal
{
    RM_None,
    RM_Sapphire,
    RM_Iron,
    RM_Copper,
    RM_Bronze,
    RM_Silver,
    RM_Gold,
    RM_Dev
};

var private MutBestTimes BT;
var private BTServer_RecordsData RDat;

event PostBeginPlay()
{
    BT = MutBestTimes(Owner);
    RDat = BT.RDat;
}

// Persist only the tier bits. The star is a display bit derived from the current fastest time.
static final function bool IsLeadingTime(BTServer_RecordsData records, int mapIndex, float time)
{
    return records.IsRankedMap(mapIndex)
        && class'MutBestTimes'.static.GetFixedTime(time) == class'MutBestTimes'.static.GetFixedTime(records.Rec[mapIndex].PSRL[0].SRT);
}

static final function byte GetDisplayMask(BTServer_RecordsData records, int mapIndex, int recordIndex)
{
    local int mask;

    mask = class'BTServer_RecordsData'.static.GetEarnedMedalMask(records.Rec[mapIndex].PSRL[recordIndex].Flags);
    if (IsLeadingTime(records, mapIndex, records.Rec[mapIndex].PSRL[recordIndex].SRT)) {
        mask = mask | class'BTClient_Resources'.default.MedalStarMask;
    }
    return byte(mask);
}

static final function byte GetHighestMedal(int mask)
{
    local int medal;

    mask = mask & 0x7F;
    while (mask != 0) {
        ++medal;
        mask = mask >> 1;
    }
    return byte(medal);
}

final function FillPlayerTotals(int playerIndex, out BTClient_ClientReplication.sCompetitorStats stats)
{
    local int i;

    if (playerIndex < 0 || playerIndex >= RDat.PlayerMedalTotals.Length) {
        return;
    }
    for (i = 0; i < ArrayCount(stats.MedalsByTier); ++i) {
        stats.MedalsByTier[i] = RDat.PlayerMedalTotals[playerIndex].Tiers[i];
        stats.MedalsEarned += stats.MedalsByTier[i];
    }
}

final function int GetPlayerMedalTotal(int playerIndex)
{
    local int i, total;

    if (playerIndex < 0 || playerIndex >= RDat.PlayerMedalTotals.Length) {
        return 0;
    }
    for (i = 0; i < ArrayCount(RDat.PlayerMedalTotals[playerIndex].Tiers); ++i) {
        total += RDat.PlayerMedalTotals[playerIndex].Tiers[i];
    }
    return total;
}

private function UpdateTotals(int playerIndex, int mask, int delta)
{
    local int tier;

    if (mask == 0 || playerIndex < 0 || playerIndex >= BT.PDat.Player.Length) {
        return;
    }
    if (playerIndex >= RDat.PlayerMedalTotals.Length) {
        RDat.PlayerMedalTotals.Length = BT.PDat.Player.Length;
    }

    while (mask != 0) {
        if ((mask & 1) != 0) {
            RDat.PlayerMedalTotals[playerIndex].Tiers[tier] += delta;
        }
        ++tier;
        mask = mask >> 1;
    }
}

private function RecountMedals()
{
    local int mapIndex, i, count, earned;

    RDat.PlayerMedalTotals.Length = 0;
    RDat.PlayerMedalTotals.Length = BT.PDat.Player.Length;
    for (mapIndex = 0; mapIndex < RDat.Rec.Length; ++mapIndex) {
        count = RDat.Rec[mapIndex].PSRL.Length;
        for (i = 0; i < count; ++i) {
            earned = class'BTServer_RecordsData'.static.GetEarnedMedalMask(RDat.Rec[mapIndex].PSRL[i].Flags);
            if (earned != 0) {
                UpdateTotals(RDat.Rec[mapIndex].PSRL[i].PLs - 1, earned, 1);
            }
        }
    }
    RDat.bMedalTierTotalsInitialized = true;
}

final function InitializeMedals(optional bool bRecount)
{
    local int mapIndex;

    if (bRecount || !RDat.bMedalTierTotalsInitialized) {
        RecountMedals();
    }
    for (mapIndex = 0; mapIndex < RDat.Rec.Length; ++mapIndex) {
        if (!RDat.IsRankedMap(mapIndex)) {
            RDat.SetMedalsInitialized(mapIndex, false);
        } else if (RDat.NeedsMedalBackfill(mapIndex)) {
            BackfillMap(mapIndex);
        }
    }
}

final function RemoveMapFromTotals(int mapIndex)
{
    local int i;

    for (i = 0; i < RDat.Rec[mapIndex].PSRL.Length; ++i) {
        RemoveFromTotal(RDat.Rec[mapIndex].PSRL[i].PLs - 1, RDat.Rec[mapIndex].PSRL[i].Flags);
    }
}

final function RemoveFromTotal(int playerIndex, int flags)
{
    UpdateTotals(playerIndex, class'BTServer_RecordsData'.static.GetEarnedMedalMask(flags), -1);
}

final function AwardPersonalBest(int mapIndex, int recordIndex, bool bWasRanked)
{
    local int rank;
    local float averageTime;

    if (!RDat.IsRankedMap(mapIndex)) {
        return;
    }

    if (!bWasRanked || RDat.NeedsMedalBackfill(mapIndex)) {
        BackfillMap(mapIndex, recordIndex, !bWasRanked);
        return;
    }

    rank = GetTimeRank(RDat, mapIndex, recordIndex);
    if (rank > 5) {
        averageTime = BT.MedalTarget.GetMeanTime(mapIndex);
    }
    AwardMedals(mapIndex, recordIndex, rank, averageTime);
}

// Find the first position in the tied group using the same timing precision as the HUD.
static final function int GetTimeRank(BTServer_RecordsData records, int mapIndex, int recordIndex)
{
    local int first, middle;
    local float time;

    time = class'MutBestTimes'.static.GetFixedTime(records.Rec[mapIndex].PSRL[recordIndex].SRT);
    while (first < recordIndex) {
        middle = (first + recordIndex) / 2;
        if (class'MutBestTimes'.static.GetFixedTime(records.Rec[mapIndex].PSRL[middle].SRT) < time) {
            first = middle + 1;
        } else {
            recordIndex = middle;
        }
    }
    return first + 1;
}

static final function int GetEligibleMedalMask(int rank, float time, float averageTime)
{
    return (1 << GetRecordMedal(rank, time, averageTime)) - 1;
}

private function BackfillMap(int mapIndex, optional int submittingRecord, optional bool bNotify)
{
    local int i, rank, count, newMedals;
    local float time, previousTime, averageTime;
    local BTClient_ClientReplication client;

    count = RDat.Rec[mapIndex].PSRL.Length;
    averageTime = BT.MedalTarget.GetMeanTime(mapIndex);
    for (i = 0; i < count; ++i) {
        time = class'MutBestTimes'.static.GetFixedTime(RDat.Rec[mapIndex].PSRL[i].SRT);
        if (i == 0 || time != previousTime) {
            rank = i + 1;
            previousTime = time;
        }

        newMedals = AwardMedals(mapIndex, i, rank, averageTime);
        if (bNotify && i != submittingRecord && newMedals != 0) {
            client = none;
            if (BT.FindPCByPlayerSlot(RDat.Rec[mapIndex].PSRL[i].PLs - 1, client) != none && client != none) {
                client.ClientShowRecordMedals(GetDisplayMask(RDat, mapIndex, i), byte(newMedals),
                    GetPlayerMedalTotal(client.myPlayerSlot));
            }
        }
    }

    RDat.SetMedalsInitialized(mapIndex, true);
}

private function int AwardMedals(int mapIndex, int recordIndex, int rank, float averageTime)
{
    local int eligibleMedals, newMedals, playerIndex;

    playerIndex = RDat.Rec[mapIndex].PSRL[recordIndex].PLs - 1;
    if (playerIndex < 0 || playerIndex >= BT.PDat.Player.Length) {
        return 0;
    }

    eligibleMedals = GetEligibleMedalMask(rank, RDat.Rec[mapIndex].PSRL[recordIndex].SRT, averageTime);
    newMedals = eligibleMedals & ~class'BTServer_RecordsData'.static.GetEarnedMedalMask(RDat.Rec[mapIndex].PSRL[recordIndex].Flags);
    if (newMedals != 0) {
        RDat.AddRecordMedals(mapIndex, recordIndex, newMedals);
        UpdateTotals(playerIndex, newMedals, 1);
    }
    return newMedals;
}

final static function ERecordMedal GetRecordMedal(int rank, float recordTime, float avgTime)
{
    if (rank == 1)
        return RM_Gold;

    if (rank == 2)
        return RM_Silver;

    if (rank == 3)
        return RM_Bronze;

    if (rank == 4)
        return RM_Copper;

    if (rank == 5)
        return RM_Iron;

    if (recordTime < avgTime)
        return RM_Sapphire;

    return RM_None;
}
