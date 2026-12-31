// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTMedals extends Info
    dependson(BTServer_RecordsData);

enum ERecordMedal
{
    RM_None,
    RM_Sapphire,
    RM_Iron,
    RM_Copper,
    RM_Bronze,
    RM_Silver,
    RM_Gold,
    RM_Architect
};

var private float DisplayWeights[7];

struct MedalBenchmark
{
    var int First, Excluded, Count;
    var float Pace;
};

struct MedalRule
{
    var float Percentile, PaceLimit;
};

var const MedalRule MedalRules[6];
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
        && time == records.Rec[mapIndex].PSRL[0].SRT;
}

// The caller must verify the owner, version and timing context before supplying a target.
// Architect eligibility is a live display distinction and is never written to record flags.
static final function byte GetArchitectDisplayMask(float time, float target, bool bHasComparableTarget, bool bIsOwner)
{
    if (!bHasComparableTarget || bIsOwner || time <= 0.0 || target <= 0.0 || time >= target) {
        return 0;
    }
    return 0x40; // RM_Architect is the seventh display tier.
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

final function GetFeaturedMedal(int playerIndex, out int count, out byte mask)
{
    local int tier, owned;
    local float score, bestScore;

    count = 0;
    mask = 0;
    if (playerIndex < 0 || playerIndex >= RDat.PlayerMedalTotals.Length) {
        return;
    }

    // Visit the highest tier first so it wins equal scores.
    for (tier = ArrayCount(DisplayWeights) - 1; tier >= 0; --tier) {
        owned = RDat.PlayerMedalTotals[playerIndex].Tiers[tier];
        score = owned*DisplayWeights[tier];
        if (score > bestScore) {
            bestScore = score;
            count = owned;
            mask = 1 << tier;
        }
    }
}

final function int GetPlayerMedalTierTotal(int playerIndex, int tierIndex)
{
    if (playerIndex < 0 || playerIndex >= RDat.PlayerMedalTotals.Length
        || tierIndex < 0 || tierIndex >= 7) {
        return 0;
    }
    return RDat.PlayerMedalTotals[playerIndex].Tiers[tierIndex];
}

final function BackfillAchievementProgress(int firstPlayer, int playerCount)
{
    local int playerIndex, endPlayer, tierIndex, medalTotal;

    if (!RDat.bMedalTierTotalsInitialized || RDat.PlayerMedalTotals.Length < BT.PDat.Player.Length) {
        RecountMedals();
    }

    endPlayer = Min(firstPlayer + playerCount, BT.PDat.Player.Length);
    for (playerIndex = firstPlayer; playerIndex < endPlayer; ++playerIndex) {
        medalTotal = GetPlayerMedalTotal(playerIndex);
        BackfillMedalMilestone(playerIndex, 'medals_0', Min(medalTotal, 10));
        BackfillMedalMilestone(playerIndex, 'medals_1', Min(medalTotal, 50));
        BackfillMedalMilestone(playerIndex, 'medals_2', Min(medalTotal, 100));
        BackfillMedalMilestone(playerIndex, 'medals_3', Min(medalTotal, 250));
        BackfillMedalMilestone(playerIndex, 'medals_4', Min(medalTotal, 500));
        BackfillMedalMilestone(playerIndex, 'medals_5', Min(medalTotal, 1000));

        for (tierIndex = 0; tierIndex < 7; ++tierIndex) {
            if (GetPlayerMedalTierTotal(playerIndex, tierIndex) > 0) {
                AwardMedalKindAchievement(playerIndex, tierIndex);
            }
        }
    }
}

final function BackfillNumberOneStars(int firstMap, int mapCount)
{
    local int mapIndex, endMap, recordIndex, recordCount, recordPlayerIndex;
    local float topTime;

    endMap = Min(firstMap + mapCount, RDat.Rec.Length);
    for (mapIndex = firstMap; mapIndex < endMap; ++mapIndex) {
        if (!RDat.IsRankedMap(mapIndex) || RDat.Rec[mapIndex].PSRL.Length == 0) {
            continue;
        }

        topTime = RDat.Rec[mapIndex].PSRL[0].SRT;
        recordCount = RDat.Rec[mapIndex].PSRL.Length;
        for (recordIndex = 0; recordIndex < recordCount
            && RDat.Rec[mapIndex].PSRL[recordIndex].SRT == topTime; ++recordIndex) {
            recordPlayerIndex = RDat.Rec[mapIndex].PSRL[recordIndex].PLs - 1;
            if (BT.PDatManager != none && recordPlayerIndex >= 0
                && recordPlayerIndex < BT.PDat.Player.Length) {
                BT.PDatManager.ProgressAchievementByID(recordPlayerIndex, 'medal_star');
            }
        }
    }
}

private function BackfillMedalMilestone(int playerIndex, name achievementId, int targetProgress)
{
    local int statusIndex, currentProgress;

    statusIndex = BT.PDat.FindAchievementStatusByID(playerIndex, achievementId);
    if (statusIndex >= 0) {
        currentProgress = BT.PDat.Player[playerIndex].Achievements[statusIndex].Progress;
        if (currentProgress < 0) {
            return;
        }
    }

    if (targetProgress > currentProgress) {
        BT.PDatManager.ProgressAchievementByID(playerIndex, achievementId, targetProgress - currentProgress);
    }
}

private function AwardNewMedalAchievements(int playerIndex, int newMedals)
{
    local int tierIndex, medalCount;

    if (newMedals == 0 || BT.PDatManager == none) {
        return;
    }

    medalCount = CountRecordMedals(newMedals);
    if (medalCount > 0) {
        BT.PDatManager.ProgressAchievementByType(playerIndex, 'MedalsEarned', medalCount);
    }

    for (tierIndex = 0; tierIndex < 7; ++tierIndex) {
        if ((newMedals & (1 << tierIndex)) != 0) {
            AwardMedalKindAchievement(playerIndex, tierIndex);
        }
    }
}

private function AwardMedalKindAchievement(int playerIndex, int tierIndex)
{
    local name achievementId;

    if (BT.PDatManager == none) {
        return;
    }

    switch (tierIndex) {
        case 0: achievementId = 'medal_sapphire'; break;
        case 1: achievementId = 'medal_iron'; break;
        case 2: achievementId = 'medal_copper'; break;
        case 3: achievementId = 'medal_bronze'; break;
        case 4: achievementId = 'medal_silver'; break;
        case 5: achievementId = 'medal_gold'; break;
        case 6: achievementId = 'medal_architect'; break;
    }

    if (achievementId != '') {
        BT.PDatManager.ProgressAchievementByID(playerIndex, achievementId);
    }
}

private function int CountRecordMedals(int mask)
{
    local int count;

    mask = mask & 0x7F;
    while (mask != 0) {
        mask = mask & (mask - 1);
        ++count;
    }
    return count;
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
        if (!RDat.HasMedalTargets(mapIndex)) {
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

// Import existing awards silently. They are not new local achievements.
final function bool MergeEarned(int board, int slot, int mask)
{
    local int added;
    added = (mask & 63) & ~class'BTServer_RecordsData'.static.GetEarnedMedalMask(RDat.Rec[board].PSRL[slot].Flags);
    if (added == 0) return false;
    RDat.AddRecordMedals(board, slot, added);
    UpdateTotals(RDat.Rec[board].PSRL[slot].PLs - 1, added, 1);
    BT.RDatManager.MarkDirty();
    return true;
}

final function AwardPersonalBest(int mapIndex, int recordIndex, bool bWasRanked)
{
    if (!RDat.HasMedalTargets(mapIndex)) {
        return;
    }

    if ((!RDat.bGroupTargets && !bWasRanked) || RDat.NeedsMedalBackfill(mapIndex)) {
        BackfillMap(mapIndex, recordIndex, !bWasRanked);
        return;
    }

    AwardMedals(mapIndex, recordIndex);
}

// Find the first position with exactly the same saved time.
static final function int GetTimeRank(BTServer_RecordsData records, int mapIndex, int recordIndex)
{
    local int first, middle;
    local float time;

    time = records.Rec[mapIndex].PSRL[recordIndex].SRT;
    while (first < recordIndex) {
        middle = (first + recordIndex) / 2;
        if (records.Rec[mapIndex].PSRL[middle].SRT < time) {
            first = middle + 1;
        } else {
            recordIndex = middle;
        }
    }
    return first + 1;
}

private static function float PeerTime(
    out array<BTServer_RecordsData.sSoloRecord> records,
    MedalBenchmark benchmark,
    int index)
{
    index += benchmark.First;
    return records[index + int(benchmark.Excluded >= benchmark.First && benchmark.Excluded <= index)].SRT;
}

private static function BuildBenchmark(
    out array<BTServer_RecordsData.sSoloRecord> records,
    int recordIndex,
    out MedalBenchmark benchmark)
{
    // Use the same comparison field before and after a PB replaces the old row.
    benchmark.Excluded = recordIndex;
    // Ignore zero-time placeholders in older records.
    while (benchmark.First < records.Length && records[benchmark.First].SRT <= 0.0) {
        ++benchmark.First;
    }
    benchmark.Count = records.Length - benchmark.First - int(recordIndex >= benchmark.First);
    if (benchmark.Count > 0) {
        benchmark.Pace = PeerTime(records, benchmark, Min(2, (benchmark.Count - 1)/2));
    }
}

private static function float TierTime(
    out array<BTServer_RecordsData.sSoloRecord> records,
    MedalBenchmark benchmark,
    int tier)
{
    local int lower;
    local float position;
    local MedalRule rule;

    rule = default.MedalRules[tier - 1];
    position = (benchmark.Count - 1)*rule.Percentile;
    lower = int(position);
    return FMin(Lerp(position - lower, PeerTime(records, benchmark, lower),
        PeerTime(records, benchmark, Min(lower + 1, benchmark.Count - 1))), benchmark.Pace*rule.PaceLimit);
}

static final function float GetTargetTime(BTServer_RecordsData records, int mapIndex, int recordIndex, int tier)
{
    local MedalBenchmark benchmark;

    if (!records.HasMedalTargets(mapIndex) || tier < 1 || tier > ArrayCount(default.MedalRules)) {
        return 0.0;
    }
    if (records.bGroupTargets)
        return float(records.Rec[mapIndex].GroupTargets[tier-1]) / 1000.0;
    BuildBenchmark(records.Rec[mapIndex].PSRL, recordIndex, benchmark);
    if (benchmark.Count <= 0) {
        return 0.0;
    }
    return TierTime(records.Rec[mapIndex].PSRL, benchmark, tier);
}

final function byte GetMedalForTime(int mapIndex, int recordIndex, float time)
{
    local MedalBenchmark benchmark;
    local int tier;

    if (time <= 0.0 || !RDat.HasMedalTargets(mapIndex)) {
        return 0;
    }
    if (RDat.bGroupTargets) {
        for (tier = 6; tier > 0; --tier)
            if (Round(time * 1000.0) <= RDat.Rec[mapIndex].GroupTargets[tier-1])
                return byte(tier);
        return 0;
    }
    BuildBenchmark(RDat.Rec[mapIndex].PSRL, recordIndex, benchmark);
    if (benchmark.Count <= 0) {
        return 0;
    }

    for (tier = ArrayCount(default.MedalRules); tier > 0; --tier) {
        if (time <= TierTime(RDat.Rec[mapIndex].PSRL, benchmark, tier)) {
            return byte(tier);
        }
    }
    return 0;
}

private function BackfillMap(int mapIndex, optional int submittingRecord, optional bool bNotify)
{
    local int i, count, newMedals;
    local BTClient_ClientReplication client;

    count = RDat.Rec[mapIndex].PSRL.Length;
    for (i = 0; i < count; ++i) {
        newMedals = AwardMedals(mapIndex, i);
        if (bNotify && i != submittingRecord && newMedals != 0) {
            client = none;
            if (BT.FindControllerByPlayerIndex(RDat.Rec[mapIndex].PSRL[i].PLs - 1, client) != none && client != none) {
                client.ClientShowRecordMedals(GetDisplayMask(RDat, mapIndex, i), byte(newMedals),
                    GetPlayerMedalTotal(client.PlayerIndex));
            }
        }
    }

    RDat.SetMedalsInitialized(mapIndex, true);
}

private function int AwardMedals(int mapIndex, int recordIndex)
{
    local int eligibleMedals, newMedals, playerIndex;

    playerIndex = RDat.Rec[mapIndex].PSRL[recordIndex].PLs - 1;
    if (playerIndex < 0 || playerIndex >= BT.PDat.Player.Length) {
        return 0;
    }

    eligibleMedals = (1 << int(GetMedalForTime(mapIndex, recordIndex, RDat.Rec[mapIndex].PSRL[recordIndex].SRT))) - 1;
    newMedals = eligibleMedals & ~class'BTServer_RecordsData'.static.GetEarnedMedalMask(RDat.Rec[mapIndex].PSRL[recordIndex].Flags);
    if (newMedals != 0) {
        RDat.AddRecordMedals(mapIndex, recordIndex, newMedals);
        UpdateTotals(playerIndex, newMedals, 1);
        AwardNewMedalAchievements(playerIndex, newMedals);
    }
    if (IsLeadingTime(RDat, mapIndex, RDat.Rec[mapIndex].PSRL[recordIndex].SRT)) {
        if (BT.PDatManager != none) {
            BT.PDatManager.ProgressAchievementByID(playerIndex, 'medal_star');
        }
    }
    return newMedals;
}

defaultproperties
{
    // Leaderboard display only, Sapphire through Architect.
    DisplayWeights(0)=0.25
    DisplayWeights(1)=0.5
    DisplayWeights(2)=1.0
    DisplayWeights(3)=1.5
    DisplayWeights(4)=3.0
    DisplayWeights(5)=10.0
    DisplayWeights(6)=20.0

    // Sapphire through Gold, capped against the front of the field.
    MedalRules(0)=(Percentile=0.80,PaceLimit=1.80)
    MedalRules(1)=(Percentile=0.65,PaceLimit=1.55)
    MedalRules(2)=(Percentile=0.50,PaceLimit=1.36)
    MedalRules(3)=(Percentile=0.35,PaceLimit=1.23)
    MedalRules(4)=(Percentile=0.20,PaceLimit=1.13)
    MedalRules(5)=(Percentile=0.10,PaceLimit=1.065)
}
