//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTAchievements extends Object
    config(BTAchievements)
    perobjectconfig;

const CONFIG_NAME = "Custom";
const ACHIEVEMENT_LOOKUP_BUCKETS = 4093;

/** List of categories for achievements such as "Records", "Trophies". */
var() array<BTClient_ClientReplication.sAchievementCategory> Categories;
var config array<BTClient_ClientReplication.sAchievementCategory> CustomCategories;

/** A structure that defines an earnable achievement. */
struct sAchievement
{
    /** Title of the achievement e.g. "Recwhore" */
    var string Title;

    /** Identity of the achievement, used to identifiy which achievement an user has achieved.
        Changing this will make the players that have earned this achievement obsolete. */
    var name ID;

    /** The @Id of a sCategory to bind to. */
    var string CatID;

    /**
     * A defined type to track the current achievements progress
     * - e.g. built-in "RecordsCount", or a custom defined type to be used in sync with @CompletionType.
     */
    var name Type;

    /** A defined type to progress when this achievement completes! */
    var name CompletionType;

    /** Amount of @Type's progress necessary to earn the achievement. */
    var int Count;

    /** A description of the achievement. */
    var string Description;

    /** Icon portraying the achievement. */
    var string Icon;

    /** Value of the achievement. */
    var int Points;

    /** The GUI color for the special effects. */
    var Color EffectColor;

    /** Optional animated treatment for this achievement's personal title. */
    var BTClient_ClientReplication.ETitleEffectType EffectType;

    /** Reward to be given on completion of this achievement. Add multiple rewards by splitting with a semicolon. */
    var string ItemRewardId;
};

/** Collection of achievements that players are able to complete. */
var() array<sAchievement> Achievements;
var config array<sAchievement> CustomAchievements;

var private int LastAchievementsCount;

struct sAchievementLookupEntry
{
    var name ID;
    var int AchievementIndex, Next;
};

var private transient array<int> AchievementLookupBuckets;
var private transient array<sAchievementLookupEntry> AchievementLookupEntries;
var private transient int AchievementLookupCount;
var private transient bool bAchievementLookupReady;

/** Defines a map trigger for particular achievements. */
struct sMapTrigger
{
    var string MapTitle;
    var float Time;
    var name Event;
    var name Target;
    var bool bCount;
};
var() array<sMapTrigger> MapTriggers;
var config array<sMapTrigger> CustomMapTriggers;

/** Achievement goals completed by accepted map pickups. */
struct sMapPickupAchievement
{
    var string MapTitle;
    var name PickupActorName;
    var name AchievementId;
    /** Set to -1 when prior accepted pickups are unrestricted. */
    var int MaxPriorPickups;
    var int HealthMustExceed;
    var bool bCheckBeforePickup;
    var bool bCheckMaxZSinceRunStart;
    var float MaxZSinceRunStart;
};
var() array<sMapPickupAchievement> MapPickupAchievements;
var config array<sMapPickupAchievement> CustomMapPickupAchievements;

struct sMapAchievement
{
    var name ID;
    var BTClient_ClientReplication.sAchievementState State;
};

struct sAchievementProgressBackfill
{
    var int Tier0To3, Tier4To6, Tier7To8, Tier9, Tier10To11, Tier12;
    var int AllMapRecords, RegularMapRecords;
};

var private array<sMapAchievement> MapAchievements;
var private array<int> ActiveMapTriggers;
var private transient array<sAchievementProgressBackfill> AchievementProgressByPlayer;
var name MapCompletionAchievementType;

final function string GetCategoryIcon(string categoryId)
{
    local int i;

    for( i = 0; i < Categories.Length; ++ i )
    {
        if( Categories[i].Id ~= categoryId && Categories[i].Icon != "" )
        {
            return Categories[i].Icon;
        }
    }

    for( i = 0; i < Achievements.Length; ++ i )
    {
        if( Achievements[i].CatID ~= categoryId && Achievements[i].Icon != "" )
        {
            return Achievements[i].Icon;
        }
    }

    return "ClientBTimes@CLIENT_PACKAGE_VERSION@.AchievementCategoryDefault";
}

/** Necessary to load up the achievements collection. */
final static function BTAchievements Load()
{
    local BTAchievements achievementsManager;
    local int i, j;

    achievementsManager = new (none, CONFIG_NAME) default.Class;

    j = achievementsManager.Categories.Length;
    if( j > 0 )
    {
        achievementsManager.Categories.insert(j, achievementsManager.CustomCategories.Length);
        for( i = 0; i < achievementsManager.CustomCategories.Length; ++ i ) {
            achievementsManager.Categories[j + i] = achievementsManager.CustomCategories[i];
        }
    }

    j = achievementsManager.Achievements.Length;
    if( j > 0 )
    {
        achievementsManager.Achievements.insert(j, achievementsManager.CustomAchievements.Length);
        for( i = 0; i < achievementsManager.CustomAchievements.Length; ++ i ) {
            achievementsManager.Achievements[j + i] = achievementsManager.CustomAchievements[i];
        }
    }

    j = achievementsManager.MapTriggers.Length;
    if( j > 0 )
    {
        achievementsManager.MapTriggers.insert(j, achievementsManager.CustomMapTriggers.Length);
        for( i = 0; i < achievementsManager.CustomMapTriggers.Length; ++ i ) {
            achievementsManager.MapTriggers[j + i] = achievementsManager.CustomMapTriggers[i];
        }
    }

    j = achievementsManager.MapPickupAchievements.Length;
    if (achievementsManager.CustomMapPickupAchievements.Length > 0) {
        achievementsManager.MapPickupAchievements.insert(j, achievementsManager.CustomMapPickupAchievements.Length);
        for (i = 0; i < achievementsManager.CustomMapPickupAchievements.Length; ++i) {
            achievementsManager.MapPickupAchievements[j + i] = achievementsManager.CustomMapPickupAchievements[i];
        }
    }
    achievementsManager.BuildAchievementLookup();
    return achievementsManager;
}

final function InitForMap(MutBestTimes BT, string mapTitle)
{
    local int i, j;
    local name eventId;

    for (i = 0; i < MapTriggers.Length; ++i) {
        if (!CmpWithAsterik(MapTriggers[i].MapTitle, mapTitle)
            && !CmpWithAsterik(MapTriggers[i].MapTitle, BT.CurrentMapName)) {
            continue;
        }

        // The first matching trigger for an event determines its achievement and time limit.
        eventId = MapTriggers[i].Event;
        for (j = 0; j < ActiveMapTriggers.Length; ++j) {
            if (MapTriggers[ActiveMapTriggers[j]].Event == eventId) {
                break;
            }
        }
        if (j < ActiveMapTriggers.Length) {
            continue;
        }

        ActiveMapTriggers[j] = i;
        if (eventId != '') {
            BT.Spawn(class'BTServer_AchievementListener', BT, eventId);
        }
        RegisterMapAchievement(MapTriggers[i].Target);
    }

    if (BT.bSoloMap && !BT.bGroupMap) {
        if (Left(mapTitle, 13) == "TechChallenge") {
            MapCompletionAchievementType = 'FinishTech';
        } else if (Left(mapTitle, 9) == "EgyptRuin") {
            MapCompletionAchievementType = 'FinishRuin';
        }

        if (MapCompletionAchievementType != '') {
            RegisterMapAchievementType(MapCompletionAchievementType);
        }
    }
}

final function RegisterMapAchievement(name achievementId)
{
    local int index;
    local sAchievement achievement;
    local sMapAchievement entry;

    if (HasMapAchievement(achievementId)) {
        return;
    }

    index = FindAchievementByID(achievementId);
    if (index < 0) {
        return;
    }

    achievement = Achievements[index];
    entry.ID = achievementId;
    entry.State.Title = achievement.Title;
    entry.State.Description = achievement.Description;
    entry.State.Icon = achievement.Icon;
    if (entry.State.Icon == "") {
        entry.State.Icon = GetCategoryIcon(achievement.CatID);
    }
    entry.State.Count = achievement.Count;
    entry.State.Points = achievement.Points;
    entry.State.EffectColor = achievement.EffectColor;
    MapAchievements[MapAchievements.Length] = entry;
    if (achievement.CompletionType != '') {
        RegisterMapAchievementType(achievement.CompletionType);
    }
}

final function PrepareMapPickupAchievements(MutBestTimes BT, string mapTitle)
{
    local int i;
    local sMapPickupAchievement goal;
    local BTServer_MapAchievementTracker tracker;

    for (i = 0; i < MapPickupAchievements.Length; ++i) {
        goal = MapPickupAchievements[i];
        if (!CmpWithAsterik(goal.MapTitle, mapTitle)
            && !CmpWithAsterik(goal.MapTitle, BT.CurrentMapName)) {
            continue;
        }
        if (FindAchievementByID(goal.AchievementId) < 0) {
            continue;
        }

        tracker = BT.GetOrCreateMapAchievementTracker();
        if (tracker == none) {
            continue;
        }

        tracker.AddPickupGoal(goal.PickupActorName, goal.AchievementId, goal.MaxPriorPickups,
            goal.HealthMustExceed, goal.bCheckBeforePickup, goal.bCheckMaxZSinceRunStart, goal.MaxZSinceRunStart);
        RegisterMapAchievement(goal.AchievementId);
    }
}

private final function RegisterMapAchievementType(name achievementType)
{
    local int i;

    for (i = 0; i < Achievements.Length; ++i) {
        if (Achievements[i].Type == achievementType) {
            RegisterMapAchievement(Achievements[i].ID);
        }
    }
}

final function bool HasMapAchievement(name achievementId)
{
    local int i;

    for (i = 0; i < MapAchievements.Length; ++i) {
        if (MapAchievements[i].ID == achievementId) {
            return true;
        }
    }
    return false;
}

final function SendMapAchievements(BTServer_PlayersData players, BTClient_ClientReplication client)
{
    local int i, achievementSlot;
    local BTClient_ClientReplication.sAchievementState achievement;

    for (i = 0; i < MapAchievements.Length; ++i) {
        achievement = MapAchievements[i].State;
        achievementSlot = players.FindAchievementStatusByID(client.PlayerIndex, MapAchievements[i].ID);
        if (achievementSlot >= 0) {
            achievement.Progress = Min(players.Player[client.PlayerIndex].Achievements[achievementSlot].Progress, achievement.Count);
        }
        client.ClientReceiveBriefingAchievement(achievement);
    }
}

final function int FindAchievementByTitle( string title )
{
    local int i;

    for( i = 0; i < Achievements.Length; ++ i )
    {
        if( Achievements[i].Title ~= title )
        {
            return i;
        }
    }
    return -1;
}

final function Color GetCategoryEffectColor(string categoryId)
{
    local int i;
    local Color effectColor;

    for (i = 0; i < Achievements.Length; ++i) {
        if (Achievements[i].CatID ~= categoryId && Achievements[i].EffectColor.A > 0) {
            return Achievements[i].EffectColor;
        }
    }

    return effectColor;
}

final function int FindAchievementByID( name id )
{
    local int bucket, entry, visited;

    if (!bAchievementLookupReady || AchievementLookupCount != Achievements.Length) {
        BuildAchievementLookup();
    }
    if (id == '') {
        return -1;
    }

    bucket = GetAchievementLookupBucket(id);
    entry = AchievementLookupBuckets[bucket];
    for (visited = 0; entry >= 0 && entry < AchievementLookupEntries.Length
        && visited < AchievementLookupEntries.Length; ++visited) {
        if (AchievementLookupEntries[entry].ID == id) {
            return AchievementLookupEntries[entry].AchievementIndex;
        }
        entry = AchievementLookupEntries[entry].Next;
    }

    return -1;
}

private function BuildAchievementLookup()
{
    local int i, bucket, entry;

    AchievementLookupBuckets.Length = ACHIEVEMENT_LOOKUP_BUCKETS;
    for (i = 0; i < AchievementLookupBuckets.Length; ++i) {
        AchievementLookupBuckets[i] = -1;
    }
    AchievementLookupEntries.Length = 0;

    // Build backwards so collisions retain the original first-match order.
    for (i = Achievements.Length - 1; i >= 0; --i) {
        if (Achievements[i].ID == '') {
            continue;
        }

        bucket = GetAchievementLookupBucket(Achievements[i].ID);
        entry = AchievementLookupEntries.Length;
        AchievementLookupEntries.Length = entry + 1;
        AchievementLookupEntries[entry].ID = Achievements[i].ID;
        AchievementLookupEntries[entry].AchievementIndex = i;
        AchievementLookupEntries[entry].Next = AchievementLookupBuckets[bucket];
        AchievementLookupBuckets[bucket] = entry;
    }

    AchievementLookupCount = Achievements.Length;
    bAchievementLookupReady = true;
}

private function int GetAchievementLookupBucket(name id)
{
    local string key;
    local int hash, keyLength;

    key = Caps(string(id));
    keyLength = Len(key);
    hash = Asc(Left(key, 1)) % ACHIEVEMENT_LOOKUP_BUCKETS;
    if (keyLength > 1) {
        hash = (hash*31 + Asc(Mid(key, 1, 1))) % ACHIEVEMENT_LOOKUP_BUCKETS;
    }
    if (keyLength > 2) {
        hash = (hash*31 + Asc(Mid(key, 2, 1))) % ACHIEVEMENT_LOOKUP_BUCKETS;
    }
    if (keyLength > 3) {
        hash = (hash*31 + Asc(Mid(key, keyLength - 1, 1))) % ACHIEVEMENT_LOOKUP_BUCKETS;
    }
    return (hash*31 + keyLength) % ACHIEVEMENT_LOOKUP_BUCKETS;
}

// Note:Do not modify the struct because it is copied not passed!
final function sAchievement GetAchievementByID( name id )
{
    local sAchievement result;
    local int index;

    index = FindAchievementByID(id);
    if (index >= 0) {
        return Achievements[index];
    }

    return result;
}

final function int FindAchievementsByType( name type, out array<int> collection )
{
    local int i;

    for( i = 0; i < Achievements.Length; ++ i )
    {
        if( Achievements[i].Type == type )
        {
            collection.Insert( 0, 1 );
            collection[0] = i;
        }
    }
    return collection.Length;
}

final function int GetCountForAchievement( name id )
{
    local int achIndex;

    achIndex = FindAchievementByID( id );
    if( achIndex == -1 )
        return 0;

    return Achievements[achIndex].Count;
}

private final function int GetMapTierAchievementGroup(float mapTier)
{
    if (mapTier >= 0.0 && mapTier <= 3.0) {
        return 0;
    }
    if (mapTier > 3.0 && mapTier <= 6.0) {
        return 1;
    }
    if (mapTier > 6.0 && mapTier < 9.0) {
        return 2;
    }
    if (mapTier == 9.0) {
        return 3;
    }
    if (mapTier > 9.0 && mapTier < 12.0) {
        return 4;
    }
    if (mapTier == 12.0) {
        return 5;
    }
    return -1;
}

final function ProgressMapTierCompletion(MutBestTimes BT, int playerIndex, int mapIndex)
{
    local name achievementType;
    local int tierGroup;

    tierGroup = GetMapTierAchievementGroup(BT.RDat.EffectiveTier(mapIndex));
    switch (tierGroup) {
        case 0: achievementType = 'FinishTier0To3'; break;
        case 1: achievementType = 'FinishTier4To6'; break;
        case 2: achievementType = 'FinishTier7To8'; break;
        case 3: achievementType = 'FinishTier9'; break;
        case 4: achievementType = 'FinishTier10To11'; break;
        case 5: achievementType = 'FinishTier12'; break;
    }

    if (achievementType != '') {
        BT.PDatManager.ProgressAchievementByType(playerIndex, achievementType, 1);
    }
}

final function PrepareAchievementProgressBackfill(MutBestTimes BT, bool bMapTiers, bool bDistinctMaps)
{
    local int mapIndex, recordIndex, playerIndex, tierGroup;
    local bool bRegularMap;

    AchievementProgressByPlayer.Length = 0;
    AchievementProgressByPlayer.Length = BT.PDat.Player.Length;
    if (AchievementProgressByPlayer.Length == 0) {
        return;
    }

    for (mapIndex = 0; mapIndex < BT.RDat.Rec.Length; ++mapIndex) {
        if (bMapTiers) {
            tierGroup = GetMapTierAchievementGroup(BT.RDat.EffectiveTier(mapIndex));
        } else {
            tierGroup = -1;
        }
        bRegularMap = false;
        if (bDistinctMaps) {
            bRegularMap = class'BTServer_RegularMode'.static.IsRegular(BT.RDat.Rec[mapIndex].TMN);
        }

        for (recordIndex = 0; recordIndex < BT.RDat.Rec[mapIndex].PSRL.Length; ++recordIndex) {
            playerIndex = BT.RDat.Rec[mapIndex].PSRL[recordIndex].PLs - 1;
            // Older or partially restored records may have no matching player.
            if (playerIndex < 0 || playerIndex >= AchievementProgressByPlayer.Length) {
                continue;
            }
            switch (tierGroup) {
                case 0: ++AchievementProgressByPlayer[playerIndex].Tier0To3; break;
                case 1: ++AchievementProgressByPlayer[playerIndex].Tier4To6; break;
                case 2: ++AchievementProgressByPlayer[playerIndex].Tier7To8; break;
                case 3: ++AchievementProgressByPlayer[playerIndex].Tier9; break;
                case 4: ++AchievementProgressByPlayer[playerIndex].Tier10To11; break;
                case 5: ++AchievementProgressByPlayer[playerIndex].Tier12; break;
            }
            if (bDistinctMaps) {
                ++AchievementProgressByPlayer[playerIndex].AllMapRecords;
                if (bRegularMap) {
                    ++AchievementProgressByPlayer[playerIndex].RegularMapRecords;
                }
            }
        }
    }
}

final function BackfillMapTierProgress(MutBestTimes BT, int firstPlayer, int playerCount)
{
    local int playerIndex, endPlayer;

    endPlayer = Min(firstPlayer + playerCount, Min(BT.PDat.Player.Length, AchievementProgressByPlayer.Length));
    for (playerIndex = firstPlayer; playerIndex < endPlayer; ++playerIndex) {
        BackfillMapTierMilestone(BT, playerIndex, 'map_tier_0_3', AchievementProgressByPlayer[playerIndex].Tier0To3);
        BackfillMapTierMilestone(BT, playerIndex, 'map_tier_4_6', AchievementProgressByPlayer[playerIndex].Tier4To6);
        BackfillMapTierMilestone(BT, playerIndex, 'map_tier_7_8', AchievementProgressByPlayer[playerIndex].Tier7To8);
        BackfillMapTierMilestone(BT, playerIndex, 'map_tier_9', AchievementProgressByPlayer[playerIndex].Tier9);
        BackfillMapTierMilestone(BT, playerIndex, 'map_tier_10_11', AchievementProgressByPlayer[playerIndex].Tier10To11);
        BackfillMapTierMilestone(BT, playerIndex, 'map_tier_12', AchievementProgressByPlayer[playerIndex].Tier12);
        BackfillMapTierMilestone(BT, playerIndex, 'map_tier_12_10', AchievementProgressByPlayer[playerIndex].Tier12);
        BackfillMapTierMilestone(BT, playerIndex, 'map_tier_12_25', AchievementProgressByPlayer[playerIndex].Tier12);
    }
}

final function BackfillDistinctMapRecordProgress(MutBestTimes BT, int firstPlayer, int playerCount)
{
    local int playerIndex, endPlayer;

    endPlayer = Min(firstPlayer + playerCount, Min(BT.PDat.Player.Length, AchievementProgressByPlayer.Length));
    for (playerIndex = firstPlayer; playerIndex < endPlayer; ++playerIndex) {
        BackfillDistinctMapRecordMilestone(BT, playerIndex, 'records_6', AchievementProgressByPlayer[playerIndex].AllMapRecords);
        BackfillDistinctMapRecordMilestone(BT, playerIndex, 'records_7', AchievementProgressByPlayer[playerIndex].RegularMapRecords);
    }
}

final function ClearAchievementProgressBackfill()
{
    AchievementProgressByPlayer.Length = 0;
}

final function ProgressDistinctMapRecordAchievements(MutBestTimes BT, int playerIndex, int mapIndex)
{
    BT.PDatManager.ProgressAchievementByID(playerIndex, 'records_6', 1);
    if (class'BTServer_RegularMode'.static.IsRegular(BT.RDat.Rec[mapIndex].TMN)) {
        BT.PDatManager.ProgressAchievementByID(playerIndex, 'records_7', 1);
    }
}

private function BackfillDistinctMapRecordMilestone(
    MutBestTimes BT,
    int playerIndex,
    name achievementId,
    int targetProgress)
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

private function BackfillMapTierMilestone(MutBestTimes BT, int playerIndex, name achievementId, int targetProgress)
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

final static function bool CmpWithAsterik(string a, string b)
{
    local int asterik;

    asterik = InStr( a, "*" );
    return a ~= b
        || (asterik != -1 && Left( a, asterik ) ~= Left( b, asterik ));
}

final function bool TestMapTrigger(out name target, float recordTime, optional name eventId)
{
    local int i, triggerIndex;
    local float timeLimit;

    for (i = 0; i < ActiveMapTriggers.Length; ++i) {
        triggerIndex = ActiveMapTriggers[i];
        if (MapTriggers[triggerIndex].Event != eventId) {
            continue;
        }

        target = MapTriggers[triggerIndex].Target;
        timeLimit = MapTriggers[triggerIndex].Time;
        if (eventId == '') {
            return recordTime <= timeLimit || timeLimit == -1;
        }
        return timeLimit <= 0 || recordTime <= timeLimit;
    }
    return false;
}

defaultproperties
{
    // Achievements related to Trials.
    Categories(0)=(Name="Trials",ID="cat_trials",Icon="ClientBTimes@CLIENT_PACKAGE_VERSION@.AchievementCategoryTrials")
    // Achievements that are related with records.
    Categories(1)=(Name="Records",ID="cat_records",ParentId="cat_trials",Icon="ClientBTimes@CLIENT_PACKAGE_VERSION@.AchievementCategoryRecords")
    Categories(2)=(Name="Map Challenges",ID="cat_map",ParentId="cat_trials",Icon="ClientBTimes@CLIENT_PACKAGE_VERSION@.AchievementCategoryMapChallenges")
    // Achievements that are generated on a daily basis.
    Categories(3)=(Name="Daily Trophies",ID="cat_trophies",ParentId="cat_map",Icon="ClientBTimes@CLIENT_PACKAGE_VERSION@.AchievementCategoryDailyTrophies")
    Categories(4)=(Name="Shield Gun Base Part 1",ID="cat_shieldgunbase",ParentId="cat_map",Icon="AS_FX_TX.Icons.ScoreBoard_Objective_Final")
    Categories(5)=(Name="Progression",ID="cat_server",Icon="ClientBTimes@CLIENT_PACKAGE_VERSION@.AchievementCategoryServer")
    Categories(6)=(Name="Medals & Rankings",ID="cat_medals_rankings",ParentId="cat_trials",Icon="ClientBTimes@CLIENT_PACKAGE_VERSION@.AchievementCategoryMastery")
    Categories(7)=(Name="Difficulty Mastery",ID="cat_map_difficulty",ParentId="cat_trials",Icon="ClientBTimes@CLIENT_PACKAGE_VERSION@.AchievementCategoryMastery")

    // Record Count kinds
    Achievements(0)=(Title="Record Rookie",ID=recwhore_0,CatID="cat_records",Type=RecordsCount,Count=1,Description="Set your first personal best",Points=1,EffectColor=(B=255,A=255))
    Achievements(1)=(Title="Record Seeker",ID=recwhore_1,CatID="cat_records",Type=RecordsCount,Count=5,Description="Set 5 personal bests",Points=2,EffectColor=(B=255,A=255))
    Achievements(2)=(Title="Record Hunter",ID=recwhore_2,CatID="cat_records",Type=RecordsCount,Count=20,Description="Set 20 personal bests",Points=2,EffectColor=(B=255,A=255))
    Achievements(3)=(Title="Record Addict",ID=recwhore_3,CatID="cat_records",Type=RecordsCount,Count=50,Description="Set 50 personal bests",Points=5,EffectColor=(B=255,A=255))
    Achievements(4)=(Title="Record Machine",ID=recwhore_4,CatID="cat_records",Type=RecordsCount,Count=100,Description="Set 100 personal bests",Points=10,EffectColor=(B=255,A=255))

    Achievements(5)=(Title="TechChallenge Whore",ID=map_1,Count=50,CatID="cat_map",Type=FinishTech,Description="Complete TechChallenge maps 50 times",Points=2,EffectColor=(R=255,G=165,A=255))
    Achievements(6)=(Title="Eliot's Disciple",ID=map_2,CatID="cat_map",Description="Set a personal best of 4 minutes or less on Eliot'sTrial",Points=10,EffectColor=(R=255,G=165,A=255))

    Achievements(7)=(Title="Checkpoint Tourist",ID=checkpoint_1,CatID="cat_trials",Type=CheckpointUses,Count=10,Description="Reach 10 Checkpoints",Points=1,EffectColor=(G=128,B=128,A=255))
    Achievements(8)=(Title="Epic Failer",ID=clientspawn_1,CatID="cat_trials",Description="Set a personal checkpoint using !cp in chat",Points=1,EffectColor=(G=128,B=128,A=255))
    Achievements(9)=(Title="Jani's Nemesis",ID=jani_1,CatID="cat_trials",Description="Insult one of Jani's maps while playing it",Points=1,EffectColor=(G=128,B=128,A=255))
    Achievements(10)=(Title="Team Player",ID=mode_1,CatID="cat_trials",Description="Complete a Group map",Points=5,EffectColor=(G=128,B=128,A=255))
    Achievements(11)=(Title="The Regular",ID=mode_2,CatID="cat_trials",Description="Complete a Regular map",Points=2,EffectColor=(G=128,B=128,A=255))
    Achievements(12)=(Title="Lone Wolf",ID=mode_3,CatID="cat_trials",Type=FinishSolo,Count=20,Description="Complete Solo maps 20 times",Points=5,EffectColor=(G=128,B=128,A=255))

    Achievements(13)=(Title="Newcomer",ID=level_0,CatID="cat_server",Type=LevelUp,Count=2,Description="Reach level 2",Points=1)
    Achievements(14)=(Title="Apprentice",ID=level_2,CatID="cat_server",Type=LevelUp,Count=8,Description="Reach level 8",Points=2)
    Achievements(15)=(Title="Experienced",ID=level_3,CatID="cat_server",Type=LevelUp,Count=20,Description="Reach level 20",Points=2)
    Achievements(16)=(Title="Fast Learner",ID=experience_0,CatID="cat_server",Description="Earn 64 experience from one action",Points=2)
    Achievements(17)=(Title="Customer",ID=store_0,CatID="cat_server",Description="Purchase your first item from the store",Points=1,EffectColor=(G=128,B=128,A=255))
    Achievements(18)=(Title="Veteran",ID=level_4,CatID="cat_server",Description="Reach level 50",Points=5)
    Achievements(19)=(Title="Elite Veteran",ID=level_5,CatID="cat_server",Description="Reach level 100",Points=5)

    Achievements(20)=(Title="Trial Enthusiast",ID=finish_0,CatID="cat_trials",Type=Finish,Count=200,Description="Complete Trial maps 200 times",Points=5,EffectColor=(G=128,B=128,A=255))
    Achievements(21)=(Title="Dead Even",ID=tie_0,CatID="cat_records",Type=Tied,Count=5,Description="Tie a Solo personal best 5 times",Points=5,EffectColor=(B=255,A=255))
    Achievements(22)=(Title="Ghostrunner",ID=ghost_0,CatID="cat_trials",Description="Unlock your first ghost",Points=5,EffectColor=(G=128,B=128,A=255))
    Achievements(23)=(Title="One Grand Run",ID=points_0,CatID="cat_records",Description="Set a personal best with a rating of 1000 or higher",Points=2,EffectColor=(B=255,A=255))
    Achievements(24)=(Title="Ahead of the Curve",ID=points_1,CatID="cat_records",Description="Set a personal best with a rating of 1100 or higher",Points=2,EffectColor=(B=255,A=255))
    Achievements(25)=(Title="Leaving the Pack Behind",ID=points_2,CatID="cat_records",Description="Set a personal best with a rating of 1200 or higher",Points=3,EffectColor=(B=255,A=255))
    Achievements(26)=(Title="The Benchmark",ID=points_3,CatID="cat_records",Description="Set a personal best with a rating of 1300 or higher",Points=5,EffectColor=(R=255,B=255,A=255))
    Achievements(27)=(Title="Holiday Loner",ID=holiday_0,CatID="cat_trials",Description="Spawn at a checkpoint during a BestTimes holiday",Points=1,EffectColor=(G=128,B=128,A=255))
    Achievements(28)=(Title="Robin Hood",ID=records_0,CatID="cat_records",Type=StealRecord,Count=50,Description="Take 50 first-place records from other players",Points=20,EffectColor=(B=255,A=255))
    Achievements(29)=(Title="Who's Bad?",ID=map_3,CatID="cat_map",Description="Set a personal best on Blood On The Floor",Points=10,EffectColor=(R=255,G=165,A=255))
    Achievements(30)=(Title="Old School",ID=map_5,CatID="cat_map",Description="Set a personal best of 4 minutes or less on any RoomTrials map",Points=5,EffectColor=(R=255,G=165,A=255))
    Achievements(31)=(Title="Touchy",ID=sirdicky,CatID="cat_trials",Description="Meet Dicky",Points=1,EffectColor=(G=128,B=128,A=255))
    Achievements(32)=(Title="Nightcrawler",ID=mode_3_night,CatID="cat_trials",Description="Complete a Solo map at night",Points=1,EffectColor=(G=128,B=128,A=255))
    Achievements(33)=(Title="Familiar Face",ID=playtime_0,CatID="cat_server",Description="Accumulate 10 hours of playtime on this server",Points=2,EffectColor=(R=255,B=255,A=255))
    Achievements(34)=(Title="Permanent Resident",ID=playtime_1,CatID="cat_server",Description="Accumulate 1,000 hours of playtime on this server",Points=10,EffectColor=(R=255,B=255,A=255))
    Achievements(35)=(Title="Definitely Not Biased",ID=quality_0,CatID="cat_trials",Type=FinishQuality,Count=10,Description="Complete maps designed by Eliot or Haydon 10 times",Points=5,EffectColor=(G=128,B=128,A=255))
    Achievements(36)=(Title="Daily Chores",ID=challenge_0,CatID="cat_trophies",Type=FinishDailyChallenge,Count=25,Description="Earn 25 daily challenge trophies",Points=10)
    Achievements(37)=(Title="High Achiever",ID=ach_0,CatID="cat_server",Description="Earn 30 accolades",Points=5)
    Achievements(38)=(Title="Never Forget",ID=records_1,CatID="cat_records",Description="Lose 5 records between server visits",Points=1,EffectColor=(B=255,A=255))
    Achievements(39)=(Title="Big Spender",ID=store_2,CatID="cat_server",Description="Purchase 10 items from the store",Points=2)
    Achievements(40)=(Title="Tomb Raider",ID=map_6,CatID="cat_map",Type=FinishRuin,Count=15,Description="Complete EgyptRuin maps 15 times",Points=5)
    Achievements(41)=(Title="Birthday Guest",ID=eliot_0,CatID="cat_server",Description="Wish Eliot a happy birthday on August 26th",Points=1)
    Achievements(42)=(Title="Objective Camper",ID=obj_0,CatID="cat_trials",Description="Complete 10,000 objectives",Points=5)

    Achievements(43)=(Title="Solo Master",ID=records_3,CatID="cat_records",Description="Set personal bests on 50 different Solo maps",Points=5,EffectColor=(B=255,A=255))
    Achievements(44)=(Title="Regular Master",ID=records_4,CatID="cat_records",Description="Set personal bests on 10 different Regular maps",Points=5,EffectColor=(B=255,A=255))
    Achievements(45)=(Title="Group Master",ID=records_5,CatID="cat_records",Description="Set personal bests on 4 different Group maps",Points=5,EffectColor=(B=255,A=255))
    Achievements(46)=(Title="Trials Master",ID=ach_1,CatID="cat_records",Description="Earn all three Trial mastery accolades",Points=10,EffectColor=(B=255,A=255))

    Achievements(47)=(Title="Recwhore",ID=recwhore_5,CatID="cat_records",Type=RecordsCount,Count=500,Description="Set 500 personal bests",Points=10,EffectColor=(R=255,B=255,A=255))

    Achievements(48)=(Title="Pulling a Dylan",ID=records_2,CatID="cat_records",Description="Claim a Solo record after 50 or more failed attempts to beat it. Giving up is overrated.",Points=1,EffectColor=(B=255,A=255))
    Achievements(49)=(Title="Becoming Dylan",ID=records_2_250,CatID="cat_records",Description="Claim a Solo record after 250 or more failed attempts to beat it. Sleep is optional.",Points=5,EffectColor=(G=255,R=255,A=255))
    Achievements(50)=(Title="Dylan the Second",ID=records_2_500,CatID="cat_records",Description="Claim a Solo record after 500 or more failed attempts to beat it. There is no escape.",Points=10,EffectColor=(G=255,R=255,A=255))

    Achievements(51)=(Title="Medal Collector",ID=medals_0,CatID="cat_medals_rankings",Type=MedalsEarned,Count=10,Description="Earn 10 record medals",Points=1,EffectColor=(R=116,G=133,B=154,A=255))
    Achievements(52)=(Title="Medal Hunter",ID=medals_1,CatID="cat_medals_rankings",Type=MedalsEarned,Count=50,Description="Earn 50 record medals",Points=2,EffectColor=(R=226,G=114,B=72,A=255))
    Achievements(53)=(Title="Medal Veteran",ID=medals_2,CatID="cat_medals_rankings",Type=MedalsEarned,Count=100,Description="Earn 100 record medals",Points=3,EffectColor=(R=191,G=128,B=65,A=255))
    Achievements(54)=(Title="Medal Champion",ID=medals_3,CatID="cat_medals_rankings",Type=MedalsEarned,Count=250,Description="Earn 250 record medals",Points=5,EffectColor=(R=192,G=216,B=236,A=255))
    Achievements(55)=(Title="Just One More",ID=medals_4,CatID="cat_medals_rankings",Type=MedalsEarned,Count=500,Description="Earn 500 record medals",Points=10,EffectColor=(R=242,G=185,B=55,A=255))

    Achievements(56)=(Title="A Cut Above the Noobs",ID=medal_sapphire,CatID="cat_medals_rankings",Description="Earn a Sapphire record medal",Points=1,EffectColor=(R=48,G=122,B=245,A=255))
    Achievements(57)=(Title="Iron Deficient",ID=medal_iron,CatID="cat_medals_rankings",Description="Earn an Iron record medal",Points=1,EffectColor=(R=116,G=133,B=154,A=255))
    Achievements(58)=(Title="Worth a Penny",ID=medal_copper,CatID="cat_medals_rankings",Description="Earn a Copper record medal",Points=1,EffectColor=(R=226,G=114,B=72,A=255))
    Achievements(59)=(Title="Good Enough",ID=medal_bronze,CatID="cat_medals_rankings",Description="Earn a Bronze record medal",Points=2,EffectColor=(R=191,G=128,B=65,A=255))
    Achievements(60)=(Title="Temporarily Second Best",ID=medal_silver,CatID="cat_medals_rankings",Description="Earn a Silver record medal",Points=2,EffectColor=(R=192,G=216,B=236,A=255))
    Achievements(61)=(Title="Gold Digger",ID=medal_gold,CatID="cat_medals_rankings",Description="Earn a Gold record medal",Points=3,EffectColor=(R=242,G=185,B=55,A=255))
    Achievements(62)=(Title="Architect's Rival",ID=medal_architect,CatID="cat_medals_rankings",Description="Earn an Architect record medal",Points=5,EffectColor=(R=220,G=78,B=238,A=255))
    Achievements(63)=(Title="Fastest on the Grid",ID=medal_star,CatID="cat_medals_rankings",Description="Set or tie the fastest time on a ranked map",Points=5,EffectColor=(R=255,G=209,B=104,A=255),EffectType=TET_Shine)

    Achievements(64)=(Title="I Can Stop Anytime",ID=medals_5,CatID="cat_medals_rankings",Type=MedalsEarned,Count=1000,Description="Earn 1,000 record medals",Points=20,EffectColor=(R=255,G=221,B=69,A=255),EffectType=TET_Pulse)
    Achievements(65)=(Title="Rising Competitor",ID=rank_top_100,CatID="cat_medals_rankings",Description="Reach the top 100 of the all-time player rankings",Points=3,EffectColor=(R=48,G=122,B=245,A=255))
    Achievements(66)=(Title="Elite Runner",ID=rank_top_50,CatID="cat_medals_rankings",Description="Reach the top 50 of the all-time player rankings",Points=5,EffectColor=(R=226,G=114,B=72,A=255))
    Achievements(67)=(Title="Trial Ace",ID=rank_top_25,CatID="cat_medals_rankings",Description="Reach the top 25 of the all-time player rankings",Points=8,EffectColor=(R=191,G=128,B=65,A=255))
    Achievements(68)=(Title="Elite Competitor",ID=rank_top_10,CatID="cat_medals_rankings",Description="Reach the top 10 of the all-time player rankings",Points=10,EffectColor=(R=192,G=216,B=236,A=255))
    Achievements(69)=(Title="Podium Finisher",ID=rank_top_3,CatID="cat_medals_rankings",Description="Reach the top 3 of the all-time player rankings",Points=15,EffectColor=(R=242,G=185,B=55,A=255))
    Achievements(70)=(Title="The Problem",ID=rank_champion,CatID="cat_medals_rankings",Description="Reach #1 in the all-time player rankings",Points=25,EffectColor=(R=255,G=209,B=104,A=255),EffectType=TET_Pulse)
    Achievements(71)=(Title="High Scorer",ID=player_rating_1800,CatID="cat_medals_rankings",Description="Reach an all-time player rating of 1,800.00",Points=10,EffectColor=(R=48,G=122,B=245,A=255))
    Achievements(72)=(Title="Grandmaster",ID=player_rating_1900,CatID="cat_medals_rankings",Description="Reach an all-time player rating of 1,900.00",Points=15,EffectColor=(R=242,G=185,B=55,A=255))
    Achievements(73)=(Title="Legend",ID=player_rating_2000,CatID="cat_medals_rankings",Description="Reach an all-time player rating of 2,000.00",Points=20,EffectColor=(R=255,G=209,B=104,A=255),EffectType=TET_Shine)

    Achievements(74)=(Title="Downers Refugee",ID=map_tier_0_3,CatID="cat_map_difficulty",Type=FinishTier0To3,Count=1000,Description="Complete Tier 0-3 maps 1000 times",Points=5,EffectColor=(R=255,G=165,A=255))
    Achievements(75)=(Title="2008 Called",ID=map_tier_4_6,CatID="cat_map_difficulty",Type=FinishTier4To6,Count=500,Description="Complete Tier 4-6 maps 500 times",Points=5,EffectColor=(R=255,G=165,A=255))
    Achievements(76)=(Title="Yesterday's Elite",ID=map_tier_7_8,CatID="cat_map_difficulty",Type=FinishTier7To8,Count=250,Description="Complete Tier 7-8 maps 250 times",Points=8,EffectColor=(R=255,G=165,A=255))
    Achievements(77)=(Title="Below Average",ID=map_tier_9,CatID="cat_map_difficulty",Type=FinishTier9,Count=100,Description="Complete Tier 9 maps 100 times",Points=10,EffectColor=(R=255,G=165,A=255))
    Achievements(78)=(Title="Pathfinder",ID=map_tier_10_11,CatID="cat_map_difficulty",Type=FinishTier10To11,Count=50,Description="Complete Tier 10-11 maps 50 times",Points=10,EffectColor=(R=255,G=165,A=255))
    Achievements(79)=(Title="Apparently Impossible",ID=map_tier_12,CatID="cat_map_difficulty",Type=FinishTier12,Count=1,Description="Complete a Tier 12 map",Points=10,EffectColor=(R=255,G=165,A=255))
    Achievements(80)=(Title="Unrelenting",ID=map_tier_12_10,CatID="cat_map_difficulty",Type=FinishTier12,Count=10,Description="Complete Tier 12 maps 10 times",Points=20,EffectColor=(R=255,G=165,A=255))
    Achievements(81)=(Title="Peerless",ID=map_tier_12_25,CatID="cat_map_difficulty",Type=FinishTier12,Count=25,Description="Complete Tier 12 maps 25 times",Points=30,EffectColor=(R=242,G=185,B=55,A=255),EffectType=TET_Shine)

    Achievements(82)=(Title="Skill Issue",ID=shield_vial_dodger,CatID="cat_shieldgunbase",Description="Reach the far health pickup without collecting any other pickup first",Points=3)
    Achievements(83)=(Title="Nobody Cares",ID=shield_still_kicking,CatID="cat_shieldgunbase",Description="Reach the upper health pickup with more than 59 health",Points=3)
    Achievements(84)=(Title="Beneath Everyone",ID=shield_low_clearance,CatID="cat_shieldgunbase",Description="Reach the far health pickup by taking the low route beneath the beams",Points=3)
    Achievements(85)=(Title="Shield Runner",ID=shield_runner,CatID="cat_shieldgunbase",Description="Set a personal best of 1:15 or faster on ShieldGun Base Part1",Points=10)

    Achievements(86)=(Title="Been there. Done that",ID=records_6,CatID="cat_records",Count=300,Description="Set personal bests on 300 different maps",Points=15,EffectColor=(B=255,A=255))
    Achievements(87)=(Title="A ghost of the Past",ID=records_7,CatID="cat_records",Count=100,Description="Set personal bests on 100 different Regular maps",Points=10,EffectColor=(B=255,A=255))

    MapTriggers(0)=(MapTitle="Eliot's Trial",Time=240,Target=map_2)
    MapTriggers(1)=(MapTitle="Blood On The Floor",Time=-1,Target=map_3)
    MapTriggers(3)=(MapTitle="RoomTrials*",Time=240,Target=map_5)
    MapTriggers(4)=(MapTitle="STR-ShieldGunBase-Part1",Time=75.0,Target=shield_runner)
    // EgyptRuin achievements are handled in code.

    MapPickupAchievements(0)=(MapTitle="STR-ShieldGunBase-Part1",PickupActorName=MiniHealthPack3,AchievementId=shield_vial_dodger,MaxPriorPickups=0)
    MapPickupAchievements(1)=(MapTitle="STR-ShieldGunBase-Part1",PickupActorName=MiniHealthPack8,AchievementId=shield_still_kicking,MaxPriorPickups=-1,HealthMustExceed=59,bCheckBeforePickup=True)
    MapPickupAchievements(2)=(MapTitle="STR-ShieldGunBase-Part1",PickupActorName=MiniHealthPack37,AchievementId=shield_low_clearance,MaxPriorPickups=-1,bCheckMaxZSinceRunStart=True,MaxZSinceRunStart=3256.0)
}
