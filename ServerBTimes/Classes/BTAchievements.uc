//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTAchievements extends Object
    config(BTAchievements)
    perobjectconfig;

const CONFIG_NAME = "Custom";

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

    /** Reward to be given on completion of this achievement. Add multiple rewards by splitting with a semicolon. */
    var string ItemRewardId;
};

/** Collection of achievements that players are able to complete. */
var() array<sAchievement> Achievements;
var config array<sAchievement> CustomAchievements;

var private int LastAchievementsCount;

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

struct sMapAchievement
{
    var name ID;
    var BTClient_ClientReplication.sAchievementState State;
};
var private array<sMapAchievement> MapAchievements;
var private array<int> ActiveMapTriggers;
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
    return achievementsManager;
}

final function InitForMap(MutBestTimes BT, string mapTitle)
{
    local int i, j;
    local name eventId;

    for (i = 0; i < MapTriggers.Length; ++i) {
        if (!CmpWithAsterik(MapTriggers[i].MapTitle, mapTitle)) {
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
    local int i;

    for( i = 0; i < Achievements.Length; ++ i )
    {
        if( Achievements[i].ID == id )
        {
            return i;
        }
    }
    return -1;
}

// Note:Do not modify the struct because it is copied not passed!
final function sAchievement GetAchievementByID( name id )
{
    return Achievements[FindAchievementByID( id )];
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
    Categories(4)=(Name="Progression",ID="cat_server",Icon="ClientBTimes@CLIENT_PACKAGE_VERSION@.AchievementCategoryServer")

    // Record Count kinds
    Achievements(0)=(Title="Record Rookie",ID=recwhore_0,CatID="cat_records",Type=RecordsCount,Count=1,Description="Set your first personal best",Points=1,EffectColor=(B=255,A=255))
    Achievements(1)=(Title="Record Seeker",ID=recwhore_1,CatID="cat_records",Type=RecordsCount,Count=5,Description="Set 5 personal bests",Points=2,EffectColor=(B=255,A=255))
    Achievements(2)=(Title="Record Hunter",ID=recwhore_2,CatID="cat_records",Type=RecordsCount,Count=20,Description="Set 20 personal bests",Points=2,EffectColor=(B=255,A=255))
    Achievements(3)=(Title="Record Addict",ID=recwhore_3,CatID="cat_records",Type=RecordsCount,Count=50,Description="Set 50 personal bests",Points=5,EffectColor=(B=255,A=255))
    Achievements(4)=(Title="Record Machine",ID=recwhore_4,CatID="cat_records",Type=RecordsCount,Count=100,Description="Set 200 personal bests",Points=10,EffectColor=(B=255,A=255))

    Achievements(5)=(Title="TechChallenge Whore",ID=map_1,Count=50,CatID="cat_map",Type=FinishTech,Description="Complete TechChallenge maps 50 times",Points=2,EffectColor=(R=255,G=165,A=255))
    Achievements(6)=(Title="Eliot's Disciple",ID=map_2,CatID="cat_map",Description="Set a personal best of 4 minutes or less on Eliot'sTrial",Points=10,EffectColor=(R=255,G=165,A=255))

    Achievements(7)=(Title="Checkpoint Tourist",ID=checkpoint_1,CatID="cat_trials",Type=CheckpointUses,Count=10,Description="Reach 10 Checkpoints",Points=1,EffectColor=(G=128,B=128,A=255))
    Achievements(8)=(Title="Epic Failer",ID=clientspawn_1,CatID="cat_trials",Description="Set a personal checkpoint using !cp in chat",Points=1,EffectColor=(G=128,B=128,A=255))
    Achievements(9)=(Title="Jani's Nemesis",ID=jani_1,CatID="cat_trials",Description="Insult one of Jani's maps while playing it",Points=1,EffectColor=(G=128,B=128,A=255))    // Done
    Achievements(10)=(Title="Team Player",ID=mode_1,CatID="cat_trials",Description="Complete a Group map",Points=5,EffectColor=(G=128,B=128,A=255))    // Done
    Achievements(11)=(Title="The Regular",ID=mode_2,CatID="cat_trials",Description="Complete a Regular map",Points=2,EffectColor=(G=128,B=128,A=255)) // Done
    Achievements(12)=(Title="Lone Wolf",ID=mode_3,CatID="cat_trials",Type=FinishSolo,Count=20,Description="Complete Solo maps 20 times",Points=5,EffectColor=(G=128,B=128,A=255)) // Done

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
    Achievements(23)=(Title="One Grand Run",ID=points_0,CatID="cat_records",Description="Set a personal best with a rating of 1000.00 or higher",Points=2,EffectColor=(B=255,A=255))
    Achievements(24)=(Title="Ahead of the Curve",ID=points_1,CatID="cat_records",Description="Set a personal best with a rating of 1100.00 or higher",Points=2,EffectColor=(B=255,A=255))
    Achievements(25)=(Title="Leaving the Pack Behind",ID=points_2,CatID="cat_records",Description="Set a personal best with a rating of 1200.00 or higher",Points=3,EffectColor=(B=255,A=255))
    Achievements(26)=(Title="The Benchmark",ID=points_3,CatID="cat_records",Description="Set a personal best with a rating of 1300.00 or higher",Points=5,EffectColor=(R=255,B=255,A=255))
    Achievements(27)=(Title="Holiday Loner",ID=holiday_0,CatID="cat_trials",Description="Spawn at a checkpoint during a BestTimes holiday",Points=1,EffectColor=(G=128,B=128,A=255))
    Achievements(28)=(Title="Robin Hood",ID=records_0,CatID="cat_records",Type=StealRecord,Count=50,Description="Take 50 first-place records from other players",Points=20,EffectColor=(B=255,A=255))
    Achievements(29)=(Title="Who's Bad?",ID=map_3,CatID="cat_map",Description="Set a personal best on Blood On The Floor",Points=10,EffectColor=(R=255,G=165,A=255))
    Achievements(30)=(Title="Old School",ID=map_5,CatID="cat_map",Description="Set a personal best of 4 minutes or less on any RoomTrials map",Points=5,EffectColor=(R=255,G=165,A=255))
    Achievements(31)=(Title="Touchy",ID=sirdicky,CatID="cat_trials",Description="Meet Dicky",Points=1,EffectColor=(G=128,B=128,A=255))
    Achievements(32)=(Title="Nightcrawler",ID=mode_3_night,CatID="cat_trials",Description="Complete a Solo map at night",Points=1,EffectColor=(G=128,B=128,A=255))
    Achievements(33)=(Title="Familiar Face",ID=playtime_0,CatID="cat_server",Description="Accumulate 10 hours of playtime on this server",Points=2,EffectColor=(R=255,B=255,A=255))
    Achievements(34)=(Title="Permanent Resident",ID=playtime_1,CatID="cat_server",Description="Accumulate 1,000 hours of playtime on this server",Points=10,EffectColor=(R=255,B=255,A=255))
    Achievements(35)=(Title="Connoisseur",ID=quality_0,CatID="cat_trials",Type=FinishQuality,Count=10,Description="Complete maps designed by Eliot or Haydon 10 times",Points=5,EffectColor=(G=128,B=128,A=255))
    Achievements(36)=(Title="Challenge Master",ID=challenge_0,CatID="cat_trophies",Type=FinishDailyChallenge,Count=25,Description="Earn 25 daily challenge trophies",Points=10)
    Achievements(37)=(Title="High Achiever",ID=ach_0,CatID="cat_server",Description="Earn 30 accolades",Points=5)
    Achievements(38)=(Title="Ragequitter",ID=records_1,CatID="cat_records",Description="Lose 5 records between server visits",Points=1,EffectColor=(B=255,A=255))
    Achievements(39)=(Title="Big Spender",ID=store_2,CatID="cat_server",Description="Purchase 10 items from the store",Points=2,EffectColor=(G=128,B=128,A=255))
    Achievements(40)=(Title="Tomb Raider",ID=map_6,CatID="cat_map",Type=FinishRuin,Count=15,Description="Complete EgyptRuin maps 15 times",Points=5,EffectColor=(R=255,G=165,A=255))
    Achievements(41)=(Title="Birthday Guest",ID=eliot_0,CatID="cat_server",Description="Wish Eliot a happy birthday on August 26th",Points=1,EffectColor=(G=128,B=128,A=255))
    Achievements(42)=(Title="Objective Camper",ID=obj_0,CatID="cat_trials",Description="Complete 10,000 objectives",Points=5)

    Achievements(43)=(Title="Solo Master",ID=records_3,CatID="cat_records",Description="Set personal bests on 50 different Solo maps",Points=5,EffectColor=(B=255,A=255))
    Achievements(44)=(Title="Regular Master",ID=records_4,CatID="cat_records",Description="Set personal bests on 10 different Regular maps",Points=5,EffectColor=(B=255,A=255))
    Achievements(45)=(Title="Group Master",ID=records_5,CatID="cat_records",Description="Set personal bests on 4 different Group maps",Points=5,EffectColor=(B=255,A=255))
    Achievements(46)=(Title="Trials Master",ID=ach_1,CatID="cat_records",Description="Earn all three Trial mastery accolades",Points=10,EffectColor=(B=255,A=255))

    Achievements(47)=(Title="Recwhore",ID=recwhore_5,CatID="cat_records",Type=RecordsCount,Count=500,Description="Set 500 personal bests",Points=10,EffectColor=(R=255,B=255,A=255))

    Achievements(48)=(Title="Pulling a Dylan",ID=records_2,CatID="cat_records",Description="Claim a Solo record after 50 or more failed attempts to beat it. Giving up is overrated.",Points=1,EffectColor=(B=255,A=255))
    Achievements(49)=(Title="Becoming Dylan",ID=records_2_250,CatID="cat_records",Description="Claim a Solo record after 250 or more failed attempts to beat it. Sleep is optional.",Points=5,EffectColor=(G=255,R=255,A=255))
    Achievements(50)=(Title="Dylan the Second",ID=records_2_500,CatID="cat_records",Description="Claim a Solo record after 500 or more failed attempts to beat it. There is no escape.",Points=10,EffectColor=(G=255,R=255,A=255))

    MapTriggers(0)=(MapTitle="Eliot's Trial",Time=240,Target=map_2)
    MapTriggers(1)=(MapTitle="Blood On The Floor",Time=-1,Target=map_3)
    MapTriggers(3)=(MapTitle="RoomTrials*",Time=240,Target=map_5)
    //MapTriggers(4)=(MapTitle="EgyptRuin-*",Time=-1,Target=map_6,bCount=true)     // Hardcoded
}
