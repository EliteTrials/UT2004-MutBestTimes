//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe and Marco Hulden. All Rights Reserved.
//=============================================================================
class MutBestTimes extends Mutator
    config(MutBestTimes)
    dependson(BTStructs)
    dependson(BTServer_PlayersData)
    dependson(BTServer_RecordsData)
    dependson(BTServer_RecentRecordsData)
    dependson(BTAchievements)
    dependson(BTServer_MaplistManager)
    dependson(BTChallenges)
    dependson(BTActivateKey)
    dependson(BTLevelCompletionEventInfo);

// We need this in order to retrieve the members of a group and their completed set of tasks.
#exec obj load file="TrialGroup.u"

//==============================================================================
// Macros
//  Major Version // Major modification
//  Minor Version  // minor new features
//  Revision // quick fix
const BTVersion                         = "5.1.0";
const BTServerBuildRevision             = 828;
const CREDITS                           = "Copyright 2005-2026 Eliot van Uytfanghe and .:..:";
const MaxRecentRecords                  = 15;
const MaxHistoryLength                  = 25;
const MaxRecentMaps                     = 20;

const ACHIEVEMENT_MIGRATION_BATCH_PLAYERS = 64;
const ACHIEVEMENT_MIGRATION_BATCH_MAPS = 16;

const EXP_ImprovedRecord                = 25;
const EXP_FirstRecord                   = 40;
const EXP_TiedRecord                    = 30;
const EXP_Objective                     = 4;

const groupNum = 2;
const soloNum = 1;
const regularNum = 0;

struct sCmdInfo
{
    var string Cmd;
    var array<string> Params;
    var string Help;
};

struct sRacer
{
    var Controller Leader;
    var Controller Stalker;
};

var const class<BTClient_TrailerInfo>               TrailerInfoClass;
var const class<BTClient_RankTrailer>               RankTrailerClass;
var const class<BTHttpNotificationClient>           NotifyClass;

var array<GameObjective>                            Objectives;                 // An array containig all objectives for ClientSpawn performance
var array<Triggers>                                 Triggers;                   // An array containig all triggers for ClientSpawn performance

var BTRanks                                         Ranks;
var BTMedals Medals;
var BTMedalTarget MedalTarget;

var private const array<sCmdInfo>                   Commands;
var const array<int>                                ObjectiveLevels;
var const array<class<BTServer_Mode> >              TrialModes;
var array<sRacer>                                   Racers;

// Checkpoints or ClientSpawns are considered disabled if this is set to none.
var BTCheckpointHandler                             CheckPointHandler;
var BTRoundSession                                  RoundSession;
var private BTRoundStartListener                    RoundStartListener;
var private bool                                    bRoundSessionPrepared;
var private bool                                    bReportedInvalidWorkClock;

struct sTrailerInfo
{
    var BTClient_TrailerInfo Info;
    var int PlayerIndex;
};

var private array<sTrailerInfo>                     Trailers;

//var private editconst BTServer_SecondsTest            TimerTest;              // For Testing time sync purpose between second and milliseconds.
var BTClient_MutatorReplicationInfo                 MRI;                        // Contains all the data clients might want to use.
var ASGameInfo                                      AssaultGame;                // reference to ASGameInfo
var private UTServerAdminSpectator                  WebAdminActor;              // For Logging, messaging

var BTGhostManager                                  GhostManager;               // Currently used ghost data loader.
var() globalconfig bool                             bSpawnGhost;
var() globalconfig bool                             bUseCompactGhostFormat;
var() globalconfig int                              GhostPlaybackFPS;

var BTRecordSync RecordSync;
var BTPlaytimeTracker ParticipationTracker;
var BTGhostSync GhostSync;
var BTRecordOutbox RecordOutbox;
var BTServer_RecordsData                            RDat;
var BTRecordsDataManager                            RDatManager;
var private BTRecentRecordsDataManager              RecentRecordsManager;
var private BTServer_MapAchievementTracker          MapAchievementTracker;
var string DatabaseSuffix;
var private bool bSkipRankingsCacheSave;
var private BTServer_RankingsDataCache              RankingsDataCache;

var BTServer_PlayersData                            PDat;
var BTPlayersDataManager                            PDatManager;

// External
var GroupManager                                    GroupManager;

var BTServer_Mode                                   CurMode;
var BTGameRules                                     ModeRules;
var BTHttpNotificationClient                        Notify;
var BTAchievements                                  AchievementsManager;
var BTChallenges                                    ChallengesManager;
var BTStore                                         Store;

var bool
    bPracticeRound,                                                             // Asssault is in Practice Round                                                                // Obsolete?
    bMaxRoundSet,                                                               // Fixed rounds (default 2 rounds) to 1
    bQuickStart,                                                                // QuickStart is in progress right now
    bLCAMap,                                                                    // Current Map is using LevelConfigActor
    bKeyMap,
    bSoloMap,                                                                   // Map is solo i.e One objective only
    bGroupMap,                                                                  // Map supports group aka team working.
    bRegularMap,
    bAlwaysKillClientSpawnPlayersNearTriggers,
    bDebugIpToCountry;

var enum ERecordTeam
{
    RT_None,
    RT_Red,
    RT_Blue
} RecordByTeam;

var string CurrentMapName, CurrentMapMD5, PhysicalMapName;

// TODO: Remove and replace with MRI.MapLevel.MapIndex or MRI.MapIndex
var int UsedSlot; // Current active map index into RDat.Rec[]

var private float LastTimeSecondsProcessedTime;

var private BTServer_MapInventory MapInventory;
var private BTLevelActivityTracker LevelActivityTracker;

var const noexport string RecordsDataFileName;

// QuickStart variable holding the current count down.
var private int CurCountdown;
var private transient bool bAchievementMigrationInProgress, bHasRecordCountMilestone;
var private transient int AchievementMigrationVersion, AchievementMigrationPhase;
var private transient int AchievementMigrationPlayerIndex, AchievementMigrationMapIndex;

var private config bool bUpdateWebOnNextMap;

// Legacy config input for the one-time Recent Records import.
var private deprecated globalconfig string LastRecords[MaxRecentRecords];
var globalconfig string EventDescription;
// Minutes east of UTC in the server's system clock. Leave zero for a UTC clock.
var globalconfig int TimestampUTCOffsetMinutes;

var private array<string> EventMessages;

var globalconfig
    array<string>
    History;

var globalconfig int MaxItemsToReplicatePerTick;

// Options
var() globalconfig
    bool
    bGenerateBTWebsite,
    bEnhancedTime,
    bShowRankings,
    bNoRandomSpawnLocation,
    bDisableForceRespawn,
    bDebugMode,
    bShowDebugLogToWebAdmin,
    bTriggersKillClientSpawnPlayers,
    bClientSpawnPlayersCanCompleteMap,
    bAddGhostTimerPaths,
    bAllowCompetitiveMode,
    bDontEndGameOnRecord,
    bEnableInstigatorEmpathy,
    bCountSpectatorsAsPlayers;

var() globalconfig
    int
    MaxRankedPlayers;

var() globalconfig
    int
    PointsPerLevel,
    MaxLevel,
    ObjectivesEXPDelay,
    DropChanceCooldown,
    MinExchangeableTrophies,
    MaxExchangeableTrophies,
    DaysCountToConsiderPlayerInactive;

var() globalconfig
    float
    PointsPerObjective;

var() globalconfig
    name
    // AnnouncerFemale2K4.Generic.HolyShit_F
    AnnouncementRecordImprovedVeryClose,
    // AnnouncerFemale2K4.Generic.Unstoppable
    AnnouncementRecordImprovedClose,
    // AnnouncerFemale2K4.Generic.Hijacked
    AnnouncementRecordHijacked,
    // AnnouncerFemale2K4.Generic.WhickedSick
    AnnouncementRecordSet,
    // AnnouncerFemale2K4.Generic.Invulnerable
    AnnouncementRecordTied,
    // AnnouncerFemale2K4.Generic.Denied
    AnnouncementRecordFailed,
    // AnnouncerFemale2K4.Generic.Totalled
    AnnouncementRecordAlmost;

var() globalconfig
    float
    CompetitiveTimeLimit,
    TimeScaling;

var() localized editconst const
    string
    lzMapName,                  lzPlayerName,
    lzRecordTime,               lzRecordAuthor,     lzRecordPoints,
    lzFinished,                 lzHijacks,          lzFailures,           lzRecords,
    lzCS_Set,                   lzCS_Deleted,       lzCS_NotAllowed,            lzCS_Failed,
    lzCS_ObjAndTrigger,         lzCS_Obj,           lzCS_AllowComplete,
    lzCS_NoPawn,                lzCS_NotEnabled,    lzCS_NoQuickStartDelete,
    lzRandomPick, lzClientSpawn;

//AddSetting(string Group, string PropertyName, string Description, byte SecLevel,
//byte Weight, string RenderType, optional string Extras, optional string ExtraPrivs,
//optional bool bMultiPlayerOnly, optional bool bAdvanced);

var array<BTStructs.sConfigProperty> ConfigurableProperties;
var private editconst const color cDarkGray, cGold, cWhite, cRed;

final static preoperator Color #( int rgbInt )
{
    local Color c;

    c.R = rgbInt >> 24;
    c.G = rgbInt >> 16;
    c.B = rgbInt >> 8;
    c.A = (rgbInt & 255);
    return c;
}

/** Returns int A as a color tag. */
static final preoperator string $( int A )
{
    return Chr( 0x1B ) $ (Chr( Max(byte(A >> 16), 1)  ) $ Chr( Max(byte(A >> 8), 1) ) $ Chr( Max(byte(A & 0xFF), 1) ));
}

/** Returns color A as a color tag. */
static final preoperator string $( Color A )
{
    return (Chr( 0x1B ) $ (Chr( Max( A.R, 1 )  ) $ Chr( Max( A.G, 1 ) ) $ Chr( Max( A.B, 1 ) )));
}

/** Adds B as a color tag to the end of A. */
static final operator(40) string $( coerce string A, Color B )
{
    return A $ $B;
}

/** Adds A as a color tag to the begin of B. */
static final operator(40) string $( Color A, coerce string B )
{
    return $A $ B;
}

/** Adds B as a color tag to the end of A with a space inbetween. */
static final operator(40) string @( coerce string A, Color B )
{
    return A @ $B;
}

/** Adds A as a color tag to the begin of B with a space inbetween. */
static final operator(40) string @( Color A, coerce string B )
{
    return $A @ B;
}

/**
 * Tests if A contains color tag B.
 *
 * @return      TRUE if A contains color tag B, FALSE if A does not contain color tag B.
 */
static final operator(24) bool ~=( coerce string A, Color B )
{
    return InStr( A, $B ) != -1;
}

/** Adds B as a color tag to the end of A. */
static final operator(44) string $=( out string A, color B )
{
    return A $ $B;
}

/** Adds B as a color tag to the end of A with a space inbetween. */
static final operator(44) string @=( out string A, Color B )
{
    return A @ $B;
}

/** Strips all color B tags from A. */
static final operator(45) string -=( out string A, Color B )
{
    return A -= $B;
}

/** Strips all color tags from A. */
static final preoperator string %( string A )
{
    local int i;

    while( true )
    {
        i = InStr( A, Chr( 0x1B ) );
        if( i != -1 )
        {
            A = Left( A, i ) $ Mid( A, i + 4 );
            continue;
        }
        break;
    }
    return A;
}

/** Replaces all color B tags in A with color C tags. */
static final function string ReplaceColorTag( string A, Color B, Color C )
{
    return Repl( A, $B, $C );
}

/** Converts a color tag from A to a color struct into B. */
static final function ColorTagToColor( string A, out Color B )
{
    A = Mid( A, 1 );
    B.R = byte(Asc( Left( A, 1 ) ));
    A = Mid( A, 1 );
    B.G = byte(Asc( Left( A, 1 ) ));
    A = Mid( A, 1 );
    B.B = byte(Asc( Left( A, 1 ) ));
    B.A = 0xFF;
}

// Find out if I am in ServerPackages, if so, remove myself.
private final static function bool IsInServerPackages()
{
    local int i;

    if( class'BTUtils'.static.IsInServerPackages( "ServerBTimes", i ) )
    {
        class'GameEngine'.default.ServerPackages.Remove( i, 1 );
        class'GameEngine'.static.StaticSaveConfig();
        return true;
    }
    return false;
}

final function NotifyObjectiveAccomplished( PlayerController PC, float score )
{
    local int playerIndex;
    local BTClient_ClientReplication CRI;

    CRI = GetRep( PC );
    if (CRI == none || (CheckPointHandler != none && CheckPointHandler.IsCheckpointPractice(PC)))
        return;

    playerIndex = CRI.PlayerIndex;
    if (playerIndex != -1 && PC.Pawn != none
        && (CheckPointHandler == none || CheckPointHandler.UsesCheckpointLives()
            || !CheckPointHandler.IsClientSpawnPlayer(PC.Pawn)))
    {
        RoundSession.RecordObjective(PC);
        ++ PDat.Player[playerIndex].PLObjectives;
        if( PDat.Player[playerIndex].PLObjectives >= 10000 )
        {
            // Objectives farmer
            PDatManager.ProgressAchievementByID( playerIndex, 'obj_0' );
        }

        if( (Level.TimeSeconds - CRI.LastObjectiveCompletedTime) >= ObjectivesEXPDelay )
        {
            if( bSoloMap )
            {
                if( bKeyMap || bGroupMap )
                {
                    // Accelerate xp
                    PDat.AddExperience( self, playerIndex, EXP_Objective + GetPlayerObjectives( PC ) );
                }
                else
                {
                    PDat.AddExperience( self, playerIndex, EXP_Objective );
                }
            }
            else
            {
                PDat.AddExperience( self, playerIndex, EXP_Objective + 5 + GetPlayerObjectives( PC ) );
            }

            CRI.LastObjectiveCompletedTime = Level.TimeSeconds;
        }

        CurMode.PlayerCompletedObjective( PC, CRI, score );
    }

    if (CheckPointHandler != none && CheckPointHandler.UsesCheckpointLives()) {
        CheckPointHandler.ClearPlayerSetCheckpointOnObjective(PC);
    }
}

final function PlayerController FindControllerByPlayerIndex( int playerIndex, optional out BTClient_ClientReplication rep )
{
    local Controller C;

    for( C = Level.ControllerList; C != none; C = C.NextController )
    {
        if( PlayerController(C) == none )
        {
            continue;
        }

        rep = GetRep( C );
        if( rep == none )
            continue;

        if( rep.PlayerIndex == playerIndex )
            return PlayerController(C);
    }
    rep = none;
    return none;
}

final function NotifyPlayers( PlayerController instigator, coerce string broadcastMessage, coerce string priveMessage )
{
    local Controller C;

    for( C = Level.ControllerList; C != none; C = C.NextController )
    {
        if( PlayerController(C) == none || C == instigator )
            continue;

        PlayerController(C).ClientMessage( broadcastMessage );
    }

    instigator.ClientMessage( priveMessage );
}

final function NotifySpentCurrency( int playerIndex, int currencySpent )
{
    local PlayerController PC;
    local BTClient_ClientReplication CRI;

    PC = FindControllerByPlayerIndex( playerIndex, CRI );
    if( PC == none )
    {
        return;
    }

    CRI.BTPoints = PDat.Player[playerIndex].LevelData.BTPoints;
}

final function NotifyGiveCurrency( int playerIndex, int currencyReceived )
{
    local PlayerController PC;
    local BTClient_ClientReplication CRI;

    PC = FindControllerByPlayerIndex( playerIndex, CRI );
    if( PC == none )
    {
        return;
    }

    CRI.BTPoints = PDat.Player[playerIndex].LevelData.BTPoints;
    if( currencyReceived < 0 )
    {
        PC.ClientMessage( "You have lost" @ class'HUD'.default.RedColor $ string(-currencyReceived) $ class'HUD'.default.WhiteColor $ " Liandri Credits!" );
    }
    else
    {
        PC.ClientMessage( "You have received" @ class'HUD'.default.GreenColor $ currencyReceived $ class'HUD'.default.WhiteColor $ " Liandri Credits!" );
    }
}

final function NotifyItemBought( int playerIndex )
{
    // Buy your first item
    PDatManager.ProgressAchievementByID( playerIndex, 'store_0' );

    if( PDat.Player[playerIndex].Inventory.BoughtItems.Length >= 10 )
    {
        // Shopping like a girl
        PDatManager.ProgressAchievementByID( playerIndex, 'store_2' );
    }
}

final function NotifyExperienceAdded( int playerIndex, int experienceAdded )
{
    local PlayerController PC;
    local BTClient_ClientReplication CRI;

    PC = FindControllerByPlayerIndex( playerIndex, CRI );
    if( PC == none )
    {
        return;
    }

    if( experienceAdded >= 64 )
    {
        PDatManager.ProgressAchievementByID( CRI.PlayerIndex, 'experience_0' );
    }

    CRI.BTLevel = PDat.GetLevel( playerIndex, CRI.BTExperience );

    PC.ClientMessage( "You have earned" @ class'HUD'.default.GreenColor $ experienceAdded $ class'HUD'.default.WhiteColor @ "experience!" );
}

final function NotifyExperienceRemoved( int playerIndex, int experienceRemoved )
{
    local PlayerController PC;
    local BTClient_ClientReplication CRI;

    PC = FindControllerByPlayerIndex( playerIndex, CRI );
    if( PC == none )
    {
        return;
    }

    CRI.BTLevel = PDat.GetLevel( playerIndex, CRI.BTExperience );

    PC.ClientMessage( "You have lost" @ class'HUD'.default.RedColor $ experienceRemoved $ class'HUD'.default.WhiteColor @ "experience!" );
}

final function NotifyLevelUp( int playerIndex, int BTLevel )
{
    local PlayerController PC;
    local BTClient_ClientReplication CRI;

    PC = FindControllerByPlayerIndex( playerIndex, CRI );
    if( PC == none )
    {
        return;
    }

    PDatManager.ProgressAchievementByType( playerIndex, 'LevelUp', 1 );

    if( BTLevel >= 50 )
    {
        // Dedicated noob
        PDatManager.ProgressAchievementByID( playerIndex, 'level_4' );
        if( BTLevel >= 100 )
        {
            // Dedicated gamer
            PDatManager.ProgressAchievementByID( playerIndex, 'level_5' );
        }
    }

    if( xPawn(PC.Pawn) != none )
    {
        xPawn(PC.Pawn).PlayTeleportEffect( false, true );
    }

    CRI.BTPoints = PDat.Player[playerIndex].LevelData.BTPoints;

    NotifyPlayers( PC,
     PC.GetHumanReadableName() @ "is now level" @ class'HUD'.default.GreenColor $ BTLevel,
     "You are now level" @ class'HUD'.default.GreenColor $ BTLevel $ "." $ class'HUD'.default.WhiteColor
        @ "You also earned" @ class'HUD'.default.GreenColor $ PointsPerLevel * BTLevel @ class'HUD'.default.WhiteColor $ " Liandri Credits!" );
}

final function NotifyLevelDown( int playerIndex, int BTLevel )
{
    local PlayerController PC;
    local BTClient_ClientReplication CRI;

    PC = FindControllerByPlayerIndex( playerIndex, CRI );
    if( PC == none )
    {
        return;
    }

    CRI.BTPoints = PDat.Player[playerIndex].LevelData.BTPoints;

    NotifyPlayers( PC,
     PC.GetHumanReadableName() @ "became level" @ class'HUD'.default.RedColor $ BTLevel,
     "You became level" @ class'HUD'.default.RedColor $ BTLevel $ "." $ class'HUD'.default.WhiteColor
        @ "You also lost" @ class'HUD'.default.RedColor $ PointsPerLevel * BTLevel @ class'HUD'.default.WhiteColor $ " Liandri Credits!" );
}

final function NotifyAchievementPointsEarned( int playerIndex, int amount )
{

}

// Called when a player instigated an achievement event in a map.
final function OnMapAchievementTrigger( name eventId, Pawn instigator )
{
    local BTClient_ClientReplication CRI;
    local name outTargetAchievementId;
    local float playTime;

    if (instigator == none || instigator.Controller == none
        || (CheckPointHandler != none && CheckPointHandler.IsCheckpointPractice(instigator.Controller))) {
        return;
    }

    CRI = GetRep( instigator.Controller );
    if( CRI == none )
    {
        return;
    }

    playTime = Level.TimeSeconds - CRI.RunTimer.StartedAt;
    if( AchievementsManager.TestMapTrigger(outTargetAchievementId, playTime, eventId) )
    {
        AwardMapAchievement(instigator.Controller, outTargetAchievementId);
    }
}

final function AchievementEarned( int playerIndex, name id )
{
    local BTClient_ClientReplication rep;
    local PlayerController PC;
    local BTAchievements.sAchievement ach;
    local int i, achievementIndex;
    local array<string> rewards;

    achievementIndex = AchievementsManager.FindAchievementByID(id);
    if (achievementIndex < 0) {
        return;
    }

    // Above PC == none because currency should always be given even for offline players!.
    ach = AchievementsManager.Achievements[achievementIndex];
    PDat.GiveAchievementPoints( self, playerIndex, ach.Points );

    // "High Achiever"
    if (PDat.FindAchievementStatusByID(playerIndex, 'ach_0') == -1
        && PDat.CountCompletedAchievements(self, playerIndex) >= 30) {
        PDatManager.ProgressAchievementByID( playerIndex, 'ach_0' );
    }

    CheckTrialsMaster(playerIndex);

    PC = FindControllerByPlayerIndex( playerIndex, rep );
    if( PC == none || rep == none )
    {
        return;
    }

    if( ach.Icon == "" )
    {
        ach.Icon = AchievementsManager.GetCategoryIcon( ach.CatID );
    }

    rep.ClientInvalidateAchievementSummary();
    rep.ClientAchievementAccomplished( ach.Title, ach.Icon, ach.Points, ach.EffectColor );
    if (ach.Title != "") {
        rep.bHasPersonalTitles = true;
        rep.ClientInvalidatePersonalTitles();
    }
    if (AchievementsManager.HasMapAchievement(id)) {
        rep.InvalidateTrialBriefing();
    }
    rep.APoints = PDat.Player[playerIndex].PLAchiev;

    NotifyPlayers( PC,
     PC.GetHumanReadableName() @ "has earned" @ ach.Points @ "points for the accolade" @ $0x60CB45 $ ach.Title,
      "You earned" @ ach.points @ "points for the accolade" @ $0x60CB45 $ ach.Title );

    if( ach.ItemRewardId != "" )
    {
        Split( ach.ItemRewardId, ";", rewards );
        for( i = 0; i < rewards.Length; ++ i )
        {
            PDatManager.GiveItem( rep, rewards[i] );
        }
    }

    // Useful for achievements that have a collectable achievement.
    if( ach.CompletionType != '' )
    {
        PDatManager.ProgressAchievementByType( playerIndex, ach.CompletionType, 1 );
    }
}

private function CheckTrialsMaster(int playerIndex)
{
    if (PDat.FindAchievementStatusByID(playerIndex, 'ach_1') != -1) {
        return;
    }

    if (PDat.FindAchievementStatusByID(playerIndex, 'records_3') != -1
        && PDat.FindAchievementStatusByID(playerIndex, 'records_4') != -1
        && PDat.FindAchievementStatusByID(playerIndex, 'records_5') != -1) {
        PDatManager.ProgressAchievementByID(playerIndex, 'ach_1');
    }
}

private function BackfillRecordCountMilestones(int playerIndex)
{
    local int previousSlot, currentSlot, previousProgress, currentProgress;

    if (!bHasRecordCountMilestone) {
        return;
    }

    previousSlot = PDat.FindAchievementStatusByID(playerIndex, 'recwhore_4');
    if (previousSlot == -1) {
        return;
    }
    previousProgress = PDat.Player[playerIndex].Achievements[previousSlot].Progress;
    if (previousProgress <= 0) {
        return;
    }

    currentSlot = PDat.FindAchievementStatusByID(playerIndex, 'recwhore_5');
    if (currentSlot == -1) {
        currentProgress = 0;
    } else {
        currentProgress = PDat.Player[playerIndex].Achievements[currentSlot].Progress;
        if (currentProgress < 0) {
            return;
        }
    }

    if (previousProgress > currentProgress) {
        PDatManager.ProgressAchievementByID(playerIndex, 'recwhore_5', previousProgress - currentProgress);
    }
}

private function ConfigureMaplistManager()
{
    if (Level.Game.MaplistHandlerClass == class'Engine.MaplistManager'
        && (Level.Game.MaplistHandlerType == ""
            || Level.Game.MaplistHandlerType ~= "Engine.MaplistManager")) {
        Level.Game.MaplistHandlerClass = class'BTServer_MaplistManager';
        Level.Game.MaplistHandlerType = string(class'BTServer_MaplistManager');
    }
}

private function ReconcileAchievementProgress()
{
    if (!RDat.NeedsAchievementMigration()) {
        return;
    }

    AchievementMigrationVersion = RDat.GetSavedAchievementsVersion();
    if (AchievementMigrationVersion < 4) {
        AchievementsManager.PrepareAchievementProgressBackfill(self,
            AchievementMigrationVersion < 3, AchievementMigrationVersion < 4);
    }
    if (AchievementMigrationVersion < 1) {
        bHasRecordCountMilestone = AchievementsManager.FindAchievementByID('recwhore_5') >= 0;
        AchievementMigrationPhase = 1;
    } else if (AchievementMigrationVersion < 3) {
        AchievementMigrationPhase = 2;
    } else if (AchievementMigrationVersion < 4) {
        AchievementMigrationPhase = 4;
    } else {
        CompleteAchievementMigration();
        return;
    }

    bAchievementMigrationInProgress = true;
    SetTimer(0.05, false);
}

event Timer()
{
    local int i, endIndex;

    if (!bAchievementMigrationInProgress) {
        return;
    }

    switch (AchievementMigrationPhase) {
        case 1:
            endIndex = Min(AchievementMigrationPlayerIndex + ACHIEVEMENT_MIGRATION_BATCH_PLAYERS,
                PDat.Player.Length);
            for (i = AchievementMigrationPlayerIndex; i < endIndex; ++i) {
                BackfillRecordCountMilestones(i);
                CheckTrialsMaster(i);
            }
            AchievementMigrationPlayerIndex = endIndex;
            if (endIndex == PDat.Player.Length) {
                AchievementMigrationPlayerIndex = 0;
                if (AchievementMigrationVersion < 3) {
                    AchievementMigrationPhase = 2;
                } else if (AchievementMigrationVersion < 4) {
                    AchievementMigrationPhase = 4;
                } else {
                    CompleteAchievementMigration();
                    return;
                }
            }
            break;

        case 2:
            endIndex = Min(AchievementMigrationPlayerIndex + ACHIEVEMENT_MIGRATION_BATCH_PLAYERS,
                PDat.Player.Length);
            if (Medals != none) {
                Medals.BackfillAchievementProgress(AchievementMigrationPlayerIndex,
                    endIndex - AchievementMigrationPlayerIndex);
            }
            if (Ranks != none) {
                Ranks.BackfillAchievementProgress(AchievementMigrationPlayerIndex,
                    endIndex - AchievementMigrationPlayerIndex);
            }
            AchievementsManager.BackfillMapTierProgress(self, AchievementMigrationPlayerIndex,
                endIndex - AchievementMigrationPlayerIndex);
            AchievementMigrationPlayerIndex = endIndex;
            if (endIndex == PDat.Player.Length) {
                AchievementMigrationPlayerIndex = 0;
                if (Medals != none && RDat.Rec.Length > 0) {
                    AchievementMigrationPhase = 3;
                    AchievementMigrationMapIndex = 0;
                } else if (AchievementMigrationVersion < 4) {
                    AchievementMigrationPhase = 4;
                } else {
                    CompleteAchievementMigration();
                    return;
                }
            }
            break;

        case 3:
            endIndex = Min(AchievementMigrationMapIndex + ACHIEVEMENT_MIGRATION_BATCH_MAPS,
                RDat.Rec.Length);
            Medals.BackfillNumberOneStars(AchievementMigrationMapIndex,
                endIndex - AchievementMigrationMapIndex);
            AchievementMigrationMapIndex = endIndex;
            if (endIndex == RDat.Rec.Length) {
                AchievementMigrationPlayerIndex = 0;
                if (AchievementMigrationVersion < 4) {
                    AchievementMigrationPhase = 4;
                } else {
                    CompleteAchievementMigration();
                    return;
                }
            }
            break;

        case 4:
            endIndex = Min(AchievementMigrationPlayerIndex + ACHIEVEMENT_MIGRATION_BATCH_PLAYERS,
                PDat.Player.Length);
            AchievementsManager.BackfillDistinctMapRecordProgress(self,
                AchievementMigrationPlayerIndex, endIndex - AchievementMigrationPlayerIndex);
            AchievementMigrationPlayerIndex = endIndex;
            if (endIndex == PDat.Player.Length) {
                CompleteAchievementMigration();
                return;
            }
            break;
    }

    if (bAchievementMigrationInProgress) {
        SetTimer(0.05, false);
    }
}

private function CompleteAchievementMigration()
{
    bAchievementMigrationInProgress = false;
    AchievementMigrationPhase = 0;
    AchievementsManager.ClearAchievementProgressBackfill();
    RDat.CompleteAchievementMigration();
    RDatManager.MarkDirty();
}

final function PlayerEarnedTrophy( int playerIndex, BTChallenges.sChallenge challenge )
{
    local BTClient_ClientReplication rep;
    local PlayerController PC;

    PC = FindControllerByPlayerIndex( playerIndex, rep );
    if( PC == none || rep == none )
    {
        return;
    }

    if( PDat.HasTrophy( playerIndex, challenge.ID ) )
        return;

    PDat.AddTrophy( playerIndex, challenge.ID );

    rep.ClientInvalidateAchievementSummary();
    rep.ClientTrophyEarned( challenge.Title );
    NotifyPlayers( PC,
     PC.GetHumanReadableName() @ "has earned the trophy" @ $0x60CB45 $ challenge.Title,
      "You earned the trophy" @ $0x60CB45 $ challenge.Title );

    PDat.GiveCurrencyPoints( self, playerIndex, challenge.Points );

    if( Left( challenge.ID, 3 ) ~= "MAP" )
    {
        rep.InvalidateTrialBriefing();
        PDatManager.ProgressAchievementByType( playerIndex, 'FinishDailyChallenge', 1 );
    }
}

final function AchievementProgressed( int playerIndex, name id )
{
    local BTClient_ClientReplication rep;
    local PlayerController PC;
    local BTAchievements.sAchievement ach;
    local int achievementIndex, achievementSlot;

    achievementIndex = AchievementsManager.FindAchievementByID(id);
    if (achievementIndex < 0) {
        return;
    }
    PC = FindControllerByPlayerIndex( playerIndex, rep );
    if( PC == none || rep == none )
    {
        return;
    }

    achievementSlot = PDat.FindAchievementStatusByID(rep.PlayerIndex, id);
    if (achievementSlot < 0) {
        return;
    }
    ach = AchievementsManager.Achievements[achievementIndex];
    if( ach.Icon == "" )
    {
        ach.Icon = AchievementsManager.GetCategoryIcon( ach.CatID );
    }

    if (AchievementsManager.HasMapAchievement(id)) {
        rep.InvalidateTrialBriefing();
    }

    rep.ClientAchievementProgressed(
        ach.Title,
        ach.Icon,
        PDat.Player[rep.PlayerIndex].Achievements[achievementSlot].Progress,
        ach.Count,
        ach.Points,
        ach.EffectColor
    );
}

final function ProcessJaniAchievement( PlayerReplicationInfo PRI )
{
    PDatManager.ProgressAchievementByID( GetRep( Controller(PRI.Owner) ).PlayerIndex, 'jani_1' );
}

final function ProcessEliotAchievement( PlayerReplicationInfo PRI )
{
    PDatManager.ProgressAchievementByID( GetRep( Controller(PRI.Owner) ).PlayerIndex, 'eliot_0' );
}


final function ProcessMap2Achievement( int playerIndex )
{
    PDatManager.ProgressAchievementByID( playerIndex, 'map_2' );
}

function InternalOnRequestAchievementCategories( PlayerController requester, BTClient_ClientReplication CRI )
{
    local int i;
    local BTClient_ClientReplication.sAchievementCategory category;

    if( CRI.bReceivedAchievementCategories )
    {
        CRI.ClientAchievementCategoriesCompleted();
        return;
    }

    for( i = 0; i < AchievementsManager.Categories.Length; ++ i )
    {
        if( AchievementsManager.Categories[i].ID == "cat_trophies"
            && (ChallengesManager == none || ChallengesManager.TodayChallenges.Length == 0) )
        {
            continue;
        }
        category = AchievementsManager.Categories[i];
        if( category.Icon == "" )
        {
            category.Icon = AchievementsManager.GetCategoryIcon(category.Id);
        }
        CRI.ClientSendAchievementCategory(category);
    }
    CRI.bReceivedAchievementCategories = true;
    CRI.ClientAchievementCategoriesCompleted();
}

function InternalOnRequestAchievementsByCategory( PlayerController requester, BTClient_ClientReplication CRI, string catID )
{
    SendAchievementCategoryData(CRI, catID);
}

private function bool SendPersonalTitles(BTClient_ClientReplication client, optional bool bSendList)
{
    local int i, achievementIndex, playerIndex, progress;
    local bool bHasTitle;
    local BTClient_ClientReplication.sPersonalTitle option;

    playerIndex = client.PlayerIndex;
    if (AchievementsManager == none || playerIndex < 0 || playerIndex >= PDat.Player.Length) {
        return false;
    }
    if (bSendList) {
        client.ClientBeginPersonalTitles();
    }
    for (i = 0; i < PDat.Player[playerIndex].Achievements.Length; ++i) {
        achievementIndex = AchievementsManager.FindAchievementByID(PDat.Player[playerIndex].Achievements[i].Id);
        if (achievementIndex < 0 || AchievementsManager.Achievements[achievementIndex].Title == "") {
            continue;
        }
        progress = PDat.Player[playerIndex].Achievements[i].Progress;
        if (progress != -1 && progress < AchievementsManager.Achievements[achievementIndex].Count) {
            continue;
        }

        if (!bSendList) {
            return true;
        }
        bHasTitle = true;
        option.Title = AchievementsManager.Achievements[achievementIndex].Title;
        option.EffectColor = GetAchievementTitleEffectColor(achievementIndex);
        option.EffectType = GetAchievementTitleEffectType(achievementIndex);
        client.ClientAddPersonalTitle(option);
    }

    if (bSendList) {
        client.ClientFinishPersonalTitles();
    }
    return bHasTitle;
}

private function InternalOnRequestPersonalTitles(BTClient_ClientReplication client)
{
    client.bHasPersonalTitles = SendPersonalTitles(client, true);
}

private function InternalOnSetPersonalTitle(BTClient_ClientReplication CRI, string title)
{
    local PlayerController requester;
    local int playerIndex, achievementIndex;

    if (CRI == none || AchievementsManager == none) {
        return;
    }

    requester = PlayerController(CRI.Owner);
    playerIndex = CRI.PlayerIndex;
    if (requester == none || playerIndex < 0 || playerIndex >= PDat.Player.Length) {
        return;
    }

    if (title == "") {
        PDat.Player[playerIndex].Title = "";
        PDatManager.MarkDirty();

        RefreshPersonalTitle(CRI);
        SendSucceedMessage(requester, "Cleared your personal title.");
        return;
    }

    achievementIndex = AchievementsManager.FindAchievementByTitle(title);
    if (achievementIndex == -1 || !PDat.HasCompletedAchievement(self, playerIndex, achievementIndex)) {
        SendErrorMessage(requester, "You can only use titles from accolades you have earned.");
        return;
    }

    title = AchievementsManager.Achievements[achievementIndex].Title;
    PDat.Player[playerIndex].Title = title;
    PDatManager.MarkDirty();

    RefreshPersonalTitle(CRI);
    SendSucceedMessage(requester, "Your personal title is now" @ title);
}

final function ApplyPersonalTitle(BTClient_ClientReplication client, int playerIndex)
{
    local int achievementIndex;

    client.Title = PDat.Player[playerIndex].Title;
    client.PersonalTitleEffectColor = class'HUD'.default.WhiteColor;
    client.PersonalTitleEffectType = TET_None;
    if (AchievementsManager != none && client.Title != "") {
        achievementIndex = AchievementsManager.FindAchievementByTitle(client.Title);
        if (achievementIndex >= 0 && PDat.HasCompletedAchievement(self, playerIndex, achievementIndex)) {
            client.PersonalTitleEffectColor = GetAchievementTitleEffectColor(achievementIndex);
            client.PersonalTitleEffectType = GetAchievementTitleEffectType(achievementIndex);
        }
    }
}

private function RefreshPersonalTitle(BTClient_ClientReplication client)
{
    ApplyPersonalTitle(client, client.PlayerIndex);
    client.NetUpdateTime = Level.TimeSeconds - 1.0;
    if (GhostManager != none) {
        GhostManager.RefreshPlayerTitle(client);
    }
}

private function Color GetAchievementTitleEffectColor(int achievementIndex)
{
    local Color effectColor;

    if (AchievementsManager == none || achievementIndex < 0 || achievementIndex >= AchievementsManager.Achievements.Length) {
        return class'HUD'.default.WhiteColor;
    }

    effectColor = AchievementsManager.Achievements[achievementIndex].EffectColor;
    if (effectColor.A == 0) {
        effectColor = AchievementsManager.GetCategoryEffectColor(
            AchievementsManager.Achievements[achievementIndex].CatID
        );
        if (effectColor.A == 0) {
            effectColor = class'HUD'.default.WhiteColor;
        }
    }

    return effectColor;
}

private function BTClient_ClientReplication.ETitleEffectType GetAchievementTitleEffectType(int achievementIndex)
{
    if (AchievementsManager == none || achievementIndex < 0 || achievementIndex >= AchievementsManager.Achievements.Length) {
        return TET_None;
    }

    return AchievementsManager.Achievements[achievementIndex].EffectType;
}

private function InternalOnRequestAchievementSummary(BTClient_ClientReplication client)
{
    local int i;

    for (i = 0; i < AchievementsManager.Categories.Length; ++i) {
        SendAchievementCategoryData(client, AchievementsManager.Categories[i].ID, true);
    }
    client.ClientAchievementSummaryCompleted();
}

private function SendAchievementCategoryData(BTClient_ClientReplication CRI, string catID, optional bool bSummary)
{
    local int i, j, achSlot;
    local BTAchievements.sAchievement ach;
    local BTClient_ClientReplication.sAchievementCategoryProgress summary;
    local string trophyID;
    local string categoryIcon;
    local int progress;

    if (!bSummary) {
        categoryIcon = AchievementsManager.GetCategoryIcon(catID);
    }

    // Hardcoded support for legacy daily challenges.
    if( catID == "cat_trophies" && ChallengesManager != none )
    {
        for( i = 0; i < ChallengesManager.TodayChallenges.Length; ++ i )
        {
            progress = 0;
            for( j = 0; j < PDat.Player[CRI.PlayerIndex].Trophies.Length; ++ j )
            {
                trophyID = PDat.Player[CRI.PlayerIndex].Trophies[j].ID;
                if( Left( trophyID, 3 ) == "MAP" && Mid( trophyID, 4 ) == ChallengesManager.TodayChallenges[i] )
                {
                    progress = -1;
                }
            }

            ach.Points = ChallengesManager.DailyChallenge.Points;
            if (bSummary) {
                AddAchievementToSummary(summary, progress, 0, ach.Points);
            } else {
                ach.Title = Repl(ChallengesManager.DailyChallenge.Title, "%MAPNAME%", ChallengesManager.TodayChallenges[i]);
                ach.Description = Repl(ChallengesManager.DailyChallenge.Description, "%MAPNAME%", ChallengesManager.TodayChallenges[i]);
                CRI.ClientSendAchievementState(ach.Title, ach.Description, categoryIcon, progress, 0, ach.Points, #0xFFFF00FF);
            }
        }
    }
    else if( catID == "cat_map" && ChallengesManager != none )
    {
        for( i = 0; i < ChallengesManager.Challenges.Length; ++ i )
        {
            ach.Points = ChallengesManager.Challenges[i].Points;
            if (bSummary) {
                AddAchievementToSummary(summary, 0, 0, ach.Points);
            } else {
                CRI.ClientSendAchievementState(ChallengesManager.Challenges[i].Title, ChallengesManager.Challenges[i].Description,
                    categoryIcon, 0, 0, ach.Points, #0xFF0000FF);
            }
        }
    }

    for( i = 0; i < AchievementsManager.Achievements.Length; ++ i )
    {
        if( AchievementsManager.Achievements[i].CatID != catID )
            continue;

        ach = AchievementsManager.Achievements[i];

        // Log("Sending ach" @ catId @ AchievementsManager.Achievements[i].Title);
        achSlot = PDat.FindAchievementStatusByID( CRI.PlayerIndex, AchievementsManager.Achievements[i].ID );
        if( achSlot != -1 )
        {
            achSlot = PDat.Player[CRI.PlayerIndex].Achievements[achSlot].Progress;
        }
        else achSlot = 0;

        if (bSummary) {
            AddAchievementToSummary(summary, Min(achSlot, ach.Count), ach.Count, ach.Points);
            continue;
        }

        if( ach.Icon == "" )
        {
            ach.Icon = categoryIcon;
        }

        CRI.ClientSendAchievementState(
            AchievementsManager.Achievements[i].Title,
            AchievementsManager.Achievements[i].Description,
            ach.Icon,
            Min( achSlot, AchievementsManager.Achievements[i].Count ),
            AchievementsManager.Achievements[i].Count,
            AchievementsManager.Achievements[i].Points,
            AchievementsManager.Achievements[i].EffectColor,
            true
        );
    }

    if (bSummary) {
        if (summary.Total > 0) {
            summary.CategoryId = catID;
            CRI.ClientReceiveAchievementSummary(summary);
        }
    } else {
        CRI.ClientAchievementStatesCompleted(catID);
    }
}

private function AddAchievementToSummary(out BTClient_ClientReplication.sAchievementCategoryProgress summary,
    int progress, int count, int points)
{
    ++summary.Total;
    summary.TotalPoints += Max(points, 0);
    if (progress == -1 || (count > 0 && progress >= count)) {
        ++summary.Completed;
        summary.EarnedPoints += Max(points, 0);
    }
}

final function SendTrophies( PlayerController requester )
{
    local int i;
    local BTClient_ClientReplication Rep;
    local string trophyID;
    local BTChallenges.sChallenge chall;

    //FullLog( "Sending trophies to:" @ requester.GetHumanReadableName() );
    Rep = GetRep( requester );
    if( Rep == none )
        return;

    Rep.ClientCleanTrophies();
    for( i = 0; i < PDat.Player[Rep.PlayerIndex].Trophies.Length; ++ i )
    {
        trophyID = PDat.Player[Rep.PlayerIndex].Trophies[i].ID;
        if( Left( trophyID, 3 ) == "MAP" )
        {
            Rep.ClientSendTrophy( Repl( ChallengesManager.DailyChallenge.Title, "%MAPNAME%", Mid( trophyID, 4 ) ) );
        }
        else
        {
            chall = ChallengesManager.GetChallenge( trophyID );
            Rep.ClientSendTrophy( chall.Title );
        }
    }
}

final function SendItemMeta( PlayerController requester, string id )
{
    local int i;
    local BTClient_ClientReplication Rep;
    local BTClient_ClientReplication.sPlayerItemClient item;

    Rep = GetRep( requester );
    if( Rep == none )
        return;

    i = Store.FindItemByID( id );
    if( i == -1 )
    {
        FullLog( "SendItemMeta:Couldn't find item with the id of" @ id );
        return;
    }

    if (Store.Items[i].Access == Vaulted) {
        return;
    }

    Store.GetPlayerItemMetadata(i, item);
    Rep.ClientSendItemMeta(Store.Items[i].Id, item.Desc, item.ItemClass, item.ItemType, item.PreviewOverlay);
}

final function SendStoreItems( PlayerController requester, string filter )
{
    local int i;
    local BTClient_ClientReplication Rep;
    local bool showAdminItems;

    Rep = GetRep( requester );
    if( Rep == none )
        return;

    showAdminItems = IsAdmin( requester.PlayerReplicationInfo );
    if( !Rep.bReceivedCategories )
    {
        for( i = 0; i < Store.Categories.Length; ++ i )
        {
            if( Store.Categories[i].Name ~= "Admin" && !showAdminItems )
            {
                continue;
            }
            Rep.ClientSendStoreCategory(
                Store.Categories[i].Name,
                Store.GetCategoryIcon(Store.Categories[i].Name)
            );
        }

        Rep.bReceivedCategories = true;
        Rep.ClientStoreCategoriesCompleted();
    }

    Spawn( class'BTItemsReplicator', self ).Initialize(
        rep,
        filter,
        showAdminItems
    );
}

final function InternalOnRequestPlayerItems( PlayerController requester, BTClient_ClientReplication CRI, string filter )
{
    if (CRI == none)
    {
        Warn("Invalid CRI; Query denied.");
        return;
    }

    Spawn( class'BTPlayerItemsReplicator', self ).Initialize( CRI, filter );
}

final function InternalOnRequestPlayerCurrency( PlayerController requester, BTClient_ClientReplication CRI )
{
    if(requester == none || CRI == none || requester != PlayerController(CRI.Owner))
        return;

    CRI.BTPoints = PDat.Player[CRI.PlayerIndex].LevelData.BTPoints;
}

final function InternalOnRequestCompetitorStats(BTClient_ClientReplication CRI)
{
    local BTClient_ClientReplication.sCompetitorStats stats;
    local int playerIndex;

    if (CRI == none || PlayerController(CRI.Owner) == none) {
        return;
    }

    playerIndex = CRI.PlayerIndex;
    if (playerIndex < 0 || playerIndex >= PDat.Player.Length) {
        return;
    }

    stats.OverallRank = GetOverallPlayerRank(playerIndex);
    stats.RankedPlayersCount = MRI.RankedPlayersCount;
    stats.Rating = class'BTGUI_PlayerRankingsReplicationInfo'.static.DisplayRating(PDat.Player[playerIndex].PLPoints[0]);
    stats.RankedRecords = PDat.Player[playerIndex].PLRankedRecords[0];
    stats.NumberOneRecords = PDat.Player[playerIndex].PLTopRecords[0];
    stats.PersonalRecords = PDat.Player[playerIndex].Records.Length;
    stats.SoloFinishes = PDat.Player[playerIndex].PLSF;
    stats.Objectives = PDat.Player[playerIndex].PLObjectives;
    stats.Hijacks = PDat.Player[playerIndex].PLHijacks;
    stats.RoundsPlayed = PDat.Player[playerIndex].Played;
    stats.Accolades = PDat.CountCompletedAchievements(self, playerIndex);
    stats.AccoladePoints = PDat.Player[playerIndex].PLAchiev;
    stats.Trophies = PDat.Player[playerIndex].Trophies.Length;
    stats.TrophiesExchanged = PDat.Player[playerIndex].TrophiesExchanged;
    Medals.FillPlayerTotals(playerIndex, stats);
    stats.Level = PDat.GetLevel(playerIndex);
    stats.Experience = PDat.Player[playerIndex].LevelData.Experience;
    stats.Currency = PDat.Player[playerIndex].LevelData.BTPoints;
    stats.PlayHours = PDat.Player[playerIndex].PlayHours;
    stats.bReady = true;
    CRI.ClientReceiveCompetitorStats(stats);
}

final function InternalOnRequestStoreItems( PlayerController requester, BTClient_ClientReplication CRI, string filter )
{
    SendStoreItems( requester, filter );
}

final function InternalOnRequestPlayerRanks(
    PlayerController requester,
    BTClient_ClientReplication CRI,
    int firstRank,
    byte ranksId,
    int rowCount)
{
    local BTStatsReplicator replicator;
    local class<BTGUI_PlayerRankingsReplicationInfo> repClass;

    if (CRI == none)
    {
        Warn("Invalid CRI; Query denied.");
        return;
    }

    if (!bShowRankings || ranksId >= ArrayCount(CRI.Rankings) || firstRank < -1)
        return;

    // Initialize the correct replication channel.
    if( CRI.Rankings[ranksId] == none )
    {
        switch( ranksId )
        {
            case 0:
                repClass = class'BTGUI_PlayerRankingsReplicationInfo';
                break;

            case 1:
                repClass = class'BT_QuarterlyPlayerRankingsState';
                break;

            case 2:
                repClass = class'BT_DailyPlayerRankingsState';
                break;

        }
        CRI.Rankings[ranksId] = Spawn( repClass, requester );
    }

    if (firstRank == -1 || CRI.Rankings[ranksId] == none || CRI.Rankings[ranksId].bStreamingRanks)
        return;

    replicator = Spawn( class'BTStatsReplicator', self );
    replicator.Initialize(CRI, firstRank, ranksId, rowCount);
}

final function InternalOnRequestRecordRanks( PlayerController requester, BTClient_ClientReplication CRI, int pageIndex, string query )
{
    local BTRecordsReplicator replicator;

    if (CRI == none)
    {
        Warn("Invalid CRI; Query denied.");
        return;
    }

    if( !bShowRankings )
        return;

    if( CRI.RecordsPRI == none )
    {
        CRI.RecordsPRI = Spawn( class'BTGUI_RecordRankingsReplicationInfo', requester );
        CRI.RecordsPRI.RecordsQuery = CurrentMapName;
        if( RDat.Rec[UsedSlot].SubLevels.Length == 0 )
        {
            CRI.RecordsPRI.RecordsSource = "Map";
        }
        else
        {
            CRI.RecordsPRI.RecordsSource = "Levels";
        }
    }

    if( pageIndex == -1 )
        return;

    replicator = Spawn( class'BTRecordsReplicator', self );
    replicator.Initialize( CRI.RecordsPRI, pageIndex, query );
}

final function bool IsTrialLevelLocked(
    BTClient_LevelReplication levelRep,
    int playerId,
    optional out string prerequisite
)
{
    local BTClient_LevelReplication prerequisiteLevel;

    prerequisite = "";
    if (levelRep == none || !levelRep.bRestrictAccess) {
        return false;
    }

    for (prerequisiteLevel = MRI.BaseLevel; prerequisiteLevel != none;
        prerequisiteLevel = prerequisiteLevel.NextLevel) {
        if (prerequisiteLevel == levelRep || prerequisiteLevel.LockedLevel != levelRep) {
            continue;
        }
        if (RDat.FindRecordSlot(prerequisiteLevel.MapIndex, playerId) != -1) {
            prerequisite = "";
            return false;
        }
        if (prerequisite == "") {
            prerequisite = Level.Game.StripColor(prerequisiteLevel.GetLevelName());
        }
    }

    return true;
}

private function string InternalOnPlayLocalRecentMap(string mapName)
{
    local int mapIndex;
    local string firstMap, mapFile;

    if (Level.NetMode != NM_Standalone || Level.bLevelChange || Level.NextURL != "") {
        return "A map change is underway.";
    }

    mapIndex = RDat.FindRecord(mapName);
    if (mapIndex >= 0 && MedalTarget != none) {
        mapName = RDat.Rec[MedalTarget.TravelMapIndex(mapIndex)].TMN;
    }
    if (mapName == "") {
        return "This map is unavailable.";
    }

    firstMap = Level.GetMapName(mapName, "", 0);
    mapFile = firstMap;
    while (mapFile != "") {
        if (mapFile ~= mapName || mapFile ~= (mapName $ ".ut2")) {
            Level.ServerTravel(mapName, false);
            return "";
        }
        mapFile = Level.GetMapName(mapName, mapFile, 1);
        if (mapFile ~= firstMap) {
            break;
        }
    }

    return "Map not installed: " $ mapName;
}

private function InternalOnGetLocalMapStats(out BTClient_VRI.MapVoteItem mapEntry)
{
    local int mapIndex, i, sublevelIndex;

    if (Level.NetMode != NM_Standalone || Level.bLevelChange) {
        return;
    }

    mapIndex = RDat.FindRecord(mapEntry.MapName);
    if (mapIndex == -1) {
        return;
    }

    for (i = 0; i < RDat.Rec[mapIndex].SubLevels.Length; ++i) {
        sublevelIndex = RDat.Rec[mapIndex].SubLevels[i];
        if (IsLocalMapVoteSublevel(mapIndex, sublevelIndex)) {
            ++mapEntry.SublevelCount;
        }
    }
    class'BTServer_VotingHandler'.static.PopulateMapVoteStats(self, mapIndex, GetLocalMapVotePlayerId(), mapEntry);
    if (mapEntry.Tier > 0.0) {
        mapEntry.LocalTierTint = class'BTServer_VotingHandler'.static.GetLocalTierTint(mapEntry.Tier);
    }
}

private function InternalOnGetLocalMapSublevels(
    BTClient_VRI.MapVoteItem hubEntry,
    out array<BTClient_VRI.MapVoteItem> sublevels)
{
    local BTClient_VRI.MapVoteItem item;
    local int hubIndex, i, j, sublevelIndex, playerId;

    if (Level.NetMode != NM_Standalone || Level.bLevelChange) {
        return;
    }
    hubIndex = RDat.FindRecord(hubEntry.MapName);
    if (hubIndex == -1) {
        return;
    }
    playerId = GetLocalMapVotePlayerId();
    for (i = 0; i < RDat.Rec[hubIndex].SubLevels.Length; ++i) {
        sublevelIndex = RDat.Rec[hubIndex].SubLevels[i];
        if (!IsLocalMapVoteSublevel(hubIndex, sublevelIndex)) {
            continue;
        }
        for (j = 0; j < sublevels.Length; ++j) {
            if (sublevels[j].MapName ~= RDat.Rec[sublevelIndex].TMN) {
                break;
            }
        }
        if (j == sublevels.Length) {
            class'BTServer_VotingHandler'.static.PopulateMapVoteSublevel(
                self, hubEntry.MapName, sublevelIndex, playerId, item);
            item.VoteIndex = hubEntry.VoteIndex;
            item.bEnabled = true;
            if (item.Tier > 0.0) {
                item.LocalTierTint = class'BTServer_VotingHandler'.static.GetLocalTierTint(item.Tier);
            }
            sublevels[j] = item;
        }
    }
}

private function bool IsLocalMapVoteSublevel(int hubIndex, int sublevelIndex)
{
    return sublevelIndex >= 0 && sublevelIndex < RDat.Rec.Length && sublevelIndex != hubIndex
        && RDat.Rec[sublevelIndex].TMN != "";
}

private function int GetLocalMapVotePlayerId()
{
    local PlayerController player;
    local BTClient_ClientReplication CRI;

    player = Level.GetLocalPlayerController();
    if (player != none && player.PlayerReplicationInfo != none) {
        CRI = GetRep(player);
        if (CRI != none) {
            return CRI.PlayerId;
        }
    }
    return 0;
}

final function bool InternalOnPlayerChangeLevel( Controller other,
    BTClient_ClientReplication CRI,
    BTClient_LevelReplication newLevel )
{
    local array<string> playerGuids;

    if (CRI == none)
    {
        Warn("Invalid CRI; Query denied.");
        return false;
    }

    if (IsTrialLevelLocked(newLevel, CRI.PlayerId))
    {
        PlayerController(other).ClientMessage( "You cannot access"
            @ newLevel.GetLevelName()
            @ "until you have beaten the necessary levels!"
        );
        return false;
    }

    if (CheckPointHandler != none) {
        CheckPointHandler.SavePlayerCheckpoint(other);
        if (CRI.PlayingLevel != newLevel) {
            CheckPointHandler.ClearPractice(other);
        }

    }
    if( GhostManager != none )
    {
        GhostManager.KillGhostFor( other );
        if (CRI.PlayingLevel != newLevel) {
            // The caller assigns PlayingLevel after this callback returns.
            GhostManager.RemoveEmptyLevelGhosts(CRI.PlayingLevel, other);
        }
    }

    ReplicateLevelState( CRI, newLevel );
    if (newLevel != none && GhostManager != none && newLevel.IsActive)
    {
        RDatManager.GetTopPlayerGuids(newLevel.MapIndex, playerGuids);
        GhostManager.SpawnGhosts(newLevel, playerGuids);
    }

    if (LevelActivityTracker != none) {
        LevelActivityTracker.PlayerChangedLevel(CRI, newLevel);
    }

    return true;
}

final function InternalOnServerQuery(PlayerController requester, BTClient_ClientReplication CRI, string query, optional int requestId)
{
    local BTQueryDataReplicationInfo queryRI;
    local int i;
    local array<string> params;
    local array<string> variable;
    local string playerId, mapId;

    if (CRI == none)
    {
        Warn("Invalid CRI; Query denied.");
        return;
    }

    Log( "server received a query with" @ query );
    Split(query, " ", params);
    if( params.Length == 0 )
    {
        queryRI = Spawn(class'BTQueryDataReplicationInfo', requester);
        if (queryRI != none) {
            queryRI.RequestId = requestId;
            queryRI.ErrorText = "Enter a map or player query to view details.";
        }
        return;
    }

    for( i = 0; i < params.Length; ++ i )
    {
        Split(params[i], ":", variable);
        if( variable.Length < 2 )
            continue;

        switch( Locs( variable[0] ) )
        {
            case "map":
                mapId = variable[1];
                break;

            case "player":
                playerId = variable[1];
                break;
        }
    }

    if( mapId != "" && playerId != "" )
    {
        queryRI = Spawn( class'BTRecordReplicationInfo', requester );
        if (queryRI == none) {
            return;
        }
        if( BuildRecordData( CRI, BTRecordReplicationInfo(queryRI), mapId, playerId ) == none )
        {
            queryRI.ErrorText = "No matching record found.";
        }
    }
    else if( mapId != "" )
    {
        queryRI = Spawn( class'BTQueryMapDataReplicationInfo', requester );
        if (queryRI == none) {
            return;
        }
        if( BuildMapData( CRI, BTQueryMapDataReplicationInfo(queryRI), mapId ) == none )
        {
            queryRI.ErrorText = "No matching map found.";
        }
    }
    else if( playerId != "" )
    {
        queryRI = Spawn( class'BTPlayerProfileReplicationInfo', requester );
        if (queryRI == none) {
            return;
        }
        if( BuildPlayerProfileData( BTPlayerProfileReplicationInfo(queryRI), playerId ) == none )
        {
            queryRI.ErrorText = "No matching player found.";
        }
    }

    if( queryRI == none )
    {
        queryRI = Spawn(class'BTQueryDataReplicationInfo', requester);
        if (queryRI == none) {
            return;
        }
        queryRI.ErrorText = "Use map:<name or ID>, player:<name or ID>, or both.";
    }
    queryRI.RequestId = requestId;
}

// Expects params to consist of: "map:mapIndex"
final function BTQueryMapDataReplicationInfo BuildMapData( BTClient_ClientReplication CRI, BTQueryMapDataReplicationInfo mapData, string mapId )
{
    local int mapIndex;

    mapIndex = QueryMapIndex( mapId );
    if( mapIndex == -1 )
        return none;

    mapData.MapId = mapId;
    mapData.MapName = RDat.Rec[mapIndex].TMN;
    mapData.AverageRecordTime = GetAverageRecordTime( mapIndex );
    mapData.CompletedCount = RDat.Rec[mapIndex].TMFinish;
    mapData.HijackedCount = RDat.Rec[mapIndex].TMHijacks;
    mapData.FailedCount = RDat.Rec[mapIndex].TMFailures;
    mapData.PlayHours = RDat.Rec[mapIndex].PlayHours;
    mapData.bIsRanked = RDat.IsRankedMap(mapIndex);
    mapData.bMapIsActive = RDat.Rec[mapIndex].bMapIsActive;
    mapData.RegisterDate = RDat.Rec[mapIndex].RegisteredAt;
    mapData.LastPlayedDate = RDat.Rec[mapIndex].LastPlayedAt;
    mapData.Rating = RDat.Rec[mapIndex].Rating;

    return mapData;
}

// Expects params to consist of: "record:mapIndex:playerIndex"
final function BTRecordReplicationInfo BuildRecordData( BTClient_ClientReplication CRI, BTRecordReplicationInfo recordData, string mapId, string playerId )
{
    local int mapIndex, playerIndex, recordIndex, requesterRecordIndex, tier, version;
    local string digest;
    local BTRecordTargets lookup;
    local BTClient_LevelReplication activeLevel;

    mapIndex = QueryMapIndex( mapId );
    playerIndex = QueryPlayerIndex( playerId );
    if( playerIndex == -1 || mapIndex == -1 )
        return none;

    recordIndex = RDat.FindRecordByPlayerIndex( mapIndex, playerIndex );
    if( recordIndex == -1 )
        return none;

    recordData.PlayerId = string(playerIndex + 1);
    recordData.MapId = string(mapIndex + 1);
    recordData.PlayerName = PDat.Player[playerIndex].PLName;
    recordData.MapName = RDat.Rec[mapIndex].TMN;
    recordData.RecordRank = recordIndex + 1;
    recordData.RecordTime = RDat.Rec[mapIndex].PSRL[recordIndex].SRT;
    recordData.RecordDate = RDat.Rec[mapIndex].PSRL[recordIndex].RecordedAt;
    if ((RDat.Rec[mapIndex].PSRL[recordIndex].Flags & 0x08) != 0/*RFLAG_GHOST*/) {
        recordData.GhostId = recordIndex + 1;

        activeLevel = CRI.PlayingLevel;
        if (activeLevel == none) {
            activeLevel = MRI.MapLevel;
        }
        recordData.bIsCurrentMap = activeLevel != none && mapIndex == activeLevel.MapIndex;
    }
    for (tier = 1; tier <= 6; ++tier)
        if (RDat.bGroupTargets) {
            if (RDat.HasMedalTargets(mapIndex))
                recordData.Targets[tier-1] = RDat.Rec[mapIndex].GroupTargets[tier-1];
        } else {
            recordData.Targets[tier-1] = int(1000 * class'BTMedals'.static.GetTargetTime(RDat, mapIndex, recordIndex, tier));
        }

    version = RDat.Rec[mapIndex].PSRL[recordIndex].MapVersion;
    digest = RDat.VersionHash(mapIndex, version);
    recordData.bComparable = Len(digest) == 32 && (RDat.Rec[mapIndex].PSRL[recordIndex].Flags & 1) == 0;
    if (digest == "") {
        digest = RDat.VersionHash(mapIndex, RDat.Rec[mapIndex].LastMapVersion);
        if (recordData.bIsCurrentMap) digest = CurrentMapMD5;
    }
    if (Len(digest) == 32 && GhostSync != none && GhostSync.CanRestore()) {
        lookup = Spawn(class'BTRecordTargets', recordData);
        if (lookup != none) lookup.BeginLookup(recordData, digest);
    }
    recordData.Completed = RDat.Rec[mapIndex].PSRL[recordIndex].ObjectivesCount;
    recordData.AverageDodgeTiming = 0.00;
    recordData.BestDodgeTiming = 0.00;
    recordData.WorstDodgeTiming = 0.00;

    requesterRecordIndex = RDat.FindRecordSlot(mapIndex, CRI.PlayerId);
    if (requesterRecordIndex != -1)
    {
        recordData.bRequesterHasRecord = true;
        recordData.RequesterRecordTime = RDat.Rec[mapIndex].PSRL[requesterRecordIndex].SRT;
        recordData.bRequesterRecordUsedCheckpoint = (RDat.Rec[mapIndex].PSRL[requesterRecordIndex].Flags & 0x01/**RFLAG_CP*/) != 0;
    }

    return recordData;
}

// Expects params to consist of: "record:mapIndex:playerIndex"
final function BTPlayerProfileReplicationInfo BuildPlayerProfileData( BTPlayerProfileReplicationInfo profileData, string playerId )
{
    local int playerIndex;

    playerIndex = QueryPlayerIndex( playerId );
    if( playerIndex == -1 )
        return none;

    profileData.PlayerId = playerId;
    profileData.PlayerName = PDat.Player[playerIndex].PLName;
    profileData.CountryCode = PDat.Player[playerIndex].IpCountry;
    profileData.RegisterDate = PDat.Player[playerIndex].RegisteredAt;
    profileData.LastPlayedDate = PDat.Player[playerIndex].LastPlayedAt;
    profileData.RankedELORating = class'BTGUI_PlayerRankingsReplicationInfo'.static.DisplayRating(PDat.Player[playerIndex].PLPoints[0]);
    profileData.RankedELORatingChange = profileData.RankedELORating - PDat.Player[playerIndex].LastknownPoints;
    profileData.NumStars = PDat.Player[playerIndex].PLTopRecords[0];
    profileData.NumRankedRecords = PDat.Player[playerIndex].RankedRecords.Length;
    profileData.NumRecords = PDat.Player[playerIndex].Records.Length;
    profileData.NumObjectives = PDat.Player[playerIndex].PLObjectives;
    profileData.NumRounds = PDat.Player[playerIndex].Played;
    profileData.NumHijacks = PDat.Player[playerIndex].PLHijacks;
    profileData.NumFinishes = PDat.Player[playerIndex].PLSF;
    profileData.AchievementPoints = PDat.Player[playerIndex].PLAchiev;
    profileData.PlayTime = PDat.Player[playerIndex].PlayHours;
    return profileData;
}

final function bool ModeIsTrials()
{
    return CurMode != none && CurMode.IsA('BTServer_TrialMode');
}

function DriverEnteredVehicle( Vehicle v, Pawn other )
{
    super.DriverEnteredVehicle( v, other );

    // Ensure this is an actual player, not a bot.
    if( Bot(v.Controller) != none )
    {
        return;
    }

    if( Store != none )
    {
        Store.ModifyVehicle( other, v, PDat, GetRep( v.Controller ) );
    }
}

/** Reset Time, add ranked stuff, handle client spawn and checkpoints! */
function ModifyPlayer( Pawn other )
{
    local BTClient_ClientReplication CRI;

    super.ModifyPlayer( other );
    if( other == none
        || PlayerController(other.Controller) == none
        || other.PlayerReplicationInfo == none
        || other.IsA('BTClient_Ghost') )
    {
        return;
    }
    CRI = GetRep( other.Controller );
    if (CRI == none) {
        return;
    }

    if (CRI.bBriefingSpawnPending) {
        class'BTTrialBriefing'.static.HidePendingPawn(other);
        return;
    }

    // Can happen on force-respawn instigated by map-triggers.
    if (CRI.myPawn == other) {
        if (CheckPointHandler != none) {
            CheckPointHandler.QueueCheckpointRelocation(other, CRI);
        }
        return;
    }

    CRI.SpawnPing = other.PlayerReplicationInfo.Ping;
    CRI.myPawn = other;
    CRI.NetUpdateTime = Level.TimeSeconds - 1;
    if (CheckPointHandler != none
    && !CheckPointHandler.IsRestoringCheckpoint(other.Controller)) {
        CheckPointHandler.ApplyPendingUseReset(other.Controller);
    }
    CurMode.ModeModifyPlayer( other, other.Controller, CRI );
    if( Store != none )
    {
        Store.ModifyPawn( other, PDat, CRI );
        if( PDat.IsUsingItemById( CRI.PlayerIndex, "Trailer" ) )
        {
            SetupTrailer(other, CRI);
        }
    }
    if (CheckPointHandler != none &&
        CheckPointHandler.IsCheckpointPractice(other.Controller)
    && !CheckPointHandler.IsRestoringCheckpoint(other.Controller)) {
        CheckPointHandler.ApplyPracticeToPawn(other, CRI.ClientSpawnPawn == other);
    }
}

private function SetupTrailer(Pawn pawn, BTClient_ClientReplication client)
{
    local int i;
    local bool bTrailerRegistered;

    for( i = 0; i < Trailers.Length; ++ i )
    {
        if( Trailers[i].PlayerIndex == client.PlayerIndex )
        {
            bTrailerRegistered = true;
        }
    }

    if( !bTrailerRegistered )
    {
        Trailers.Insert( 0, 1 );
        Trailers[0].PlayerIndex = client.PlayerIndex;
    }

    for( i = 0; i < Trailers.Length; ++ i )
    {
        if( Trailers[i].PlayerIndex == client.PlayerIndex )
        {
            // If hasn't got one yet, create one
            //if( Trailers[i].T == None )
            //{
                if( Trailers[i].Info != none )
                {
                    Trailers[i].Info.Destroy();
                }

                Trailers[i].Info = Spawn( TrailerInfoClass, pawn.Controller );
                if( Trailers[i].Info != None )
                {
                    Trailers[i].Info.RankSkin = PDat.Player[client.PlayerIndex].Inventory.TrailerSettings;
                    Trailers[i].Info.TrailerClass = RankTrailerClass;
                }
            //}

            // Update it, BPI will automaticly spawn new trailers
            if( Trailers[i].Info != None )
            {
                Trailers[i].Info.Pawn = pawn;
                if( Level.NetMode != NM_DedicatedServer )
                {
                    Trailers[i].Info.PostNetReceive();
                }
            }
        }
    }
}

final function string GetBuildVersionString()
{
    return BTVersion $ "+" $ string(BTServerBuildRevision);
}

event PreBeginPlay()
{
    local int i;
    local string Credits;
    local GameObjective Obj;

    ConfigureMaplistManager();

    FullLog( "====================================" );
    FullLog( string(Name) @ GetBuildVersionString() @ CREDITS );
    // Make sure 'self' is not in ServerPckages!
    FullLog( "Checking ServerPackages for ServerBTimes.u" );
    if( IsInServerPackages() )
        FullLog( "ServerBTimes.u was found in ServerPackages!, removing. Please do not add ServerBTimes.u in ServerPackages!" );

    if( ASGameInfo(Level.Game) != none )
    {
        AssaultGame = ASGameInfo(Level.Game);
        Tag = 'EndRound';

        // Replace some classes
        if( AssaultGame.VotingHandlerClass == None || AssaultGame.VotingHandlerClass == class'xVotingHandler' )
            AssaultGame.VotingHandlerClass = Class'BTServer_VotingHandler';

        AssaultGame.bPlayersBalanceTeams = false;
    }

    if( !Level.Game.IsA('Invasion') )
    {
        Level.Game.ScoreBoardType = string( Class'BTClient_TrialScoreBoard' );
    }

    // Get currentmapname by looking at this class FullName i.e Map.Package.Class
    CurrentMapName = Left( string(Self), InStr( string(Self), "." ) );
    // CurrentMapName = Outer.name;

    LoadData();
    RecordOutbox = Spawn(class'BTRecordOutbox', self);
    if (RecordOutbox != none)
        RecordOutbox.Initialize(self);
    GhostSync = Spawn(class'BTGhostSync', self);
    ResolveCurrentMap();
    RecordSync = Spawn(class'BTRecordSync', self);
    if (RecordSync != none)
        RecordSync.Initialize(self);
    if (class'BTOnlineService'.default.PlaytimeIntervalSeconds > 0
        && class'BTOnlineService'.default.bSubmitRecords && class'BTOnlineService'.static.IsConfigured()
        && class'BTOnlineService'.default.RecordServerKey != "" && CurrentMapMD5 != "")
    {
        ParticipationTracker = Spawn(class'BTPlaytimeTracker', self);
        if (ParticipationTracker != none)
            ParticipationTracker.Initialize(self);
    }

    MRI = Spawn( Class'BTClient_MutatorReplicationInfo' );
    MRI.MapRatingMinRecords = class'BTServer_RecordsData'.static.GetMinMapRecords();
    MRI.AddToPackageMap();  // Temporary ServerPackage
    MRI.OnRequestPlayerRanks = InternalOnRequestPlayerRanks;
    MRI.OnRequestRecordRanks = InternalOnRequestRecordRanks;
    MRI.OnServerQuery = InternalOnServerQuery;
    MRI.OnPlayerChangeLevel = InternalOnPlayerChangeLevel;
    if (Level.NetMode == NM_Standalone) {
        MRI.OnGetLocalMapStats = InternalOnGetLocalMapStats;
        MRI.OnGetLocalMapSublevels = InternalOnGetLocalMapSublevels;
        MRI.OnPlayLocalRecentMap = InternalOnPlayLocalRecentMap;
    }

    // Dangerous code
    /*for( i = 0; i < Store.Items.Length; ++ i )
    {
        if( Store.Items[i].ItemClass != "" )
        {
            AddToPackageMap( Left( Store.Items[i].ItemClass, InStr( Store.Items[i].ItemClass, "." ) ) );
        }

        if( Store.Items[i].IMG != "" )
        {
            AddToPackageMap( Left( Store.Items[i].IMG, InStr( Store.Items[i].IMG, "." ) ) );
        }
    }*/

    // Get a list of all the objectives, for ClientSpawn performance
    if( AssaultGame != none )
    {
        foreach AllActors( class'GameObjective', Obj )
            Objectives[Objectives.Length] = Obj;

        AssaultGame.DrawGameSound = '';//GameSounds.Fanfares.UT2K3Fanfare01;
        AssaultGame.AttackerWinRound[0] = AssaultGame.DrawGameSound;
        AssaultGame.AttackerWinRound[1] = AssaultGame.DrawGameSound;
        AssaultGame.DefenderWinRound[0] = AssaultGame.DrawGameSound;
        AssaultGame.DefenderWinRound[1] = AssaultGame.DrawGameSound;
    }

    for( i = 0; i < TrialModes.Length; ++ i )
    {
        if( TrialModes[i].static.DetectMode( self ) )
        {
            CurMode = TrialModes[i].static.NewInstance( self );
            FullLog( "Trials mode: " $ CurMode.ModeName );
            break;
        }
    }

    MRI.bCheckpointPlacementEnabled = CurMode != none && CurMode.CanSetClientSpawn();

    Store = class'BTStore'.static.Load( self );
    if( Store != none && Store.Teams.Length > 0 )
    {
        // Replicate all teams to the client side and its state.
        for( i = 0; i < Min( Store.Teams.Length, 3 ); ++ i )
        {
            MRI.Teams[i].Name = Store.Teams[i].Name;
            MRI.Teams[i].Points = Store.Teams[i].Points;
            MRI.Teams[i].Voters = Store.Teams[i].Voters;
        }
    }
}

final function string GetRecordTopHolders( int mapIndex )
{
    local int i;
    local float time;
    local string s;

    if( RDat.Rec[mapIndex].PSRL.Length == 0 )
    {
        return "";
    }

    time = RDat.Rec[mapIndex].PSRL[0].SRT;
    for( i = 0; i < RDat.Rec[mapIndex].PSRL.Length; ++ i )
    {
        if (RDat.Rec[mapIndex].PSRL[i].SRT != time)
        {
            break;
        }

        if( i != 0 )
        {
            s $= ", ";
        }

        s $= PDat.Player[RDat.Rec[mapIndex].PSRL[i].PLs-1].PLNAME;
    }
    return s;
}

final function GetInstalledMaps(out array<string> mapNames)
{
    if (MapInventory == none) {
        MapInventory = new(self) class'BTServer_MapInventory';
        MapInventory.Build(Level);
    }
    MapInventory.GetMaps(mapNames);
}

event PostBeginPlay()
{
    local BroadcastHandler Bch;
    local BTClient_LevelReplication myLevel;

    super.PostBeginPlay();
    CheckPointHandler = Spawn(Class'BTCheckpointHandler', self);
    PrepareRoundSession();
    if (AssaultGame != none) {
        RoundStartListener = Spawn(class'BTRoundStartListener', self, 'StartRound');
    }
    if (Level.NetMode != NM_Client)
        Spawn(class'BTStoreService', self);
    CurMode.ModePostBeginPlay();
    if (MRI.MapLevel == none && MRI.BaseLevel != none) {
        LevelActivityTracker = Spawn(class'BTLevelActivityTracker', self);
    }

    if( NotifyClass.default.Host != "" )
    {
        Notify = Spawn(NotifyClass, self);
        if (Notify != none) {
            Notify.Connect();
        }
    }

    AchievementsManager = class'BTAchievements'.static.Load();
    AchievementsManager.InitForMap(self, Level.Title);

    ChallengesManager = class'BTChallenges'.static.Load();
    ChallengesManager.GenerateTodayChallenges(Level, RDat, CurrentMapName);

    MedalTarget = Spawn(class'BTMedalTarget', self);
    if( bShowRankings )
    {
        Ranks = Spawn( class'BTRanks', self );
        MRI.PlayerRatingMinRecords = Ranks.GetMinPlayerRecords();
        Ranks.CalcTopLists(RankingsDataCache);
        if (bUpdateWebOnNextMap || (bGenerateBTWebsite && RecentRecordsManager != none
            && RecentRecordsManager.NeedsWebsiteUpdate())) {
            FullLog("Writing WebBTimes.html");
            CreateWebBTimes();
            if (bUpdateWebOnNextMap) {
                bUpdateWebOnNextMap = false;
                SaveConfig();
            }
        }

        MRI.PlayersCount = PDat.TotalActivePlayersCount;
        MRI.MaxRecords = RDat.Rec.Length;
    } else {
        MedalTarget.Rebuild();
    }

    Medals = Spawn(class'BTMedals', self);
    Medals.InitializeMedals();
    ReconcileAchievementProgress();
    for (myLevel = MRI.BaseLevel; myLevel != none; myLevel = myLevel.NextLevel) {
        RefreshLevelTopRecords(myLevel);
    }

    ModeRules = Spawn( Class'BTGameRules', self );
    Level.Game.AddGameModifier( ModeRules );

    Bch = Spawn( class'BTBroadcastHandler', self );
    Bch.NextBroadcastHandler = Level.Game.BroadcastHandler;
    Level.Game.BroadcastHandler = Bch;

    PrepareMapAchievements();
    BuildEventDescription( EventMessages );
}

final function PrepareMapAchievements()
{
    local Decoration D;
    local bool bHasSirDicky;

    foreach AllActors( class'Decoration', D )
    {
        if( D.IsA('SirDicky') )
        {
            if (Spawn(class'BTAchievement_SirDicky', self,, D.Location, D.Rotation) != none) {
                bHasSirDicky = true;
            }
        }
    }

    if (bHasSirDicky) {
        AchievementsManager.RegisterMapAchievement('sirdicky');
    }

    AchievementsManager.PrepareMapPickupAchievements(self, Level.Title);
}

final function BTServer_MapAchievementTracker GetOrCreateMapAchievementTracker()
{
    if (MapAchievementTracker == none) {
        MapAchievementTracker = Spawn(class'BTServer_MapAchievementTracker', self);
    }
    return MapAchievementTracker;
}

final function bool HasMapAchievementTracker()
{
    return MapAchievementTracker != none;
}

final function OnMapPickupQuery(Pawn player, Pickup item, bool bAccepted)
{
    if (MapAchievementTracker != none) {
        MapAchievementTracker.RecordPickup(player, item, bAccepted);
    }
}

final function AwardMapAchievement(Controller player, name achievementId)
{
    local BTClient_ClientReplication CRI;

    if (PlayerController(player) == none
        || (CheckPointHandler != none && CheckPointHandler.IsCheckpointPractice(player))) {
        return;
    }

    CRI = GetRep(player);
    if (CRI != none) {
        PDatManager.ProgressAchievementByID(CRI.PlayerIndex, achievementId);
    }
}

final function AwardMapAchievementForPlayerIndex(int playerIndex, name achievementId)
{
    PDatManager.ProgressAchievementByID(playerIndex, achievementId);
}

final function ProcessSirDickyAchievement( Pawn instigator )
{
    if (instigator != none) {
        AwardMapAchievement(instigator.Controller, 'sirdicky');
    }
}

// Return an array with info(i.e Record Time) about the requested map
final function GetMapInfo( string MapName, out array<string> MapInfo )
{
    local int i, j;

    if( MapName == "" )
        MapName = CurrentMapName;

    j = RDat.Rec.Length;
    MapName = Caps( MapName );
    for( i = 0; i < j; ++ i )
    {
        if( InStr( Caps( RDat.Rec[i].TMN ), MapName ) != -1 )
        {
            MapInfo[MapInfo.Length] = lzMapName$": "$RDat.Rec[i].TMN$"."$i+1 @ "- Played Hours:" $ int(RDat.Rec[i].PlayHours);
            MapInfo[MapInfo.Length] = lzFinished$": "$RDat.Rec[i].TMFinish @ "-" @ lzHijacks$":"$RDat.Rec[i].TMHijacks @ "-" @ lzFailures$":"$RDat.Rec[i].TMFailures;
            MapInfo[MapInfo.Length] = "Average Time: "$Class'BTClient_Interaction'.default.TimePrimaryColor$TimeToStr(GetAverageRecordTime( i ));

            // Add the all 3 top records info
            // Check whether its a solo map
            if( RDat.Rec[i].PSRL.Length > 0 )
            {
                MapInfo[MapInfo.Length] = lzRecordTime$": "$Class'BTClient_Interaction'.default.TimePrimaryColor$TimeToStr( RDat.Rec[i].PSRL[0].SRT );
                MapInfo[MapInfo.Length] = lzRecordAuthor$": "$PDat.Player[RDat.Rec[i].PSRL[0].PLs-1].PLNAME;
                if( RDat.Rec[i].PSRL.Length > 1 )
                {
                    MapInfo[MapInfo.Length] = lzRecordTime$": "$Class'BTClient_Interaction'.default.TimePrimaryColor$TimeToStr( RDat.Rec[i].PSRL[1].SRT );
                    MapInfo[MapInfo.Length] = lzRecordAuthor$": "$PDat.Player[RDat.Rec[i].PSRL[1].PLs-1].PLNAME;
                    if( RDat.Rec[i].PSRL.Length > 2 )
                    {
                        MapInfo[MapInfo.Length] = lzRecordTime$": "$Class'BTClient_Interaction'.default.TimePrimaryColor$TimeToStr( RDat.Rec[i].PSRL[2].SRT );
                        MapInfo[MapInfo.Length] = lzRecordAuthor$": "$PDat.Player[RDat.Rec[i].PSRL[2].PLs-1].PLNAME;

                        if( RDat.Rec[i].PSRL.Length > 3 )
                            MapInfo[MapInfo.Length] = lzRecords$": "$RDat.Rec[i].PSRL.Length;
                    }
                }
            }
            break;
        }
    }
    return;
}

final function int QueryPlayerIndex( string q )
{
    local int i;
    local string pName;

    if( int(q) > 0 )
    {
        return Min(int(q)-1, PDat.Player.Length-1);
    }

    pName = Caps(q);
    for( i = 0; i < PDat.Player.Length; ++ i )
    {
        if( InStr(Caps(%PDat.Player[i].PLName), pName) != -1 )
        {
            return i;
        }
    }
    return -1;
}

final function int QueryMapIndex( string q )
{
    local int index;

    if( int(q) > 0 )
    {
        return Min(int(q)-1, RDat.Rec.Length-1);
    }

    index = RDat.FindRecord(q);
    if( index != -1 )
        return index;

    // Try partial matching.
    return RDat.FindRecordMatch(q);
}

final function QueryPlayerMeta( int playerIndex, out array<string> columns )
{
    columns[columns.Length] = "This player has hijacked a record" @ cGold$PDat.Player[playerIndex].PLHijacks$cWhite
        @ "times, and played" @ cDarkGray$PDat.Player[playerIndex].Played$cWhite
        @ "rounds in" @ cDarkGray$int(PDat.Player[playerIndex].PlayHours)$cWhite @ "hours";
    columns[columns.Length] = "Last played:" @ cDarkGray$class'BTClient_Interaction'.static.UnixDateToString(PDat.Player[playerIndex].LastPlayedAt);
    columns[columns.Length] = "Join date:" @ cDarkGray$class'BTClient_Interaction'.static.UnixDateToString(PDat.Player[playerIndex].RegisteredAt);
}

final function QueryPlayerRecords( int playerIndex, out array<string> records )
{
    local int i;
    local int mapIndex, recordIndex;

    if (Ranks == none) {
        return;
    }

    for( i = 0; i < Min( PDat.Player[playerIndex].RankedRecords.Length, 15 ); ++ i )
    {
        if (!Ranks.ResolveRankedRecord(playerIndex, i, mapIndex, recordIndex) || !RDat.IsRankedMap(mapIndex)) {
            continue;
        }

        records[records.Length] = "Rank"
            @ recordIndex+1
            @ "-"
            @ Class'BTClient_Interaction'.default.TimePrimaryColor
            $ (Ranks.GetPointsForTime(mapIndex, RDat.BoardRun(mapIndex, recordIndex).SRT)
                /FMax(1.0, Ranks.GetPointsForTime(mapIndex, RDat.BoardRun(mapIndex, 0).SRT))*10.0)
            @ TimeToStr(RDat.BoardRun(mapIndex, recordIndex).SRT)
            @ cWhite$"-"
            @ Eval( RDat.IgnoreStats(mapIndex), cRed$RDat.Rec[mapIndex].TMN, RDat.Rec[mapIndex].TMN );
    }
}

final function QueryPlayerRecentRecords(int playerIndex, out array<string> records)
{
    local int i, playerId;
    local array<BTServer_RecentRecordsData.sPlayerRecord> recent;

    records.Length = 0;
    if (RecentRecordsManager == none || playerIndex < 0 || playerIndex >= PDat.Player.Length) {
        return;
    }

    playerId = playerIndex + 1;
    RecentRecordsManager.GetPlayerRecentRecords(playerId, recent);
    records.Length = recent.Length;
    for (i = 0; i < recent.Length; ++i) {
        records[i] = recent[i].MapName @ class'BTClient_Interaction'.default.TimePrimaryColor
            $ class'BTClient_Interaction'.static.FormatTimeCompact(recent[i].RecordTime);
    }
}

final function GetObsoleteRecords( PlayerController PC, out array<string> records )
{
    local int i;

    for( i = 0; i < RDat.Rec.Length; ++ i )
    {
        if( RDat.Rec[i].bMapIsActive )
        {
            continue;
        }

        if( RDat.Rec[i].PSRL.Length > 0 )
        {
            records[records.Length] = Class'BTClient_Interaction'.default.TimePrimaryColor
                $ TimeToStr(RDat.Rec[i].PSRL[0].SRT) @ cWhite
                $ "-" @ RDat.Rec[i].TMN
                @ "set by" @ PDat.Player[RDat.Rec[i].PSRL[0].PLs-1].PLName;
        }
        else
        {
            records[records.Length] = RDat.Rec[i].TMN;
        }
    }
}

final function GetMissingRecords( PlayerController PC, out array<string> records, out int NumHave, out int NumMissing )
{
    local int CurRec, NumRecs;
    local int CurPos, MaxPos;
    local int playerId;
    local bool bFound;

    playerId = FastFindPlayerId( PC );
    if( playerId <= 0 )
        return;

    NumRecs = RDat.Rec.Length;
    for( CurRec = 0; CurRec < NumRecs; ++ CurRec )
    {
        if( RDat.IgnoreStats(CurRec) )
        {
            continue;
        }

        bFound = False;

        MaxPos = Min( RDat.Rec[CurRec].PSRL.Length, MaxRankedPlayers );
        if( MaxPos > 0 )
        {
            for( CurPos = 0; CurPos < MaxPos; ++ CurPos )
            {
                if( RDat.Rec[CurRec].PSRL[CurPos].PLs == playerId )
                {
                    ++ NumHave;
                    bFound = True;
                    break;
                }
            }

            if( !bFound )
            {
                ++ NumMissing;
                records[records.Length] = Class'BTClient_Interaction'.default.TimePrimaryColor
                    $ TimeToStr(RDat.Rec[CurRec].PSRL[0].SRT) @ cWhite
                    $ "-" @ RDat.Rec[CurRec].TMN;
            }
        }
    }
}

final function GetBadRecords( PlayerController PC, out array<string> records, out int NumBad )
{
    local int CurRec, NumRecs;
    local int CurPos, MaxPos;
    local int playerId;
    local string rank;

    playerId = FastFindPlayerId( PC );
    if( playerId <= 0 )
        return;

    NumRecs = RDat.Rec.Length;
    for( CurRec = 0; CurRec < NumRecs; ++ CurRec )
    {
        if( RDat.IgnoreStats(CurRec) )
        {
            continue;
        }

        MaxPos = RDat.Rec[CurRec].PSRL.Length;
        for( CurPos = 0; CurPos < MaxPos; ++ CurPos )
        {
            if( RDat.Rec[CurRec].PSRL[CurPos].PLs == playerId )
            {
                if( CurPos >= MaxRankedPlayers )
                {
                    rank = string(CurPos+1);
                    if( CurPos+1 < 9 )
                    {
                        rank = "0"$rank;
                    }
                    records[records.Length] = "Rank" @ rank @ "-" @ cDarkGray$TimeToStr(RDat.Rec[CurRec].PSRL[CurPos].SRT) @ cWhite$"-" @ RDat.Rec[CurRec].TMN;
                    ++ NumBad;
                }
                break;
            }
        }
    }

    if( records.Length == 0 )
    {
        records[records.Length] = "No bad solo records found!";
    }
}

final static function BTClient_ClientReplication GetRep( Controller C )
{
    local LinkedReplicationInfo LRI;

    for( LRI = C.PlayerReplicationInfo.CustomReplicationInfo; LRI != None; LRI = LRI.NextReplicationInfo )
    {
        if (BTClient_ClientReplication(LRI) != none && BTClient_GhostReplication(LRI) == none) {
            return BTClient_ClientReplication(LRI);
        }
    }
    return None;
}

/** Alot of commands to convert yet hehe :P */
final private function bool ClientExecuted( PlayerController sender, string command, optional array<string> params )
{
    local int i, j, n;
    local BTClient_ClientReplication Rep;
    local string S;
    local Controller C;
    local PlayerController creditRecipient;
    local BTClient_ClientReplication recipientRep;
    local array<string> output;
    local int playerIndex, creditAmount, matchingPlayers;
    local string recipientName, candidateName;
    local bool bExactCreditMatch;

    switch( command )
    {
        case "recentrecords":
            Rep = GetRep(sender);
            if (Rep != none) {
                QueryRecentTopRecords(output, MaxRecentRecords);
                Rep.ClientCleanText();
                Rep.ClientSendText("Most Recent Records");
                Rep.ClientSendText("");
                if (output.Length == 0) {
                    Rep.ClientSendText("No recent #1 records.");
                }
                for (i = 0; i < output.Length; ++i) {
                    Rep.ClientSendText(output[i]);
                }
            }
            break;

        case "recenthistory":
            Rep = GetRep( sender );
            if( Rep != None )
            {
                Rep.ClientCleanText();
                Rep.ClientSendText("History");
                Rep.ClientSendText("");   // new line!
                for( i = History.Length-1; i >= 0; -- i )
                    Rep.ClientSendText( History[i] );
            }
            break;

        case "recentmaps":
            Rep = GetRep( sender );
            if( Rep != None )
            {
                Rep.ClientCleanText();
                Rep.ClientSendText("Latest Maps");
                Rep.ClientSendText("");   // new line!
                j = RDat.Rec.Length;
                for( i = j-1; i >= 0; -- i )
                {
                    if( j-i > MaxRecentMaps )
                        break;

                    Rep.ClientSendText( RDat.Rec[i].TMN );
                }
            }
            break;

        case "showmapinfo":
            Rep = GetRep( sender );
            if( Rep != none )
            {
                Rep.ClientCleanText();
                if( params.Length == 0 )
                {
                    params.Insert( 0, 1 );
                }
                Rep.ClientSendText("Map Stats");
                Rep.ClientSendText("");   // new line!
                GetMapInfo( params[0], output );
                for( i = 0; i < output.Length; ++ i )
                {
                    Rep.ClientSendText( output[i] );
                }
            }
            break;

        case "showplayerinfo":
            Rep = GetRep(sender);
            if( Rep != none )
            {
                Rep.ClientCleanText();

                if( params.Length == 0 )
                {
                    params.Insert( 0, 1 );
                    params[0] = sender.GetHumanReadableName();
                }

                playerIndex = QueryPlayerIndex(params[0]);
                if( playerIndex == -1 )
                {
                    Rep.ClientSendText("Player Profile");
                    Rep.ClientSendText("");   // new line!
                    Rep.ClientSendText("Couldn't find a match with" @ params[0]);
                    break;
                }

                Rep.ClientSendText("Player Profile" @ PDat.Player[playerIndex].PLName$"."$cDarkGray$playerIndex+1);
                Rep.ClientSendText("");   // new line!
                QueryPlayerMeta(playerIndex, output);
                for( i = 0; i < output.Length; ++ i )
                {
                    Rep.ClientSendText(output[i]);
                }
                output.Length = 0;
                QueryPlayerRecords(playerIndex, output);
                Rep.ClientSendText("");   // new line!
                if( output.Length == 0 )
                {
                    Rep.ClientSendText(cGold$"Has no top records!");
                }
                else
                {
                    Rep.ClientSendText(cGold$Min(output.Length, 15)$"/"$PDat.Player[playerIndex].RankedRecords.Length @ "top records:");
                    for( i = 0; i < output.Length; ++ i )
                    {
                        Rep.ClientSendText(output[i]);
                    }
                    Rep.ClientSendText("");   // new line!
                }
                QueryPlayerRecentRecords(playerIndex, output);
                if( output.Length == 0 )
                {
                    Rep.ClientSendText(cGold$"Hasn't recently set any records!");
                }
                else
                {
                    Rep.ClientSendText(cGold$"Most recent records:");
                    for (i = 0; i < output.Length; ++i) {
                        Rep.ClientSendText(output[i]);
                    }
                }
            }
            break;

        case "showobsoleterecords":
            Rep = GetRep( sender );
            if( Rep != none )
            {
                Rep.ClientCleanText();

                Rep.ClientSendText("Obsolete Records");
                GetObsoleteRecords( sender, output );
                Rep.ClientSendText("");   // new line!
                Rep.ClientSendText( class'HUD'.default.GoldColor $ Min( output.Length, 15 ) @ lzRandomPick );
                for( i = 0; i < output.Length && n < 15; ++ i )
                {
                    j = Rand( output.Length - 1 );
                    Rep.ClientSendText( output[j] );
                    output.Remove( j, 1 );
                    -- i;
                    ++ n;
                }
            }
            break;

        case "showmissingrecords":
            Rep = GetRep( sender );
            if( Rep != none )
            {
                Rep.ClientCleanText();

                Rep.ClientSendText("Missing Records");
                Rep.ClientSendText("");   // new line!
                GetMissingRecords( sender, output, j, i );
                Rep.ClientSendText( "You are missing" @ i @ "records!" );
                Rep.ClientSendText( "You have" @ j @ "records!" );
                Rep.ClientSendText("");   // new line!
                Rep.ClientSendText( class'HUD'.default.GoldColor $ Min( output.Length, 15 ) @ lzRandomPick );
                for( i = 0; i < output.Length && n < 15; ++ i )
                {
                    j = Rand( output.Length - 1 );
                    Rep.ClientSendText( output[j] );
                    output.Remove( j, 1 );
                    -- i;
                    ++ n;
                }
            }
            break;

        case "showbadrecords":
            Rep = GetRep( sender );
            if( Rep != none )
            {
                Rep.ClientCleanText();

                Rep.ClientSendText("Bad Records");
                Rep.ClientSendText("");   // new line!
                GetBadRecords( sender, output, j );
                Rep.ClientSendText( "You have" @ j @ "bad records!" );
                Rep.ClientSendText("");   // new line!
                Rep.ClientSendText( class'HUD'.default.GoldColor $ Min( output.Length, 15 ) @ lzRandomPick );
                for( i = 0; i < output.Length && n < 15; ++ i )
                {
                    j = Rand( output.Length - 1 );
                    Rep.ClientSendText( output[j] );
                    output.Remove( j, 1 );
                    -- i;
                    ++ n;
                }
            }
            break;

        case "toggleghost":
            if( !IsAdmin( sender.PlayerReplicationInfo ) )
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "Sorry 'ToggleGhost' is only available to admins!" );
            }
            else if( GhostManager != none )
            {
                RDat.Rec[UsedSlot].TMGhostDisabled = !RDat.Rec[UsedSlot].TMGhostDisabled;
                sender.ClientMessage( Class'HUD'.default.GoldColor $ "Ghost Enabled?:" $ !RDat.Rec[UsedSlot].TMGhostDisabled );
            }
            else
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "There's no ghost to toggle!" );
            }
            break;

        case "race":
            if( !bSoloMap || bGroupMap )
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "Racing is only available on solo maps!" );
                break;
            }

            if( params.Length != 1 )
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "Please specify a playername!" );
                break;
            }
            Rep = GetRep( sender );
            S = Caps( params[0] );
            if( S == "" )
            {
                sender.ClientMessage( Class'HUD'.default.GoldColor $ "You are no longer racing anyone!" );
                for( i = 0; i < Racers.Length; ++ i )
                {
                    if( Racers[i].Stalker == sender )
                    {
                        Racers.Remove( i, 1 );
                        break;
                    }
                }
                break;
            }

            for( C = Level.ControllerList; C != None; C = C.NextController )
            {
                if( PlayerController(C) != None && C.PlayerReplicationInfo != None )
                {
                    if( InStr( Caps( C.PlayerReplicationInfo.PlayerName ), S )  != -1 )
                    {
                        if( sender == C )
                        {
                            sender.ClientMessage( Class'HUD'.default.RedColor $ "Sorry you cannot race with yourself!" );
                            break;
                        }

                        for( i = 0; i < Racers.Length; ++ i )
                        {
                            if( Racers[i].Leader == sender && Racers[i].Stalker == C )
                            {
                                sender.ClientMessage( Class'HUD'.default.RedColor $ "The player you want to race with is already racing with you!" );
                                return true;
                            }
                        }

                        for( i = 0; i < Racers.Length; ++ i )
                        {
                            if( Racers[i].Stalker == sender )
                            {
                                Racers.Remove( i, 1 );
                                break;
                            }
                        }

                        j = Racers.Length;
                        Racers.Length = j + 1;
                        Racers[j].Leader = C;
                        Racers[j].Stalker = sender;
                        sender.ClientMessage( Class'HUD'.default.GoldColor $ "You are now racing" @ C.GetHumanReadableName() $ "!" );
                        break;
                    }
                }
            }
            break;

        case "ghostfollow": case "ghostfollowid":
            sender.ClientMessage( class'HUD'.default.RedColor $ "GhostFollow is deprecated, please instead use !ghost <rank>" );
            break;

        case "votemapseq":
            Class'BTServer_VotingCommands'.static.VoteMapSeq( sender, int(params[0]) );
            break;

        case "votemap":
            Class'BTServer_VotingCommands'.static.VoteMap( sender, params[0] );
            break;

        case "clientspawn":
            if (CheckPointHandler != none) {
                CheckPointHandler.HandleClientCommand(sender, command);
            }
            break;

        case "setcheckpoint":
        case "setclientspawn": case "createclientspawn": case "makeclientspawn":
            if (CheckPointHandler != none) {
                CheckPointHandler.HandleClientCommand(sender, "setcheckpoint");
            }
            break;

        case "clearcheckpoint":
        case "deleteclientspawn": case "removeclientspawn": case "killclientspawn":
            if (CheckPointHandler != none) {
                CheckPointHandler.HandleClientCommand(sender, "clearcheckpoint");
            }
            break;

        case "settitle":
            SendErrorMessage( sender, "Deprecated; You can set a title from the Accolades menu!" );
            break;

            Rep = GetRep( sender );
            if( Rep == none )
                break;

            for( i = 0; i < params.Length; ++ i )
            {
                if( s != "" )
                {
                    s $= " ";
                }
                s $= params[i];
            }

            if( s == "" )
            {
                SendErrorMessage( sender, "Please specify a title!" );
                break;
            }

            if( !Rep.bIsPremiumMember )
            {
                i = AchievementsManager.FindAchievementByTitle( s );
                if( i == -1 )
                {
                    SendErrorMessage( sender, "As a non-premium player you may only use titles from earned accolades!" );
                    break;
                }

                if( !PDat.HasCompletedAchievement( self, Rep.PlayerIndex, i ) )
                {
                    SendErrorMessage( sender, "Sorry, you cannot use an accolade title that you have not earned yet!" );
                    break;
                }
                s = AchievementsManager.Achievements[i].Title;  // Sync caps
            }

            // Clip to a max length of 30 chars.
            if( Len( s ) > 30 )
            {
                s = Left( s, 30 );
                break;
            }

            PDat.Player[Rep.PlayerIndex].Title = s;
            PDatManager.MarkDirty();

            RefreshPersonalTitle(Rep);
            SendSucceedMessage( sender, "Changed your title to" @ s );
            break;

        case "settrailercolor":
            Rep = GetRep( sender );
            if( Rep == none )
                break;

            if( !PDat.HasItem( Rep.PlayerIndex, "Trailer" ) )
            {
                SendErrorMessage( sender, "Sorry you cannot change your Trailer color because you have not yet bought a Trailer!" );
                break;
            }

            if( params.Length == 0 )
            {
                SendErrorMessage( sender, "Please specify the colors for each slot, for example: \"255 255 255 128 128 128\"; which is \"Red(0) Green(0) Blue(0) Red(1) Green(1) Blue(1)\"" );
                break;
            }

            PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings.TrailerColor[0].R = byte(Min( int(params[0])+1, 255 ));
            if( params.Length > 1 )
                PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings.TrailerColor[0].G = byte(Min( int(params[1])+1, 255 ));
            if( params.Length > 2 )
                PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings.TrailerColor[0].B = byte(Min( int(params[2])+1, 255 ));
            if( params.Length > 3 )
                PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings.TrailerColor[1].R = byte(Min( int(params[3])+1, 255 ));
            if( params.Length > 4 )
                PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings.TrailerColor[1].G = byte(Min( int(params[4])+1, 255 ));
            if( params.Length > 5 )
                PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings.TrailerColor[1].B = byte(Min( int(params[5])+1, 255 ));

            for( i = 0; i < Trailers.Length; ++ i )
            {
                if( Trailers[i].PlayerIndex == Rep.PlayerIndex )
                {
                    if( Trailers[i].Info != none )
                    {
                        Trailers[i].Info.Destroy();
                        Trailers[i].Info = Spawn( TrailerInfoClass, Sender );
                        Trailers[i].Info.TrailerClass = RankTrailerClass;
                        Trailers[i].Info.RankSkin = PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings;

                        if( Sender.Pawn != none )
                        {
                            for( j = 0; j < Sender.Pawn.Attached.Length; ++ j )
                            {
                                if( Sender.Pawn.Attached[j] == none || Sender.Pawn.Attached[j].class != RankTrailerClass )
                                    continue;

                                Sender.Pawn.Attached[i].Destroy();
                                Sender.Pawn.Attached.Remove( j, 1 );
                                -- j;
                            }

                            Trailers[i].Info.Pawn = Sender.Pawn;
                        }
                    }
                    break;
                }
            }
            break;

        case "settrailertexture":
            Rep = GetRep( sender );
            if( Rep == none )
                break;

            if( !PDat.HasItem( Rep.PlayerIndex, "Trailer" ) )
            {
                SendErrorMessage( sender, "Sorry you cannot change your Trailer texture because you have not yet bought a Trailer!" );
                break;
            }

            if( !PDat.HasCurrencyPoints( Rep.PlayerIndex, 1 ) )
            {
                SendErrorMessage( sender, "You do not have enough Liandri Credits to change your Trailer texture." );
                break;
            }

            if( params.Length == 0 || params[0] == "" )
            {
                SendErrorMessage( sender, "Please specify a TrailerTexture reference for example: Package.Group.Name" );
                break;
            }

            if( PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings.TrailerTexture != params[0] )
            {
                PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings.TrailerTexture = params[0];
                PDat.SpendCurrencyPoints( self, Rep.PlayerIndex, 1 );

                for( i = 0; i < Trailers.Length; ++ i )
                {
                    if( Trailers[i].PlayerIndex == Rep.PlayerIndex )
                    {
                        if( Trailers[i].Info != none )
                        {
                            Trailers[i].Info.Destroy();
                            Trailers[i].Info = Spawn( TrailerInfoClass, Sender );
                            Trailers[i].Info.TrailerClass = RankTrailerClass;
                            Trailers[i].Info.RankSkin = PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings;

                            if( Sender.Pawn != none )
                            {
                                for( j = 0; j < Sender.Pawn.Attached.Length; ++ j )
                                {
                                    if( Sender.Pawn.Attached[j] == none || Sender.Pawn.Attached[j].Class != RankTrailerClass )
                                        continue;

                                    Sender.Pawn.Attached[j].Destroy();
                                    Sender.Pawn.Attached.Remove( j, 1 );
                                    -- j;
                                }

                                Trailers[i].Info.Pawn = Sender.Pawn;
                            }
                        }
                        break;
                    }
                }
            }
            break;

        case "giveitem":
            if( !IsAdmin( sender.PlayerReplicationInfo ) )
            {
                SendErrorMessage( sender, "Sorry only admins can give items!" );
                break;
            }

            if( params.Length < 2 )
            {
                SendErrorMessage( sender, "Please specify two parameters. <PlayerName> <ItemID>" );
                break;
            }

            s = Locs( params[1] );
            i = Store.FindItemByID(s);
            if (i >= 0 && Store.Items[i].Access == Vaulted) {
                SendErrorMessage(sender, "Vaulted items can no longer be granted.");
                break;
            }
            if( i != -1 )
            {
                for( C = Level.ControllerList; C != none; C = C.NextController )
                {
                    if( PlayerController(C) != none && C.PlayerReplicationInfo != none && C.PlayerReplicationInfo.PlayerName ~= params[0] )
                    {
                        Rep = GetRep( C );
                        if( Rep == none )
                        {
                            break;
                        }

                        if( s == "trailer" )
                        {
                            PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings.TrailerTexture = "None";
                            PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings.TrailerColor[0] = class'HUD'.default.WhiteColor;
                            PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings.TrailerColor[1] = class'HUD'.default.WhiteColor;
                        }

                        PDatManager.GiveItem( Rep, Store.Items[i].ID );
                        SendSucceedMessage( sender, "Gave item" @ Store.Items[i].Name @ "to" @ C.PlayerReplicationInfo.PlayerName );
                        SendSucceedMessage( PlayerController(C), "You received item" @ Store.Items[i].Name @ "from" @ sender.PlayerReplicationInfo.PlayerName );
                        break;
                    }
                }

                if( Rep == none )
                {
                    SendErrorMessage( sender, "Couldn't find a player with name:" @ params[0] );
                }
                break;
            }
            else
            {
                SendErrorMessage( sender, "Sorry" @ s @ "does not exist!" );
                break;
            }
            break;

        case "removeitem": case "deleteitem":
            if( !IsAdmin( sender.PlayerReplicationInfo ) )
            {
                SendErrorMessage( sender, "Sorry only admins can remove items!" );
                break;
            }

            if( params.Length < 2 )
            {
                SendErrorMessage( sender, "Please specify two parameters. <PlayerName> <ItemID>" );
                break;
            }

            s = Locs( params[1] );
            i = Store.FindItemByID(s);
            if( i != -1 )
            {
                for( C = Level.ControllerList; C != none; C = C.NextController )
                {
                    if( PlayerController(C) != none && C.PlayerReplicationInfo != none && C.PlayerReplicationInfo.PlayerName ~= params[0] )
                    {
                        Rep = GetRep( C );
                        if( Rep == none )
                        {
                            break;
                        }

                        if( PDat.HasItem(Rep.PlayerIndex, Store.Items[i].ID) )
                        {
                            PDatManager.RemoveItem( Rep, Store.Items[i].ID );
                            SendSucceedMessage( sender, "Removed item" @ Store.Items[i].Name @ "from" @ C.PlayerReplicationInfo.PlayerName );
                            SendSucceedMessage( PlayerController(C), sender.PlayerReplicationInfo.PlayerName @ "removed your item" @ Store.Items[i].Name );
                        }
                        else
                        {
                            SendErrorMessage( sender, "Sorry the player has no item of id:" @ s );
                        }
                        break;
                    }
                }

                if( Rep == none )
                {
                    SendErrorMessage( sender, "Couldn't find a player with name:" @ params[0] );
                }
                break;
            }
            else
            {
                SendErrorMessage( sender, "Sorry" @ s @ "does not exist!" );
                break;
            }
            break;

        case "buy": case "buyitem":
            Rep = GetRep( sender );
            if( Rep == none )
                break;

            s = Locs( params[0] );
            i = Store.FindItemByID(s);
            if( i != -1 )
            {
                if( !Store.CanBuyItem( sender, Rep, i, s ) )
                {
                    SendErrorMessage( sender, s );
                    break;
                }

                if( s == "trailer" )
                {
                    PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings.TrailerTexture = "None";
                    PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings.TrailerColor[0] = class'HUD'.default.WhiteColor;
                    PDat.Player[Rep.PlayerIndex].Inventory.TrailerSettings.TrailerColor[1] = class'HUD'.default.WhiteColor;
                }

                NotifyItemBought( Rep.PlayerIndex );
                PDatManager.GiveItem( Rep, Store.Items[i].ID );
                if( Store.Items[i].Access >= Free || Store.Items[i].Cost <= 0 )
                {
                    break;
                }

                // Don't use IsAdmin here, we want the currency system working offline as well!
                if( !sender.PlayerReplicationInfo.bAdmin )
                {
                    PDat.SpendCurrencyPoints( self, Rep.PlayerIndex, Store.Items[i].Cost );

                    NotifyPlayers( sender,
                              sender.GetHumanReadableName() @ Class'HUD'.default.GoldColor $ "has bought" @ Store.Items[i].Name @ "for" @ Store.Items[i].Cost @ "LC",
                              Class'HUD'.default.GoldColor $ "You bought" @ Store.Items[i].Name @ "for" @ Store.Items[i].Cost @ "LC"
                              );
                }
            }
            else
            {
                SendErrorMessage( sender, "Sorry" @ s @ "does not exist!" );
                break;
            }
            break;

        case "sell": case "sellitem":
            Rep = GetRep( sender );
            if( Rep == none )
                break;

            s = Locs( params[0] );
            i = Store.FindItemByID(s);
            if( i != -1 )
            {
                if( PDat.HasItem(Rep.PlayerIndex, Store.Items[i].ID) )
                {
                    if (Store.Items[i].Access == Vaulted) {
                        SendErrorMessage(sender, "Vaulted items can only be destroyed.");
                        break;
                    }
                    if( Store.Items[i].Access >= Free && !IsAdmin( sender.PlayerReplicationInfo ) )
                    {
                        SendErrorMessage( sender, "Sorry you cannot sell items that have no price." );
                        break;
                    }

                    if( Store.Items[i].bPassive )
                    {
                        SendErrorMessage( sender, "Sorry you cannot sell items that are passive." );
                        break;
                    }

                    PDatManager.RemoveItem( Rep, Store.Items[i].ID );
                    if( Store.Items[i].Access == Buy && Store.Items[i].Cost > 0 )
                    {
                        PDat.GiveCurrencyPoints( self, Rep.PlayerIndex, Store.GetResalePrice( i ), true );
                    }
                }
                else
                {
                    SendErrorMessage( sender, "You cannot sell an item that you do not have." );
                    break;
                }
            }
            else
            {
                SendErrorMessage( sender, "Sorry" @ s @ "does not exist!" );
                break;
            }
            break;

        case "destroyitem":
            Rep = GetRep( sender );
            if( Rep == none )
                break;

            s = Locs( params[0] );
            i = Store.FindItemByID(s);
            if( i != -1 )
            {
                if( PDat.HasItem(Rep.PlayerIndex, Store.Items[i].ID) )
                {
                    if( Store.Items[i].bPassive && Store.Items[i].Access != Vaulted )
                    {
                        SendErrorMessage( sender, "Sorry, passive items are indestructable!" );
                        break;
                    }
                }
                else
                {
                    break;
                }
            }
            if (i >= 0) {
                s = Store.Items[i].ID;
            }
            PDatManager.RemoveItem( Rep, s );
            break;

        case "toggleitem":
            Rep = GetRep(sender);
            if (Rep != none && params.Length > 0) {
                PDatManager.ToggleItem(Rep, params[0]);
            }
            break;

        case "exchangetrophies":
            Rep = GetRep( sender );
            if( Rep == none )
                break;

            if( params.Length != 1 )
            {
                SendErrorMessage( sender, "Please input the amount of trophies you want to exchange!" );
                break;
            }

            i = PDat.Player[Rep.PlayerIndex].Trophies.Length;
            if( params[0] ~= "All" )
            {
                params[0] = string(i);
            }

            params[0] = string(Min( int(params[0]), MaxExchangeableTrophies ));
            if( int(params[0]) > i )
            {
                SendErrorMessage( sender, "You don't have that many trophies!" );
                break;
            }

            if( int(params[0]) <= 0 )
            {
                SendErrorMessage( sender, "Please input an higher amount than 0!" );
                break;
            }

            if( int(params[0]) < MinExchangeableTrophies )
            {
                SendErrorMessage( sender, "You need at least" @ MinExchangeableTrophies @ "trophies before you can exchange them for Liandri Credits." );
                break;
            }

            j = 5 ** (float(int(params[0]))/(float(MinExchangeableTrophies)/2f));
            PDat.GiveCurrencyPoints( self, Rep.PlayerIndex, j, true );
            PDat.Player[Rep.PlayerIndex].Trophies.Remove( 0, int(params[0]) );
            PDat.Player[Rep.PlayerIndex].TrophiesExchanged += int(params[0]);
            Rep.ClientInvalidateAchievementSummary();
            Rep.InvalidateTrialBriefing();
            InternalOnRequestCompetitorStats(Rep);

            NotifyPlayers( sender,
              sender.GetHumanReadableName() @ class'HUD'.default.GoldColor $ "Exchanged" @ int(params[0]) @ "trophies for" @ j @ "Liandri Credits!",
              class'HUD'.default.GoldColor $ "You exchanged" @ int(params[0]) @ "trophies for" @ j @ "Liandri Credits!"
              );
            break;

        case "tradecurrency":
            Rep = GetRep( sender );
            if (Rep == none) {
                break;
            }
            if (params.Length < 2) {
                SendErrorMessage(sender, "Specify a player name and an amount of Liandri Credits.");
                break;
            }
            creditAmount = int(params[params.Length - 1]);
            if (creditAmount <= 0) {
                SendErrorMessage(sender, "You cannot transfer less than 1 Liandri Credit.");
                break;
            }
            if (!PDat.HasCurrencyPoints(Rep.PlayerIndex, creditAmount)) {
                SendErrorMessage(sender, "You do not have that many Liandri Credits.");
                break;
            }

            recipientName = params[0];
            for (i = 1; i < params.Length - 1; ++i) {
                recipientName @= params[i];
            }
            recipientName = Caps(Level.Game.StripColor(recipientName));
            if (recipientName == "") {
                SendErrorMessage(sender, "Specify a player name.");
                break;
            }
            creditRecipient = none;
            matchingPlayers = 0;
            bExactCreditMatch = false;
            for (C = Level.ControllerList; C != none; C = C.NextController) {
                if (PlayerController(C) == none || C.PlayerReplicationInfo == none) {
                    continue;
                }
                candidateName = Caps(Level.Game.StripColor(C.PlayerReplicationInfo.PlayerName));
                if (candidateName == recipientName) {
                    creditRecipient = PlayerController(C);
                    if (!bExactCreditMatch) {
                        matchingPlayers = 0;
                    }
                    bExactCreditMatch = true;
                    ++matchingPlayers;
                } else if (!bExactCreditMatch && InStr(candidateName, recipientName) != -1) {
                    creditRecipient = PlayerController(C);
                    ++matchingPlayers;
                }
            }
            if (matchingPlayers != 1) {
                SendErrorMessage(sender, Eval(matchingPlayers == 0,
                    "Player not found.", "Multiple players match. Enter the full player name."));
                break;
            }
            if (creditRecipient == sender) {
                SendErrorMessage(sender, "Choose another player to receive the credits.");
                break;
            }
            recipientRep = GetRep(creditRecipient);
            if (recipientRep == none) {
                SendErrorMessage(sender, "The recipient's account is not ready.");
                break;
            }
            PDat.SpendCurrencyPoints(self, Rep.PlayerIndex, creditAmount);
            PDat.GiveCurrencyPoints(self, recipientRep.PlayerIndex, creditAmount*0.80, true);
            SendSucceedMessage(sender, "You transferred" @ int(creditAmount*0.80)
                @ "Liandri Credits to" @ creditRecipient.GetHumanReadableName() $ ". A 20% fee applies.");
            SendSucceedMessage(creditRecipient, sender.GetHumanReadableName() @ "transferred"
                @ int(creditAmount*0.80) @ "Liandri Credits to you!");
            break;

        case "activatekey":
            if( params.Length == 0 || params[0] == "" )
            {
                SendKeyActivationFeedback( sender, "Enter a valid key to continue." );
            }
            else
            {
                ActivateKey( sender, params[0] );
            }
            break;

        default:
            return (CurMode != None && CurMode.ClientExecuted( sender, command, params ));
            break;
    }
    return true;
}

final function ActivateKey( PlayerController sender, string serial )
{
    local BTActivateKey keyHandler;

    keyHandler = Spawn( class'BTActivateKey', self );
    keyHandler.Requester = sender;
    keyHandler.VerifySerial( serial );

    SendSucceedMessage( keyHandler.Requester, "Verifying key" @ serial );
}

final function KeyActivationFailed( PlayerController requester )
{
    SendKeyActivationFeedback( requester, "Could not reach the key service. Please try again later." );
}

private final function SendKeyActivationFeedback( PlayerController requester, string message )
{
    local BTClient_ClientReplication Rep;

    if( requester == none )
    {
        return;
    }

    Rep = GetRep( requester );
    if( Rep != none )
    {
        Rep.ClientShowKeyActivationFeedback( message );
    }
    else
    {
        requester.ClientMessage( message );
    }
}

final function KeyVerified( BTActivateKey handler )
{
    local BTClient_ClientReplication Rep;
    local int itemStoreSlot;

    if( !handler.Serial.Valid )
    {
        SendKeyActivationFeedback( handler.Requester, "Invalid key." );
        handler.Destroy();
        return;
    }

    if( handler.Serial.bConsumed )
    {
        SendKeyActivationFeedback( handler.Requester, "This key has already been used." );
        handler.Destroy();
        return;
    }

    Rep = GetRep( handler.Requester );
    if( Rep == none )
    {
        SendKeyActivationFeedback( handler.Requester, "Could not load your player data. Key activation was cancelled." );
        handler.Destroy();
        return;
    }

    // Let's make sure that we don't consume keys that might be useless for the requester.
    switch( handler.Serial.Type )
    {
        // Key was generated for the purpose of giving items!
        case "item":
            itemStoreSlot = Store.FindItemByID(handler.Serial.Code);
            if( itemStoreSlot == -1 || Store.Items[itemStoreSlot].Access == Vaulted )
            {
                SendKeyActivationFeedback( handler.Requester, "This key's reward is not available on this server." );
                handler.Destroy();
                break;
            }

            if( PDat.HasItem(Rep.PlayerIndex, Store.Items[itemStoreSlot].ID) )
            {
                SendKeyActivationFeedback( handler.Requester, "You already own this key's reward." );
                handler.Destroy();
                break;
            }
            // All seems fine, let's use the key(We don't want to consume a key that might fail to be rewarded).
            handler.ConsumeSerial();
            break;

        case "prem":
            if( !(handler.Serial.Code ~= "BTStore") )
            {
                SendKeyActivationFeedback( handler.Requester, "This is not a valid premium key." );
                handler.Destroy();
                break;
            }

            if( PDat.Player[Rep.PlayerIndex].bHasPremium )
            {
                SendKeyActivationFeedback( handler.Requester, "Your account already has premium access." );
                handler.Destroy();
                break;
            }
            handler.ConsumeSerial();
            break;

        case "curr":
        case "exp":
            handler.ConsumeSerial();
            break;

        default:
            SendKeyActivationFeedback( handler.Requester, "This key type is not supported." );
            handler.Destroy();
            break;
    }
}

final function KeyConsumed( BTActivateKey handler, string message )
{
    local string failureMessage;

    switch( message )
    {
        // No authentication given
        case "invalid":
            SendKeyActivationFeedback( handler.Requester, "The key could not be authenticated." );
            break;

        // First consumption
        case "success":
            if( ConsumeKey( handler, failureMessage ) )
            {
                SendKeyActivationFeedback( handler.Requester, "Key activated successfully. Your reward has been applied." );
            }
            else
            {
                SendKeyActivationFeedback( handler.Requester, "The key was consumed, but its reward could not be applied:" @ failureMessage );
            }
            break;

        // Already consumed
        case "true":
            SendKeyActivationFeedback( handler.Requester, "This key has already been used." );
            break;

        // Doesn't exist
        case "false":
            SendKeyActivationFeedback( handler.Requester, "The key could not be activated." );
            break;

        default:
            SendKeyActivationFeedback( handler.Requester, "The key service returned an unexpected response." );
            break;
    }
    handler.Destroy();
}

private final function bool ConsumeKey( BTActivateKey handler, out string failureMessage )
{
    local BTClient_ClientReplication Rep;
    local int itemStoreSlot;

    Rep = GetRep( handler.Requester );
    if( Rep == none )
    {
        failureMessage = "Player data could not be loaded.";
        return false;
    }

    switch( handler.Serial.Type )
    {
        // Key was generated for the purpose of giving items!
        case "item":
            itemStoreSlot = Store.FindItemByID(handler.Serial.Code);
            if( itemStoreSlot == -1 || Store.Items[itemStoreSlot].Access == Vaulted )
            {
                failureMessage = "The reward is not available on this server.";
                return false;
            }

            if( PDat.HasItem(Rep.PlayerIndex, Store.Items[itemStoreSlot].ID) )
            {
                failureMessage = "You already own this reward.";
                return false;
            }
            PDatManager.GiveItem(Rep, Store.Items[itemStoreSlot].ID);
            PDatManager.MarkDirty();
            break;

        case "curr":
            PDat.GiveCurrencyPoints( self, Rep.PlayerIndex, int(handler.Serial.Code), true );
            PDatManager.MarkDirty();
            break;

        case "exp":
            PDat.AddExperience( self, Rep.PlayerIndex, int(handler.Serial.Code) );
            PDatManager.MarkDirty();
            break;

        case "prem":
            PDat.Player[Rep.PlayerIndex].bHasPremium = true;
            PDatManager.MarkDirty();

            Rep.bIsPremiumMember = true;
            break;

        default:
            failureMessage = "This key type is not supported.";
            return false;
    }

    return true;
}

// One-off repair for Zaitek. Check the 2019 backup fingerprint without embedding the GUID.
final function string RestoreZaitekGuid()
{
    local int i, fingerprint, ownerIndex;
    local string original, stored;

    if (PDat == none || PDatManager == none || PDat.Player.Length < 2321)
        return "Player 2321 not found.";
    stored = PDat.Player[2320].PLID;
    original = Left(stored, 32);
    for (i = 0; i < Len(original); ++i)
        fingerprint = (31 * fingerprint + Asc(Caps(Mid(original, i, 1)))) & 0x7FFFFFFF;
    if (fingerprint != 622365697 || !class'BTDiscordAuth'.static.IsHex(original, 32))
        return "Player 2321 does not match the Zaitek backup.";
    if (stored == original)
        return "Player 2321 already has the original GUID.";
    if (stored != (original $ "_test"))
        return "Player 2321 does not have the expected _test suffix.";
    if (RecordSync != none && RecordSync.bRunning)
        return "Stop the record sync before restoring the GUID.";
    ownerIndex = FindPlayerIndex(original);
    if (ownerIndex >= 0)
        return "Original GUID already belongs to player" @ (ownerIndex + 1);

    PDat.Player[2320].PLID = original;
    PDatManager.MarkDirty();
    if (!SavePlayers())
    {
        PDat.Player[2320].PLID = stored;
        return "Could not save player data. GUID change reverted.";
    }
    Log("Restored original GUID for player 2321 (Zaitek).", 'BTRecordSync');
    return "Restored player 2321. Run mutate BTRecordSync start to retry incomplete boards.";
}

final private function bool AdminExecuted( PlayerController sender, string command, optional array<string> params )
{
    local BTClient_ClientReplication Rep;
    local int i, j;
    local string s;
    local Controller C;

    switch( command )
    {
        case "restorezaitekguid":
            sender.ClientMessage(RestoreZaitekGuid());
            break;

        case "debugobjects":
            DebugObjects();
            break;

        case "debugmotd":
            for( C = Level.ControllerList; C != none; C = C.NextController )
            {
                if( PlayerController(C) != none && C.PlayerReplicationInfo != none && c.bIsPlayer )
                {
                    Rep = GetRep( C );
                    if( Rep != none )
                    {
                        Rep.ClientCleanText();
                        SendEventDescription( Rep );
                    }
                }
            }
            break;

        case "debugitemdrop":
            j = Max( int(params[0]), 1 );
            for( i = 0; i < j; ++ i )
            {
                BTServer_TrialMode(CurMode).PerformItemDrop( sender, 0.0 );
            }
            break;

        case "debuglevelmsg":
            BroadcastDebugLevelMessage(sender, params[1], byte(params[0]));
            break;

        case "debugunlockmsg":
            Level.Game.BroadcastLocalized( sender, class'BTLevelUnlockedMessage', 0, none, sender.PlayerReplicationInfo, MRI.BaseLevel );
            break;

        case "debugrecord":
            Rep = GetRep( sender );
            Rep.SetRunTimerStart(Level.TimeSeconds - float(params[0]));
            Trigger( AssaultGame.CurrentObjective, sender.Pawn );
            break;

        case "debugiptocountry":
            Rep = GetRep( sender );
            if (params.Length > 0)
            {
                s = params[0];
            }
            else
            {
                s = sender.GetPlayerNetworkAddress();
            }
            s = class'BTUtils'.static.ParseIp( s );
            bDebugIpToCountry = true;
            QueryPlayerCountry( Rep.PlayerIndex, s );
            break;

        case "btcommands":
            sender.ClientMessage( Class'HUD'.Default.RedColor $ "List of all admin commands of" @ Name );
            for( i = 0; i < Commands.Length; ++ i )
            {
                sender.ClientMessage( Class'HUD'.Default.RedColor $ Commands[i].Cmd $ Class'HUD'.Default.WhiteColor $ " -" @ Commands[i].Help );
                for( j = 0; j < Commands[i].Params.Length; ++ j )
                {
                    sender.ClientMessage( #0x888800FF $ "Param " $ Class'HUD'.Default.WhiteColor $ Commands[i].Params[j] );
                }
            }
            break;

        case "updatewebbtimes":
            CreateWebBTimes();
            break;

        case "bt_mergerecordsdata":
            if( params[0] != "" )
            {
                if( MergeRecordsData( params[0] ) )
                    Sender.ClientMessage( Class'HUD'.default.GoldColor $ "Merged" @ params[0] );
            }
            break;

        case "bt_exportrecord":
            if( params[0] != "" )
            {
                if( ExportRecordData( params[0] ) )
                    Sender.ClientMessage( Class'HUD'.default.GoldColor $ "Exported" @ params[0] );
            }
            break;

        case "bt_importrecord":
            if( params[0] != "" )
            {
                if( ImportRecordData( params[0] ) )
                    Sender.ClientMessage( Class'HUD'.default.GoldColor $ "Imported" @ params[0] );
            }
            break;

        case "bt_updatemapprefixes":
            j = 0;
            for (i = 0; i < RDat.Rec.Length; ++i)
                if (Left(RDat.Rec[i].TMN, 3) ~= "AS-" && RenameBoard(i, RDat.ModernName(RDat.Rec[i].TMN)))
                    ++j;
            Sender.ClientMessage("Renamed" @ j @ "maps with verified versions.");
            if (BTServer_VotingHandler(Level.Game.VotingHandler) != none) {
                BTServer_VotingHandler(Level.Game.VotingHandler).InvalidateMapVoteCatalog(true);
            }
            SaveRecords();
            break;

        case "bt_resetitems":
            for( i = 0; i < PDat.Player.Length; ++ i )
            {
                PDat.Player[i].Inventory.BoughtItems.Length = 0;
            }
            Sender.ClientMessage( Class'HUD'.default.GoldColor $ "All players' items have been removed. Restart map to apply." );
            SavePlayers();
            break;


        case "bt_resetachievements":
            for( i = 0; i < PDat.Player.Length; ++ i )
            {
                PDat.Player[i].Achievements.Length = 0;
            }
            Sender.ClientMessage( Class'HUD'.default.GoldColor $ "All players' accolade progress has been reset. Restart map to apply." );
            SavePlayers();
            break;

        case "bt_recalcachievements":
            for( i = 0; i < PDat.Player.Length; ++ i )
            {
                PDat.Player[i].PLAchiev = 0;
                for( j = 0; j < AchievementsManager.Achievements.Length; ++ j )
                {
                    PDat.Player[i].PLAchiev += AchievementsManager.Achievements[j].Points*float(PDat.HasCompletedAchievement( self, i, j ));
                }
            }
            Sender.ClientMessage( Class'HUD'.default.GoldColor $ "All players' Accolade Points have been recalculated. Restart map to apply." );
            SavePlayers();
            break;

        case "bt_resetobjectives":
            for( i = 0; i < PDat.Player.Length; ++ i )
            {
                PDat.Player[i].PLObjectives = 0;
            }
            Sender.ClientMessage( Class'HUD'.default.GoldColor $ "All players' objective stats have been reset. Restart map to apply." );
            SavePlayers();
            break;

        case "bt_resetcurrency":
            for( i = 0; i < PDat.Player.Length; ++ i )
            {
                PDat.Player[i].LevelData.BTPoints = 0;
            }
            Sender.ClientMessage( Class'HUD'.default.GoldColor $ "All players' Liandri Credit balances have been reset. Restart the map to apply." );
            SavePlayers();
            break;

        case "bt_resetexperience":
            for( i = 0; i < PDat.Player.Length; ++ i )
            {
                PDat.Player[i].LevelData.Experience = 0;
            }
            Sender.ClientMessage( Class'HUD'.default.GoldColor $ "All players' experience stats have been reset. Restart map to apply." );
            SavePlayers();
            break;

        case "quickstart":
            if( bQuickStart )
            {
                CurCountdown = 0;
                Level.Game.Broadcast( self, Class'HUD'.default.GoldColor $ "Admin has forced fast quickstart!" );
                //sender.ClientMessage( "Sorry you cannot start a quickstart when quickstart is already active!" );
                break;
            }
            Revoted();
            Level.Game.Broadcast( self, Class'HUD'.default.GoldColor $ "Admin has forced quickstart!" );
            break;

        case "competitivemode":
            if( IsCompetitiveTeamModeActive() )
            {
                break;
            }
            ActivateCompetitiveMode();
            break;

        case "setmaxrankedplayers":
            MaxRankedPlayers = int(params[0]);
            sender.ClientMessage( Class'HUD'.default.GoldColor $ "MaxRankedPlayers:" $ params[0] );
            SaveConfig();
            break;

        case "setghostrecordfps":
            GhostPlaybackFPS = int(params[0]);
            sender.ClientMessage( Class'HUD'.default.GoldColor $ "GhostRecordFPS:" $ params[0] );
            SaveConfig();
            break;

        case "setquickstartlimit":
            BTServer_VotingHandler(Level.Game.VotingHandler).QuickStartLimit = int(params[0]);
            sender.ClientMessage( Class'HUD'.default.GoldColor $ "QuickStartLimit:" $ params[0] );
            SaveConfig();
            break;

        case "seteventdescription":
        case "seteventdesc":
        case "setevent":
        case "setmotd":
            for( i = 0; i < params.Length; ++ i )
            {
                if( s != "" )
                {
                    s $= " ";
                }
                s $= params[i];
            }

            EventDescription = s;
            SaveConfig();

            BuildEventDescription( EventMessages );

            for( C = Level.ControllerList; C != none; C = C.NextController )
            {
                if( PlayerController(C) != none && C.PlayerReplicationInfo != none && c.bIsPlayer )
                {
                    Rep = GetRep( C );
                    if( Rep != none )
                    {
                        Rep.ClientCleanText();
                        SendEventDescription( Rep );
                    }
                }
            }
            break;

        case "giveexp":
        case "giveexperience":
            Rep = GetRep( sender );
            if( params.Length == 0 )
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "Please specify a playername!" );
                break;
            }

            if( params.Length < 2 || (params.Length > 1 && int(params[1]) == 0) )
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "Please specify the amount of experience!" );
                break;
            }

            S = Caps( params[0] );
            for( C = Level.ControllerList; C != None; C = C.NextController )
            {
                if( PlayerController(C) != None && C.PlayerReplicationInfo != None )
                {
                    if( InStr( Caps( C.PlayerReplicationInfo.PlayerName ), S )  != -1 )
                    {
                        sender.ClientMessage( Class'HUD'.default.GoldColor $ "You gave" @ PlayerController(C).GetHumanReadableName() @ params[1] @ "experience!" );

                        if( int(params[1]) > 0 )
                        {
                            PDat.AddExperience( self, GetRep( PlayerController(C) ).PlayerIndex, int(params[1]) );
                        }
                        else if( int(params[1]) < 0 )
                        {
                            PDat.RemoveExperience( self, GetRep( PlayerController(C) ).PlayerIndex, -int(params[1]) );
                        }

                        if( PlayerController(C) != sender )
                        {
                            PlayerController(C).ClientMessage( Class'HUD'.default.GoldColor $ sender.GetHumanReadableName() @ "gave you" @ params[1] @ "experience!" );
                        }
                        break;
                    }
                }
            }
            break;

        case "givecur":
        case "givecurrency":
            Rep = GetRep( sender );
            if( params.Length == 0 )
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "Please specify a playername!" );
                break;
            }

            if( params.Length < 2 || (params.Length > 1 && int(params[1]) == 0) )
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "Please specify the amount of Liandri Credits!" );
                break;
            }

            S = Caps( params[0] );
            for( C = Level.ControllerList; C != None; C = C.NextController )
            {
                if( PlayerController(C) != None && C.PlayerReplicationInfo != None )
                {
                    if( InStr( Caps( C.PlayerReplicationInfo.PlayerName ), S )  != -1 )
                    {
                        sender.ClientMessage( Class'HUD'.default.GoldColor $ "You gave" @ PlayerController(C).GetHumanReadableName() @ params[1] @ "Liandri Credits!" );

                        if( int(params[1]) > 0 )
                        {
                            PDat.GiveCurrencyPoints( self, GetRep( PlayerController(C) ).PlayerIndex, int(params[1]), true );
                        }
                        else if( int(params[1]) < 0 )
                        {
                            PDat.SpendCurrencyPoints( self, GetRep( PlayerController(C) ).PlayerIndex, -int(params[1]) );
                        }

                        if( PlayerController(C) != sender )
                        {
                            PlayerController(C).ClientMessage( Class'HUD'.default.GoldColor $ sender.GetHumanReadableName() @ "gave you" @ params[1] @ "Liandri Credits!" );
                        }
                        break;
                    }
                }
            }
            break;

        case "bt_completeachievement":
            if( params.Length == 1 )
            {
                Rep = GetRep( sender );
                if( Rep != None )
                {
                    for( i = 0; i < AchievementsManager.Achievements.Length; ++ i )
                    {
                        if( string(AchievementsManager.Achievements[i].ID) ~= params[0] )
                        {
                            PDatManager.ProgressAchievementByID( Rep.PlayerIndex, AchievementsManager.Achievements[i].ID );
                        }
                    }
                }
            }
            break;

        case "bt_resetachievements":
            if( params.Length == 1 )
            {
                if( params[0] ~= "all" )
                {
                    for( i = 0; i < PDat.Player.Length; ++ i )
                    {
                        PDat.Player[i].Achievements.Length = 0;
                    }
                }
                else
                {
                    for( i = 0; i < PDat.Player.Length; ++ i )
                    {
                        if( PDat.FindAchievementStatusByIDSTRING( i, params[0] ) != -1 )
                        {
                            PDat.Player[i].Achievements.Remove( PDat.FindAchievementStatusByIDSTRING( i, params[0] ), 1 );
                        }
                    }
                }
                foreach DynamicActors(class'BTClient_ClientReplication', Rep) {
                    if (BTClient_GhostReplication(Rep) == none) {
                        Rep.bHasPersonalTitles = SendPersonalTitles(Rep);
                        Rep.ClientInvalidatePersonalTitles();
                        Rep.ClientInvalidateAchievementSummary();
                    }
                }
                SaveAll();
            }
            else
            {
                Rep = GetRep( sender );
                if( Rep != None )
                {
                    PDat.DeleteAchievementsStatus( Rep.PlayerIndex );
                    PDatManager.MarkDirty();

                    Rep.bHasPersonalTitles = false;
                    Rep.ClientInvalidatePersonalTitles();
                    Rep.ClientInvalidateAchievementSummary();
                    Rep.ClientCleanText();
                    Rep.ClientSendText( "Your accolade progress has been reset!" );
                }
            }
            break;

        case "givepremium":
            if( params.Length == 0 )
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "Please specify a playername!" );
                break;
            }

            S = Caps( params[0] );
            for( C = Level.ControllerList; C != None; C = C.NextController )
            {
                if( PlayerController(C) != None && C.PlayerReplicationInfo != None )
                {
                    if( InStr( Caps( C.PlayerReplicationInfo.PlayerName ), S )  != -1 )
                    {
                        sender.ClientMessage( Class'HUD'.default.GreenColor $ "You gave"
                            @ PlayerController(C).GetHumanReadableName() $" premium!" );

                        Rep = GetRep( PlayerController(C) );

                        PDat.Player[Rep.PlayerIndex].bHasPremium = true;
                        PDatManager.MarkDirty();

                        Rep.bIsPremiumMember = true;

                        if( PlayerController(C) != sender )
                        {
                            PlayerController(C).ClientMessage( Class'HUD'.default.RedColor $ sender.GetHumanReadableName() @ "gave you premium membership!" );
                        }
                        break;
                    }
                }
            }
            break;

        case "removepremium":
            if( params.Length == 0 )
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "Please specify a playername!" );
                break;
            }

            S = Caps( params[0] );
            for( C = Level.ControllerList; C != None; C = C.NextController )
            {
                if( PlayerController(C) != None && C.PlayerReplicationInfo != None )
                {
                    if( InStr( Caps( C.PlayerReplicationInfo.PlayerName ), S )  != -1 )
                    {
                        sender.ClientMessage( Class'HUD'.default.GreenColor $ "You removed"
                            @ PlayerController(C).GetHumanReadableName() $"'s premium membership!" );

                        Rep = GetRep( PlayerController(C) );
                        PDat.Player[Rep.PlayerIndex].bHasPremium = false;
                        PDatManager.MarkDirty();

                        Rep.bIsPremiumMember = false;

                        if( PlayerController(C) != sender )
                        {
                            PlayerController(C).ClientMessage( Class'HUD'.default.RedColor $ sender.GetHumanReadableName() @ "removed your premium membership!" );
                        }
                        break;
                    }
                }
            }
            break;

        default:
            return (CurMode != None && CurMode.AdminExecuted( sender, command, params ));
            break;
    }
    return true;
}

final function bool HasSharedRecords(int mapIndex)
{
    local int i;
    for (i = 0; i < RDat.Rec[mapIndex].PSRL.Length; ++i)
        if (RDat.Rec[mapIndex].PSRL[i].ForeignServerId != 0)
            return true;
    return false;
}

// Note: Deletes all data belonging to @mapIndex, including its ghosts.
private function ReportDeletionSave(PlayerController sender)
{
    if (RDatManager.FlushRecords(false))
        sender.ClientMessage("Deletion saved locally.");
    else
        sender.ClientMessage("Deletion pending local save. Retrying in 30 seconds.");
}

final function DeleteRecordBySlot( int mapIndex, optional bool cleanUpOnly )
{
    local BTClient_LevelReplication levelRep;
    local string mapName;
    local bool bPinsChanged;

    if (HasSharedRecords(mapIndex))
        return;
    mapName = RDat.Rec[mapIndex].TMN;
    if (RecordOutbox != none)
        RecordOutbox.QueueDeletion(mapIndex);
    if( Notify != none )
    {
        Notify.NotifyRecordDeleted( mapIndex );
    }

    if( GhostManager != none )
    {
        GhostManager.RetirePlayback(mapName);
    }

    if (cleanUpOnly) {
        return;
    }

    Medals.RemoveMapFromTotals(mapIndex);
    RDat.DeleteMapRecord(mapIndex);
    for (levelRep = MRI.BaseLevel; levelRep != none; levelRep = levelRep.NextLevel) {
        if (levelRep.MapIndex > mapIndex) {
            --levelRep.MapIndex;
        }
    }
    if (Ranks != none) {
        Ranks.BlockRankingsCacheSave();
    }
    RDatManager.MarkDirty();

    bPinsChanged = PDat.RemoveMedalTargetMapId(mapIndex + 1);
    MedalTarget.Rebuild();
    if (UsedSlot > mapIndex) {
        -- UsedSlot;
    }

    if (BTServer_VotingHandler(Level.Game.VotingHandler) != none) {
        BTServer_VotingHandler(Level.Game.VotingHandler).InvalidateMapVoteCatalog(true);
    }

    if (bPinsChanged) {
        PDatManager.MarkDirty();
    }
}

// Note: mapIndex and playerIndex are assumed valid.
final function bool DeletePlayerRecord( int mapIndex, int playerIndex, optional bool fromBackend )
{
    local int recordIndex, rankCacheId;

    recordIndex = RDat.FindRecordByPlayerIndex( mapIndex, playerIndex );
    if( recordIndex == -1 )
    {
        return false;
    }

    if (!fromBackend && RDat.Rec[mapIndex].PSRL[recordIndex].ForeignServerId != 0)
        return false;
    if (!fromBackend && RecordOutbox != none)
        RecordOutbox.QueueDeletion(mapIndex, recordIndex + 1);
    // Note: Notification must be instigated while we still have the record item.
    if( !fromBackend && Notify != none )
    {
        Notify.NotifySoloRecordDeleted( mapIndex, recordIndex );
    }
    PDat.RemoveCachedRecord(playerIndex, mapIndex);
    ++MedalTarget.Revision;
    Medals.RemoveFromTotal(playerIndex, RDat.Rec[mapIndex].PSRL[recordIndex].Flags);
    rankCacheId = RDat.Rec[mapIndex].PSRL[recordIndex].RankCacheId;
    RDat.Rec[mapIndex].PSRL.Remove( recordIndex, 1 );
    if (Ranks != none) {
        Ranks.RecordDeleted(mapIndex, recordIndex, playerIndex, rankCacheId);
    } else {
        RDat.SetPendingRankPoints(mapIndex, true);
    }
    RDat.RankingsDataStamp = "";
    RDatManager.MarkDirty();
    NotifyMapVoteProgressChanged(playerIndex + 1);

    if (GhostManager != none)
        GhostManager.RetirePlayback(RDat.Rec[mapIndex].TMN, playerIndex + 1);

    // Update map's points cache if the deleted record was influencing the map's difficulty rating.
    if( Ranks != none )
    {
        if( recordIndex < Ranks.GetMaxMapRecords() )
        {
            // Update all our clients state of this map's records.
            UpdateLevelReplicationState( mapIndex );
        }
        else
        {
            // Only notify an update to the erased record.
            UpdateLevelReplicationState( mapIndex, recordIndex + 1 );
        }
    } else {
        UpdateLevelReplicationState(mapIndex, recordIndex + 1);
    }
    return true;
}

private function SendTestLevelMessage(PlayerController sender, string command, array<string> params)
{
    local BTClient_ClientReplication rep;
    local BTClient_LevelReplication testLevel;
    local BTLevelCompletionEventInfo.sLevelCompletion completion;

    rep = GetRep(sender);
    if (rep == none || sender.PlayerReplicationInfo == none) {
        sender.ClientMessage("BestTimes is still loading.");
        return;
    }

    testLevel = rep.PlayingLevel;
    if (testLevel == none) {
        testLevel = MRI.MapLevel;
    }
    if (testLevel == none) {
        testLevel = MRI.BaseLevel;
    }
    if (testLevel == none) {
        sender.ClientMessage("No level is available to preview.");
        return;
    }

    if (command == "testlevelunlocked") {
        if (testLevel.LockedLevel != none) {
            testLevel = testLevel.LockedLevel;
        }
        sender.ReceiveLocalizedMessage(class'BTLevelUnlockedMessage', 0,
            sender.PlayerReplicationInfo, sender.PlayerReplicationInfo, testLevel);
        return;
    }

    completion.FinishTime = 25.42;
    if (params.Length > 0) {
        completion.FinishTime = float(params[0]);
        if (completion.FinishTime <= 0.0) {
            sender.ClientMessage("Enter a positive time in seconds, such as 25.42.");
            return;
        }
    }

    completion.LevelName = testLevel.GetLevelName();
    switch (command) {
        case "testrecordset":
            completion.Outcome = LCO_NewRecord;
            completion.Rank = 1;
            completion.Medal = 8;
            completion.TimeDelta = -0.42;
            break;

        case "testpersonalbest":
            completion.Outcome = LCO_PersonalBest;
            completion.Rank = 232;
            completion.RankGain = 11;
            completion.Medal = 6;
            completion.TimeDelta = -0.42;
            break;

        case "testrecordtied":
            completion.Outcome = LCO_RecordTie;
            completion.Rank = 1;
            completion.Medal = 6;
            break;

        case "testrecordmissed":
            completion.TimeDelta = 1.25;
            break;
    }
    BroadcastFinishMessage(sender, completion);
}

final function SetMapTier(int mapIndex, float newTier)
{
    local float oldTier;
    local BTServer_VotingHandler voting;

    if (mapIndex < 0 || mapIndex >= RDat.Rec.Length) {
        return;
    }
    if (RDat.Rec[mapIndex].GroupTierPlusOne > 0)
        return;
    oldTier = RDat.Rec[mapIndex].MapTier;
    if (oldTier == newTier) {
        return;
    }

    RDat.Rec[mapIndex].MapTier = newTier;
    RDatManager.MarkDirty();
    voting = BTServer_VotingHandler(Level.Game.VotingHandler);
    if (voting != none) {
        voting.NotifyMapVoteTierChanged(mapIndex, oldTier);
    }
}

final private function bool DeveloperExecuted( PlayerController sender, string command, optional array<string> params )
{
    local int i, j;
    local float newTier;
    local int medalTier, previousRank, currentRank, progress, required;
    local byte medalMask;
    local string medalName, endMessage;
    local BTClient_ClientReplication rep;
    local BTServer_VotingHandler voting;

    switch( command )
    {
        case "testlevelcompleted":
        case "testlevelunlocked":
        case "testrecordset":
        case "testpersonalbest":
        case "testrecordtied":
        case "testrecordmissed":
            SendTestLevelMessage(sender, command, params);
            break;

        case "testreward":
            rep = GetRep(sender);
            if (rep != none) {
                rep.ClientSendMessage(class'BTClient_RewardLocalMessage',
                    "%PLAYER% has found an item" @ "Trial Reward!", 0, sender.PlayerReplicationInfo);
            }
            break;

        case "testrecordflash":
            rep = GetRep(sender);
            if (rep == none) {
                sender.ClientMessage("Could not find your BestTimes client replication info.");
                break;
            }
            rep.ClientTestRecordRowFlash();
            sender.ClientMessage("Triggered a record-row flash preview for your HUD.");
            break;

        case "testendmsg":
            rep = GetRep(sender);
            if (rep == none) {
                sender.ClientMessage("Could not find your BestTimes client replication info.");
                break;
            }
            endMessage = "Test EndMsg";
            if (params.Length > 0) {
                endMessage = params[0];
                for (i = 1; i < params.Length; ++i) {
                    endMessage = endMessage @ params[i];
                }
            }
            rep.ClientTestEndMsg(endMessage);
            sender.ClientMessage("Displayed a three-second EndMsg preview on your HUD.");
            break;

        case "testmedalearned":
            rep = GetRep(sender);
            if (rep == none) {
                sender.ClientMessage("Could not find your BestTimes client replication info.");
                break;
            }

            medalMask = 0;
            medalName = "";
            if (params.Length == 0) {
                medalMask = byte((1 << 6) - 1);
                medalName = "Gold";
            } else {
                for (i = 0; i < params.Length; ++i) {
                    if (params[i] ~= "sapphire") {
                        medalTier = 1;
                    } else if (params[i] ~= "iron") {
                        medalTier = 2;
                    } else if (params[i] ~= "copper") {
                        medalTier = 3;
                    } else if (params[i] ~= "bronze") {
                        medalTier = 4;
                    } else if (params[i] ~= "silver") {
                        medalTier = 5;
                    } else if (params[i] ~= "gold") {
                        medalTier = 6;
                    } else if (params[i] ~= "architect") {
                        medalMask = byte(medalMask | (1 << 6));
                    } else if (params[i] ~= "star") {
                        medalMask = byte(medalMask | class'BTClient_Resources'.default.MedalStarMask);
                    } else {
                        sender.ClientMessage("Usage: mutate testmedalearned [sapphire, iron, copper, bronze, silver, gold, architect, star] ...");
                        break;
                    }

                    if (params[i] ~= "sapphire" || params[i] ~= "iron" || params[i] ~= "copper"
                        || params[i] ~= "bronze" || params[i] ~= "silver" || params[i] ~= "gold") {
                        medalMask = byte(medalMask | ((1 << medalTier) - 1));
                    }

                    if (medalName != "") {
                        medalName = medalName $ ", ";
                    }
                    medalName = medalName $ params[i];
                }
                if (i < params.Length) {
                    break;
                }
            }

            rep.ClientShowRecordMedals(medalMask, medalMask,
                Medals.GetPlayerMedalTotal(rep.PlayerIndex) + class'BTStaticUtils'.static.CountEarnedRecordMedals(medalMask));
            sender.ClientMessage("Sent a test " $ medalName $ " medal earned event to your client; it displays after one second.");
            break;

        case "testachievementearned":
            rep = GetRep( sender );
            if( rep == none )
            {
                sender.ClientMessage( "Could not find your BestTimes client replication info." );
                break;
            }

            rep.ClientAchievementAccomplished(
                "Test Accolade Earned",
                "ClientBTimesVX.AchievementCategoryTrials",
                5,
                class'HUD'.default.GoldColor
            );
            sender.ClientMessage( "Sent a test accolade earned event to your client." );
            break;

        case "testachievementprogressed":
            rep = GetRep( sender );
            if( rep == none )
            {
                sender.ClientMessage( "Could not find your BestTimes client replication info." );
                break;
            }

            rep.ClientAchievementProgressed(
                "Test Accolade Progress",
                "ClientBTimesVX.AchievementCategoryTrials",
                60,
                100,
                5,
                class'HUD'.default.GoldColor
            );
            sender.ClientMessage( "Sent a test accolade progress event to your client." );
            break;

        case "testrankupdated":
        case "testrankqualification":
            rep = GetRep(sender);
            if (rep == none || Ranks == none) {
                sender.ClientMessage("Ranking previews require an active BestTimes ranking session.");
                break;
            }
            required = Ranks.GetMinPlayerRecords();
            if (command == "testrankupdated") {
                previousRank = 42;
                currentRank = 39;
                if (params.Length == 2) {
                    previousRank = int(params[0]);
                    currentRank = int(params[1]);
                }
                if ((params.Length != 0 && params.Length != 2)
                    || previousRank < 0 || currentRank < 0
                    || (params.Length == 2 && (string(previousRank) != params[0] || string(currentRank) != params[1]))) {
                    sender.ClientMessage("Usage: mutate testrankupdated [previousRank currentRank] (0 means unranked)");
                    break;
                }
            } else {
                progress = 1;
                if (params.Length == 1) {
                    progress = int(params[0]);
                }
                if (params.Length > 1 || progress < 0 || progress >= required
                    || (params.Length == 1 && string(progress) != params[0])) {
                    sender.ClientMessage("Usage: mutate testrankqualification [progress] (0 to " $ (required - 1) $ ")");
                    break;
                }
            }
            if (currentRank > 0 && previousRank > 0) {
                rep.ClientRankingUpdated(previousRank, currentRank, progress, required, 165834, 1275);
            } else {
                rep.ClientRankingUpdated(previousRank, currentRank, progress, required, 165834);
            }
            break;

        case "testtrophyearned":
            rep = GetRep( sender );
            if( rep == none )
            {
                sender.ClientMessage( "Could not find your BestTimes client replication info." );
                break;
            }

            rep.ClientTrophyEarned( "Test Trophy Earned" );
            sender.ClientMessage( "Sent a test trophy earned event to your client." );
            break;

        case "setmaprating":
            newTier = float(params[0]);
            SetMapTier(UsedSlot, newTier);
            sender.ClientMessage(class'HUD'.default.GoldColor $ "Changed map rating to " $ newTier);
            break;

        case "deleterecord": case "resetrecord":
            if( RDat.Rec[UsedSlot].PSRL.Length == 0 )
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "Sorry you cannot delete this record because there is no time set for it yet!" );
                break;
            }

            if (HasSharedRecords(UsedSlot))
            {
                sender.ClientMessage("This board contains shared records. Delete individual local runs instead.");
                break;
            }
            AddHistory( "Record" @ CurrentMapName @ "was deleted by" @ sender.GetHumanReadableName() );
            DeleteRecordBySlot(UsedSlot, true);
            if( MRI.MapLevel != none )
            {
                MRI.MapLevel.NumRecords = 0;
                MRI.MapLevel.TopTime = 0;
                MRI.MapLevel.TopRanks = "";
            }

            // Reset record related data.
            Medals.RemoveMapFromTotals(UsedSlot);
            RDat.SetMedalsInitialized(UsedSlot, false);
            RDat.Rec[UsedSlot].PSRL.Length = 0;
            RDat.RankingsDataStamp = "";
            if (Ranks != none) {
                Ranks.BlockRankingsCacheSave();
            }
            MedalTarget.Rebuild();
            RDat.Rec[UsedSlot].TMGhostDisabled = false;
            RDatManager.MarkDirty();
            NotifyMapVoteProgressChanged();

            UpdateLevelReplicationState( UsedSlot );
            ReportDeletionSave(sender);
            break;

        case "deletetoprecord":
            sender.ClientMessage( class'HUD'.default.RedColor $ "DeleteTopRecord is deprecated, please instead use Erase or DeletePlayerRecord <PlayerId> <MapId>!" );
            break;

        case "eraseplayerrecord":
        case "deleteplayerrecord":
            i = QueryPlayerIndex( params[0] );
            if( i == -1 )
            {
                sender.ClientMessage( class'HUD'.default.RedColor $ "Found no player matching" @ params[0]$"!" );
                break;
            }

            if( params.Length != 2 )
            {
                j = UsedSlot;
            }
            else
            {
                j = QueryMapIndex( params[1] );
            }

            if( j == -1 )
            {
                sender.ClientMessage( class'HUD'.default.RedColor $ "Found no map matching" @ params[1]$"!" );
                break;
            }

            if( RDat.Rec[j].PSRL.Length == 0 )
            {
                sender.ClientMessage( class'HUD'.default.RedColor $ "Sorry there are no records to delete!" );
                break;
            }

            if( DeletePlayerRecord( j, i ) )
            {
                AddHistory( PDat.Player[i].PLName $ "'s record was deleted on map" @ RDat.Rec[j].TMN @ "by admin" @ sender.GetHumanReadableName() );
                ReportDeletionSave(sender);
            }
            else
            {
                sender.ClientMessage( class'HUD'.default.RedColor $ "No locally owned record for" @ PDat.Player[i].PLName );
            }
            break;

        case "renamerecord": case "renamemap": case "moverecord":
            if( params.Length == 0 )
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "Missing <Map Name> and <New Name> parameters!" );
                break;
            }
            else if( params.Length == 1 )
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "Missing <New Name> parameter!" );
                break;
            }

            if( params[0] ~= CurrentMapName )
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "You cannot rename this map because it is being played right now!" );
                break;
            }

            i = RDat.FindRecord(params[0]);
            if (i < 0 || !RenameBoard(i, params[1]))
            {
                sender.ClientMessage("Rename failed. Check source, file MD5, mode and destination name.");
                break;
            }
            SaveRecords();
            voting = BTServer_VotingHandler(Level.Game.VotingHandler);
            if (voting != none) {
                voting.InvalidateMapVoteCatalog(true);
            }
            AddHistory( params[0]@"was renamed to"@params[1]@"by"@Class'HUD'.default.GoldColor$sender.GetHumanReadableName() );
            if( Notify != none )
            {
                Notify.NotifyRecordMoved( params[0], params[1] );
            }
            sender.ClientMessage( Class'HUD'.default.GoldColor $ "Renamed"@params[0]@"to"@params[1] );
            break;

        case "deleterecordbyname":
            if( params[0] == "" )
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "Please specifiy a map name!" );
                break;
            }

            if( params[0] ~= CurrentMapName )
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "You cannot use DeleteRecordByName <"$params[0]$"> while being on that map" );
                break;
            }

            i = RDat.FindRecord( params[0] );
            if( i != -1 )
            {
                if (HasSharedRecords(i))
                {
                    sender.ClientMessage("This board contains shared records. Delete individual local runs instead.");
                    break;
                }
                AddHistory( "Record"@RDat.Rec[i].TMN @ "was deleted by" @ Class'HUD'.default.GoldColor $ sender.GetHumanReadableName() );
                sender.ClientMessage( Class'HUD'.default.GoldColor $ "Erased" @ params[0] );
                DeleteRecordBySlot( i );
                ReportDeletionSave(sender);
            }
            else
            {
                sender.ClientMessage( Class'HUD'.default.RedColor $ "Sorry could not find map" @ params[0] );
                break;
            }
            break;

        case "debugmode":
            bDebugMode = !bDebugMode;
            if( bDebugMode )
                sender.ClientMessage( Class'HUD'.default.GoldColor $ "*** DebugMode is on, all players will now receive logs from "$Name$" ***" );

            sender.ClientMessage( Class'HUD'.default.GoldColor $ "DebugMode:"$bDebugMode );
            SaveConfig();
            break;

        default:
            return false;
            break;
    }
    return true;
}

// Check if the player typed one of our console commands
private function InternalOnDiscordLogin(PlayerController player, string ticket)
{
    class'BTDiscordUtils'.static.OnLogin(self, player, ticket);
}

private function string InternalGetDiscordInviteCode()
{
    local string code;

    code = class'BTDiscordAuth'.default.DiscordInviteCode;
    if (class'BTDiscordAuth'.static.IsConfigured()
        && class'BTClient_ClientReplication'.static.IsDiscordInviteCode(code))
        return code;
    return "";
}

function Mutate( string MutateString, PlayerController Sender )
{
    local array<string> ss, ss2;
    local BTServer_NameUpdateDelay NUD;

    //Log( Sender.GetHumanReadableName() @ "performed" @ MutateString );

    // lol this happens to be true sometimes...
    if( Sender == none )
        return;

    if (MutateString ~= "trialslink" || MutateString ~= "trialslinkcopy")
    {
        RequestTrialsIdentity(Sender, true, MutateString ~= "trialslinkcopy");
        return;
    }

    if (MutateString ~= "BTOnlineStatus")
    {
        if (RecordSync != none && IsAdmin(Sender.PlayerReplicationInfo))
            RecordSync.OnlineStatus(Sender);
        return;
    }

    if (Left(MutateString, 12) ~= "BTGhostSync " || MutateString ~= "BTGhostSync")
    {
        if (IsAdmin(Sender.PlayerReplicationInfo))
        {
            if (GhostSync == none)
                GhostSync = Spawn(class'BTGhostSync', self);
            if (GhostSync != none)
                GhostSync.Command(Sender, Mid(MutateString, 12));
        }
        return;
    }

    if (Left(MutateString, 13) ~= "BTRecordSync " || MutateString ~= "BTRecordSync")
    {
        if (RecordSync != none && IsAdmin(Sender.PlayerReplicationInfo))
            RecordSync.Command(Sender, Mid(MutateString, 13));
        return;
    }

    if (class'BTDiscordUtils'.static.HandleMutate(self, MutateString, Sender))
        return;

    // Name was changed( called by the unofficial UT2K4 server patch )
    if( MutateString == "GUGIPATCH_NAMECHANGED" )
    {
        if( MessagingSpectator(Sender) != None )
            return;

        // Catch utcomp color name change
        NUD = Spawn( Class'BTServer_NameUpdateDelay', self );
        NUD.Client = Sender;
        return;
    }
    if( MutateString == "BTClient_RequestTrophies" )
    {
        SendTrophies( Sender );
        return;
    }
    else if( Left( MutateString, Len("BTClient_RequestStoreItemMeta") ) == "BTClient_RequestStoreItemMeta" )
    {
        SendItemMeta( Sender, Mid( MutateString, Len("BTClient_RequestStoreItemMeta")+1 ) );
        return;
    }

    // Admin Commands!
    if( IsAdmin( Sender.PlayerReplicationInfo ) )
    {
        if( MutateString ~= "ExitServer" )
        {
            SaveAll(true, true);
            ConsoleCommand( "Exit" );
            return;
        }
        else if( MutateString ~= "ForceSave" )
        {
            SaveAll(true);
            return;
        }
    }

    Split( MutateString, " ", ss );
    ss2 = ss;
    ss2.Remove( 0, 1 );
    ss[0] = Locs( ss[0] );
    if( IsAdmin( Sender.PlayerReplicationInfo ) && DeveloperExecuted( Sender, ss[0], ss2 ) )
    {
        return;
    }

    if( IsAdmin( Sender.PlayerReplicationInfo ) && AdminExecuted( Sender, ss[0], ss2 ) )
    {
        return;
    }

    if( ClientExecuted( Sender, ss[0], ss2 ) )
    {
        return;
    }

    if( Left( MutateString, Len("Exec") ) ~= "exec" )
    {
        Sender.ClientTravel( Mid( MutateString, Len("Exec") + 1 ), TRAVEL_Absolute, false );
        return;
    }

    super.Mutate( MutateString, Sender );
}

final function SendErrorMessage( PlayerController PC, coerce string errorMsg )
{
    PC.ClientMessage( Class'HUD'.default.RedColor $ errorMsg );
}

final function SendSucceedMessage( PlayerController PC, coerce string succeedMsg )
{
    PC.ClientMessage( Class'HUD'.default.GoldColor $ succeedMsg );
}

/** Enables the Competitive Mode if allowed. */
final function bool EnableCompetitiveMode()
{
    if( !AllowCompetitiveMode() )
    {
        return false;
    }

    if( AssaultGame.Teams[0].Size + AssaultGame.Teams[1].Size < 4 )
    {
        Level.Game.Broadcast( self, "CompetitiveMode denied! Need more than 3 players!" );
        return false;
    }

    ActivateCompetitiveMode();
    return true;
}

private function ActivateCompetitiveMode()
{
    local Mutator m;

    MRI.bCompetitiveMode = true;
    FullLog( "CompetitiveMode has started!" );

    // Restore the team related sounds
    AssaultGame.DrawGameSound = AssaultGame.default.DrawGameSound;
    AssaultGame.AttackerWinRound[0] = AssaultGame.default.AttackerWinRound[0];
    AssaultGame.AttackerWinRound[1] = AssaultGame.default.AttackerWinRound[1];
    AssaultGame.DefenderWinRound[0] = AssaultGame.default.DefenderWinRound[0];
    AssaultGame.DefenderWinRound[1] = AssaultGame.default.DefenderWinRound[1];

    // Make every objective TOUCH(autopress) and let any team complete the objective!
    Spawn( class'BTObjectiveHandler', self,, Objectives[0].Location, Objectives[0].Rotation ).Initialize( Objectives[0] );
    Spawn( class'BTEndRoundHandler', self );

    foreach AllActors( class'Mutator', m )
    {
        if( m.IsA('LevelConfigActor') )
        {
            m.SetPropertyText( "ForceTeam", "FT_None" );
            break;
        }
    }
    Revoted();
}

final function bool AllowCompetitiveMode()
{
    return bAllowCompetitiveMode && (bSoloMap && !bGroupMap) && (AssaultGame.GameReplicationInfo == none || !AssaultGame.IsPracticeRound());
}

/** Returns TRUE if the Competitive Mode is active, FALSE if not. */
final function bool IsCompetitiveTeamModeActive()
{
    return MRI.bCompetitiveMode;
}

final function KillAllPawns( optional bool bSkipState )
{
    local Controller C;

    for( C = Level.ControllerList; C != None; C = C.NextController )
    {
        if( PlayerController(C) != None
            && C.bIsPlayer
            && !IsSpectator( C.PlayerReplicationInfo )
            && MessagingSpectator(C) == None
            && BTGhostController(C) == none )
        {
            if( !bSkipState )
            {
                PlayerController(C).ClientGotoState( 'RoundEnded', 'Begin' );
                PlayerController(C).GotoState( 'RoundEnded' );
            }

            if( C.Pawn != None )
            {
                if( C.Pawn.DrivenVehicle != None )
                {
                    C.Pawn.DrivenVehicle.DriverDied();
                    C.Pawn.DrivenVehicle = None;
                }
                C.Pawn.Destroy();
            }
        }
    }
}

final function Revoted()
{
    local Controller C;
    local BTClient_ClientReplication CR;

    FullLog( "*** "$CurrentMapName@"Revoted ***" );
    for( C = Level.ControllerList; C != none; C = C.NextController )
    {
        if( PlayerController(C) == none || !C.bIsPlayer )
        {
            continue;
        }

        CR = GetRep( C );
        if( CR != none )
        {
            if (CheckPointHandler != none) {
                CheckPointHandler.SavePlayerCheckpoint(C);
            }
            ++ PDat.Player[CR.PlayerIndex].Played;
        }
    }

    GotoState( 'QuickStart' );
    if( AssaultGame != none )
    {
        // Add an extra round so the game won't auto end the next time.
        ++ ASGameReplicationInfo(AssaultGame.GameReplicationInfo).MaxRounds;
        ++ AssaultGame.MaxRounds;

        AssaultGame.bGameEnded = True;
        AssaultGame.GotoState( 'MatchInProgress' );

        ASGameReplicationInfo(AssaultGame.GameReplicationInfo).bStopCountDown = true;

        if( AssaultGame.EndCinematic != None )
            AssaultGame.EndCinematic.Destroy();

        if( AssaultGame.CurrentMatineeScene != None )
            AssaultGame.CurrentMatineeScene.Destroy();
    }

    if (CheckPointHandler != none) {
        CheckPointHandler.Reset();
    }

    if (GhostManager != none) {
        GhostManager.PrepareForQuickStart();
        GhostManager.Saver.EndRecording();
    }
    KillAllPawns();
    SaveAll();
}

function ServerTraveling( string URL, bool bItems )
{
    local Controller c;

    FullLog( "*** ServerTraveling ***" );
    if (ParticipationTracker != none)
    {
        ParticipationTracker.Freeze();
        ParticipationTracker = none;
    }
    // No sync callbacks may write after the final save locks both data packages.
    if (RecordSync != none)
        RecordSync.Destroy();

    if (UsedSlot != -1) {
        RDat.Rec[UsedSlot].PlayHours += (Level.TimeSeconds - LastTimeSecondsProcessedTime) / 60.0 / 60.0;
    }

    // Increment the play hours for any active sublevels as well.
    if (LevelActivityTracker != none) {
        LevelActivityTracker.FlushActive();
        LevelActivityTracker.Destroy();
        LevelActivityTracker = none;
    }

    for (c = Level.ControllerList; c != none; c = c.NextController) {
        if (c.IsA('PlayerController') && c.bIsPlayer) {
            ProcessPlayerLogout(PlayerController(c));
        }
    }

    LastTimeSecondsProcessedTime = Level.TimeSeconds;

    // Map is switching, save everything!
    SaveAll(true, true, true);
    LockData();
    Free();

    super.ServerTraveling( URL, bItems );
}

function DebugObjects()
{
    local Object obj;
    local Actor a;
    local string pkg;

    foreach AllObjects( class'Object', obj )
    {
        pkg = Left(obj, InStr(obj, "."));
        if( pkg != "Engine" && pkg != "Core" )
        {
            Log( obj );
        }
    }

    Log( "Actors with bNotOnDedServer true");
    foreach AllActors( class'Actor', a )
    {
        if( a.bNotOnDedServer )
        {
            Log( a @ a.bNoDelete );
        }
    }
}

private final function Free()
{
    if (RecentRecordsManager != none) {
        RecentRecordsManager.Destroy();
        RecentRecordsManager = none;
    }

    if (Notify != none) {
        Notify.Disconnect();
    }

    if( Store != none )
    {
        Store.Free();
    }
}

function Reset()
{
    FullLog( "*** Reset ***" );
    CurMode.ModeReset();
}

final function StartNewRoundSession()
{
    if (RoundSession != none) {
        RoundSession.Destroy();
        RoundSession = none;
    }

    RoundSession = Spawn(class'BTRoundSession', self);
    RoundSession.Initialize(self);
    bRoundSessionPrepared = true;
}

final function PrepareRoundSession()
{
    if (!bRoundSessionPrepared) {
        StartNewRoundSession();
    }
}

final function StartRoundSession()
{
    PrepareRoundSession();
    bRoundSessionPrepared = false;
    MRI.RecordState = RS_Active;
    UpdateEndMsg("");

    if (AssaultGame != none) {
        ASGameReplicationInfo(AssaultGame.GameReplicationInfo).bStopCountDown = false;
    }

    SetMatchStartingTime(Level.TimeSeconds);
    SetClientMatchStartingTime();
}

final function BalanceTeams()
{
    local Controller C;

    for( C = Level.ControllerList; C != none; C = C.NextController )
    {
        if( PlayerController(C) == none )
        {
            continue;
        }

        PlayerController(C).SwitchTeam();
    }
}

function MatchStarting()
{
    FullLog( "*** MatchStarting ***" );

    if( UsedSlot != -1 )
    {
        ++ RDat.Rec[UsedSlot].Played;
        RDatManager.MarkDirty();
    }

    PrepareRoundSession();
    StartRoundSession();

    CurMode.ModeMatchStarting();
}

final function SetMatchStartingTime( float t )
{
    if( bSoloMap )
        return;

    MRI.MatchStartTime = t;
    MRI.NetUpdateTime = Level.TimeSeconds - 1.0;
}

final function SetClientMatchStartingTime()
{
    local Controller C;
    local BTClient_ClientReplication CR;

    if( bSoloMap )
        return;

    for( C = Level.ControllerList; C != None; C = C.NextController )
    {
        if( PlayerController(C) == none )
            continue;

        CR = GetRep( C );
        if( CR != none )
        {
            CR.ClientMatchStarting( Level.TimeSeconds );
        }
    }
}

final function int GetCurrentTimestamp()
{
    return class'BTUnixTime'.static.FromLevelClock(Level, TimestampUTCOffsetMinutes);
}

final function string ReadMapMD5(string mapName)
{
    local Security checker;
    local array<string> results, paths;
    local int i;
    if (mapName == "" || InStr(mapName, "/") >= 0 || InStr(mapName, Chr(92)) >= 0
        || InStr(mapName, ":") >= 0 || InStr(mapName, "..") >= 0)
        return "";
    checker = Spawn(class'Engine.Security');
    if (checker == none)
        return "";
    Split(Level.ConsoleCommand("get Core.System Paths"), "\"", paths);
    for (i = 0; i < paths.Length; ++i)
    {
        if (!(Right(paths[i], 5) ~= "*.ut2"))
            continue;
        results.Length = 0;
        checker.LocalPerform(2, Left(paths[i], Len(paths[i]) - 5) $ mapName $ Right(paths[i], 4), "", results);
        if (results.Length == 1 && class'BTDiscordAuth'.static.IsHex(results[0], 32))
            break;
    }
    if (i == paths.Length)
    {
        results.Length = 0;
        checker.LocalPerform(2, "../Maps/" $ mapName $ ".ut2", "", results);
    }
    checker.Destroy();
    if (results.Length == 1 && class'BTDiscordAuth'.static.IsHex(results[0], 32))
        return results[0];
    return "";
}

private function bool RenameBoard(int board, string newName)
{
    local string oldName, digest, mode;
    local int known;
    oldName = RDat.Rec[board].TMN;
    mode = class'BTRecordSync'.static.ModeFor(oldName);
    if (oldName ~= CurrentMapName || newName == "" || RDat.FindRecord(newName) >= 0
        || mode != class'BTRecordSync'.static.ModeFor(newName))
        return false;
    digest = RDat.VersionHash(board, RDat.Rec[board].LastMapVersion);
    if (digest == "")
        digest = ReadMapMD5(oldName);
    if (digest == "" || RDat.AliasBoard(newName, digest, known) >= 0)
        return false;

    RDat.Rec[board].LastMapVersion = RDat.InternVersion(board, digest);
    RDat.Rec[board].MapAliases[RDat.Rec[board].MapAliases.Length] = digest $ oldName;
    RDat.Rec[board].TMN = newName;
    RDat.RankingsDataStamp = "";
    RDatManager.MarkDirty();
    QueueMapRename(oldName, newName, digest, mode, false);
    return true;
}

private function ResolveCurrentMap()
{
    local int created;
    local string oldName;
    oldName = CurrentMapName;
    PhysicalMapName = oldName;
    CurrentMapMD5 = ReadMapMD5(oldName);
    if (CurrentMapMD5 == "")
    {
        Log("No file MD5 for" @ oldName @ "- redirects disabled", 'BTRecords');
        return;
    }
    CurrentMapName = RDat.ResolveLoadedMap(oldName, CurrentMapMD5, created);
    if (created != 0)
    {
        RDatManager.MarkDirty();
        QueueMapRename(oldName, CurrentMapName, CurrentMapMD5, class'BTRecordSync'.static.ModeFor(oldName), true);
    }
}

private function QueueMapRename(string oldName, string newName, string digest, string mode, bool automatic)
{
    local string key;
    key = class'BTOnlineService'.default.RecordServerKey;
    if (RecordOutbox != none && key != "" && class'BTOnlineService'.default.bSubmitRecords
        && class'BTOnlineService'.static.IsConfigured())
        RecordOutbox.Enqueue("kind=rename&server_key=" $ class'BTOnlineService'.static.EncodeField(key, 128)
            $ "&map=" $ class'BTOnlineService'.static.EncodeField(oldName, 200)
            $ "&new_name=" $ class'BTOnlineService'.static.EncodeField(newName, 200)
            $ "&mode=" $ mode $ "&md5=" $ digest $ "&automatic=" $ int(automatic));
}

private function SetSoloRecordTime( PlayerController player, int mapIndex, int recordIndex, float newTime )
{
    RDat.Rec[mapIndex].PSRL[recordIndex].MapVersion = RDat.InternVersion(mapIndex, CurrentMapMD5);
    RDat.Rec[mapIndex].LastRecordedAt = RDat.Rec[mapIndex].PSRL[recordIndex].RecordedAt;
    RDat.Rec[mapIndex].PSRL[recordIndex].GhostHistory = "";
    RDat.Rec[mapIndex].PSRL[recordIndex].ForeignServerId = 0;
    RDat.Rec[mapIndex].PSRL[recordIndex].SRT = newTime;
    RDat.RankingsDataStamp = "";
    if (Ranks == none) {
        RDat.SetPendingRankPoints(mapIndex, true);
    }

    // Send webservers that a record has been set.
    if( Notify != none )
    {
        Notify.NotifyRecordSet( mapIndex, RDat.Rec[mapIndex].PSRL[recordIndex].PLs, newTime );
    }

    // This increments all the RecordCount kind of Achievements progress!
    PDatManager.ProgressAchievementByType( RDat.Rec[mapIndex].PSRL[recordIndex].PLs - 1, 'RecordsCount', 1 );

    // Notify the current gamemode that a player has set a record. A mode may perform a dropchance for that player.
    if (player != none) {
        CurMode.PlayerMadeRecord(player, recordIndex, 0);
    }
}

final function ObjectiveCompleted( PlayerReplicationInfo PRI, float score )
{
    if (PRI == none || (CheckPointHandler != none && CheckPointHandler.IsCheckpointPractice(Controller(PRI.Owner)))) {
        return;
    }

    // Bot?
    if( PlayerController(PRI.Owner) == none )
    {
        return;
    }
    NotifyObjectiveAccomplished( PlayerController(PRI.Owner), score );
}

function RewardPlayersOfTeam( int teamIndex, int rewardPoints )
{
    local Controller C;
    local int playerIndex;

    for( C = Level.ControllerList; C != none; C = C.NextController )
    {
        if( PlayerController(C) == none
            || (C.PlayerReplicationInfo.bIsSpectator || C.PlayerReplicationInfo.bOnlySpectator)
            || C.PlayerReplicationInfo.Team.TeamIndex != teamIndex )
        {
            continue;
        }

        playerIndex = FastFindPlayerIndex( PlayerController(C) );
        if( playerIndex == -1 )
        {
            continue;
        }

        PDat.AddExperience( self, playerIndex, rewardPoints * PDat.GetLevel( playerIndex ) );
        PDat.GiveCurrencyPoints( self, playerIndex, 5 );
    }
}

final function RewardWinningTeam()
{
    if( RecordByTeam == RT_None )
    {
        if( AssaultGame.Teams[0].Score == AssaultGame.Teams[1].Score )          // Draw
        {
            FullLog( "* Draw game *" );
        }
        else if( AssaultGame.Teams[0].Score > AssaultGame.Teams[1].Score )      // Attackers win
        {
            FullLog( "* Attackers won *" );
            RewardPlayersOfTeam( 0, 25 );
        }
        else                                                                    // Defenders win
        {
            FullLog( "* Defenders won *" );
            RewardPlayersOfTeam( 1, 25 );
        }
    }
    else if( RecordByTeam == RT_Red )
    {
        FullLog( "* Red won by record *" );
        RewardPlayersOfTeam( 1, 25 );
    }
    else if( RecordByTeam == RT_Blue )
    {
        FullLog( "* Blue won by record *" );
        RewardPlayersOfTeam( 1, 25 );
    }
}

/** Force ends the game. */
function GameEnd( ASGameInfo.ERER_Reason roundEndReason, Pawn instigator, string reason )
{
    if( AssaultGame != none )
    {
        AssaultGame.EndRound( roundEndReason, instigator, reason );
    }
    else if( BTServer_BunnyMode(CurMode) != none )
    {
        Level.Game.EndGame( instigator.Controller.PlayerReplicationInfo, "timelimit" );
    }
}

/** Called when the game has been ended. */
function NotifyGameEnd( Actor other, Pawn eventInstigator )
{
    //if( eventInstigator == none )
    //{
    //  Round ended due time or the player was an idiot!
    //}
    FullLog("BT::NotifyGameEnd" @ other @ eventInstigator );
    if( IsCompetitiveTeamModeActive() && !AssaultGame.IsPracticeRound() )
    {
        FullLog( "* Round ended! *" );
        RewardWinningTeam();

        //AssaultGame.PlayEndOfMatchMessage();

        AssaultGame.bMustJoinBeforeStart = false;
        Level.Game.Broadcast( self, "Players are now allowed to join!" );
    }
}

/**
 * Triggered by the Solo Objective or EndRound in ASGameInfo.
 * So beware this doesn't exactly mean the game really has ended!
 */
function Trigger( Actor Other, Pawn EventInstigator )
{
    local BTClient_LevelReplication myLevel;

    if( EventInstigator == None || PlayerController(EventInstigator.Controller) == None )
    {
        FullLog( "* Round ended with no Instigator! *" );
        return;
    }

    if( ASGameInfo(Level.Game) == none )
        return;

    myLevel = GetObjectiveLevel( GameObjective(Other) );
    if( myLevel == none )
        myLevel = MRI.MapLevel;

    // Ghost replays can traverse the same objective triggers as their recorded player.
    // Never let a replay submit a time or enter the victory lift sequence.
    if (BTClient_Ghost(EventInstigator) != none || BTGhostController(EventInstigator.Controller) != none) {
        if (myLevel != none) {
            myLevel.ResetObjective();
        }
        return;
    }

    if (CheckPointHandler != none &&
        CheckPointHandler.IsCheckpointPractice(EventInstigator.Controller)) {
        if (myLevel != none) {
            myLevel.ResetObjective();
        }
        return;
    }

    // Extra protection against a restricted checkpoint pawn completing an objective.
    if (CheckPointHandler != none && CheckPointHandler.IsRestrictedCheckpointPawn(EventInstigator)) {
        EventInstigator.Destroy();
        if (myLevel != none) {
            myLevel.ResetObjective();
        }
        return;
    }

    if( EventInstigator.Controller == None ||
        EventInstigator.Controller.PlayerReplicationInfo == None )
    {
        FullLog( "RoundEnd::PC or PC.PlayerReplicationInfo is none!" );
        return;
    }

    if( bSoloMap )
    {
        ProcessSoloEnd( PlayerController(EventInstigator.Controller), myLevel );
    }
    else    // Team map
    {
        if (ASGameReplicationInfo(AssaultGame.GameReplicationInfo).RoundWinner == ERW_None)
        {
            if (bDebugMode) {
                Log("Skipping completion before the game has set a round winner", Name);
            }
            return;
        }

        ProcessRegularEnd( PlayerController(EventInstigator.Controller), myLevel );
    }
}

final function BTClient_LevelReplication GetObjectiveLevel( GameObjective obj )
{
    local BTClient_LevelReplication levelRep;

    if( obj == none )
        return none;

    for( levelRep = MRI.BaseLevel; levelRep != none; levelRep = levelRep.NextLevel )
    {
        if( levelRep.Represents( obj ) )
        {
            return levelRep;
        }
    }
    return none;
}

final function BTClient_LevelReplication GetObjectiveLevelByIndex( int mapIndex )
{
    local BTClient_LevelReplication levelRep;

    if( mapIndex == -1 )
        return none;

    for( levelRep = MRI.BaseLevel; levelRep != none; levelRep = levelRep.NextLevel )
    {
        if( levelRep.MapIndex == mapIndex )
        {
            return levelRep;
        }
    }
    return none;
}

final function BTClient_LevelReplication GetObjectiveLevelByName( string levelName, optional bool bTryMatching )
{
    local BTClient_LevelReplication levelRep;

    if( levelName == "" )
        return none;

    for( levelRep = MRI.BaseLevel; levelRep != none; levelRep = levelRep.NextLevel )
    {
        if( levelRep.GetLevelName() ~= levelName )
        {
            return levelRep;
        }
    }

    if( bTryMatching )
    {
        levelName = Locs(levelName);
        for( levelRep = MRI.BaseLevel; levelRep != none; levelRep = levelRep.NextLevel )
        {
            if( InStr( Locs(levelRep.GetLevelName()), levelName ) != -1 )
            {
                return levelRep;
            }
        }
    }
    return none;
}

final function BTClient_LevelReplication GetObjectiveLevelByFullName( string levelName )
{
    local BTClient_LevelReplication levelRep;

    if( levelName == "" )
        return none;

    for( levelRep = MRI.BaseLevel; levelRep != none; levelRep = levelRep.NextLevel )
    {
        if( levelRep.GetFullName( CurrentMapName ) ~= levelName )
        {
            return levelRep;
        }
    }
    return none;
}

final function int GetObjectiveMapIndex( GameObjective obj )
{
    local BTClient_LevelReplication levelRep;

    levelRep = GetObjectiveLevel( obj );
    if( levelRep != none )
        return levelRep.MapIndex;

    return -1;
}

private function BroadcastDebugLevelMessage(PlayerController instigator, string message, byte result)
{
    local BTLevelCompletionEventInfo.sLevelCompletion completion;

    completion.LevelName = message;
    completion.FinishTime = -1.0;
    if (result == 1) {
        completion.Outcome = LCO_NewRecord;
    } else if (result == 2) {
        completion.Outcome = LCO_RecordTie;
    }
    BroadcastFinishMessage(instigator, completion);
}

final function BroadcastFinishMessage(Controller instigator, BTLevelCompletionEventInfo.sLevelCompletion completion)
{
    local Controller C;
    local BTClient_ClientReplication client, instigatorClient;
    local int instigatorPlayerId;
    local string playerName;

    if (instigator.PlayerReplicationInfo == none) {
        return;
    }

    playerName = class'GameInfo'.static.StripColor(instigator.PlayerReplicationInfo.PlayerName);
    instigatorClient = GetRep(instigator);
    if (instigatorClient != none) {
        instigatorPlayerId = instigatorClient.PlayerId;
    }
    // Spectators can see the watched player's medals. The client only displays
    // these for the instigator or the player currently being spectated.
    for (C = Level.ControllerList; C != none; C = C.NextController) {
        if (C.PlayerReplicationInfo == none || PlayerController(C) == none) {
            continue;
        }

        client = GetRep(C);
        if (client != none) {
            if (bDebugMode) {
                Log("Dispatching finish" @ instigatorPlayerId @ completion.Outcome @ completion.FinishTime
                    @ "medals" @ completion.NewMedals @ "recipient" @ client.PlayerId, 'BTNotice');
            }
            if (C == instigator) {
                client.ClientShowLevelCompletion(completion, "", instigatorPlayerId);
            } else {
                client.ClientShowLevelCompletion(completion, playerName, instigatorPlayerId);
            }
        } else if (bDebugMode && C == instigator) {
            Log("Cannot send completion: instigator has no client replication info", Name);
        }
    }
}

final function ProcessGroupFinishAchievement( int playerIndex )
{
    PDatManager.ProgressAchievementByID( playerIndex, 'mode_1' );
}

final function bool HasRegularRecordOn( int recordSlot, int playerIndex )
{
    local int i;

    if( !class'BTServer_RegularMode'.static.IsRegular( RDat.Rec[recordSlot].TMN ) )
        return false;

    for( i = 0; i < RDat.Rec[recordSlot].PSRL.Length; ++ i )
    {
        if( RDat.Rec[recordSlot].PSRL[i].PLs-1 == playerIndex )
        {
            return true;
        }
    }
    return false;
}

final function bool HasSoloRecordOn( int mapIndex, int playerIndex )
{
    local int i;

    // Ignore all group records
    if( class'BTServer_GroupMode'.static.IsGroup( RDat.Rec[mapIndex].TMN ) )
        return false;

    for( i = 0; i < RDat.Rec[mapIndex].PSRL.Length; ++ i )
    {
        if( RDat.Rec[mapIndex].PSRL[i].PLs-1 == playerIndex )
        {
            return true;
        }
    }
    return false;
}

final function bool HasGroupRecordOn( int mapIndex, int playerIndex )
{
    local int i;

    // Ignore non group records
    if( !class'BTServer_GroupMode'.static.IsGroup( RDat.Rec[mapIndex].TMN ) )
        return false;

    for( i = 0; i < RDat.Rec[mapIndex].PSRL.Length; ++ i )
    {
        if( RDat.Rec[mapIndex].PSRL[i].PLs-1 == playerIndex )
        {
            return true;
        }
    }
    return false;
}

final function int CountRecordsNum( byte trialMode, int playerIndex )
{
    local int i, recNum;

    switch( trialMode )
    {
            // Regular
        case 0:
            for( i = 0; i < RDat.Rec.Length; ++ i )
            {
                if( HasRegularRecordOn( i, playerIndex ) )
                {
                    ++ recNum;
                }
            }
            break;

            // Solo
        case 1:
            for( i = 0; i < RDat.Rec.Length; ++ i )
            {
                if( HasSoloRecordOn( i, playerIndex ) )
                {
                    ++ recNum;
                }
            }
            break;

            // Group
        case 2:
            for( i = 0; i < RDat.Rec.Length; ++ i )
            {
                if( HasGroupRecordOn( i, playerIndex ) )
                {
                    ++ recNum;
                }
            }
            break;
    }
    return recNum;
}

final function TeamFinishedMap( PlayerController finisher, float playTime )
{
    finisher.PlayerReplicationInfo.Team.Score += 1.0f;
    AssaultGame.AnnounceScore( finisher.PlayerReplicationInfo.Team.TeamIndex );

    if( MRI.TeamTime[finisher.PlayerReplicationInfo.Team.TeamIndex] == 0.0f || MRI.TeamTime[finisher.PlayerReplicationInfo.Team.TeamIndex] > playTime )
    {
        MRI.TeamTime[finisher.PlayerReplicationInfo.Team.TeamIndex] = playTime;
    }
}

// BunnyMode
final function BunnyScored( BTClient_ClientReplication CRI, PlayerController PC, CTFFlag flag )
{
    UnrealMPGameInfo(Level.Game).ScoreGameObject( PC, flag );
    TriggerEvent( flag.HomeBase.Event, flag.HomeBase, PC.Pawn );

    if( CRI.ProhibitedCappingPawn == PC.Pawn )
    {
        if( PC.Pawn != none )
        {
            PC.Pawn.Suicide();
        }

        PC.ClientMessage( "You cannot set records. Please turn off !Boost, then suicide!" );
        return;
    }
    ProcessSoloEnd( PC, MRI.BaseLevel );
}

// Solo/Group/Bunny mode
final private function ProcessSoloEnd( PlayerController PC, BTClient_LevelReplication myLevel )
{
    local int i, groupindex, xp;
    local array<Controller> GroupMembers;
    local BTClient_ClientReplication CR;
    local int numFullHealths;
    local byte hasNewRecord;
    local float playTime, previousLeadTime;
    local bool hasManagedHealthAchievement, isDirty;

    // Keep this path safe when called from a trigger other than MutBestTimes.Trigger.
    if (PC == none) {
        return;
    }
    if (BTGhostController(PC) != none || BTClient_Ghost(PC.Pawn) != none) {
        if (myLevel != none) {
            myLevel.ResetObjective();
        }
        return;
    }

    CR = GetRep( PC );
    if( CR == None )
    {
        FullLog( "No ClientReplicationInfo found for player" @ PC.GetHumanReadableName() );
        return;
    }

    if( MRI.MapLevel == none && (CR.PlayingLevel == none || CR.PlayingLevel != myLevel) )
    {
        // Kill?
        if( PC.Pawn != none )
        {
            PC.Pawn.SetCollision( false, false, false );
        }
        myLevel.ResetObjective();
        return;
    }

    playTime = Level.TimeSeconds - CR.RunTimer.StartedAt;
    previousLeadTime = GetDisplacedLeadTime(myLevel.MapIndex, playTime);
    if( bGroupMap )
    {
        GroupManager.GetMembersByGroupIndex( groupindex, GroupMembers );
        for( i = 0; i < GroupMembers.Length; ++ i )
        {
            if( GroupMembers[i].Pawn != none
                && GroupMembers[i].Pawn.Health >= GroupMembers[i].Pawn.HealthMax )
            {
                ++ numFullHealths;
            }
        }

        hasManagedHealthAchievement = Level.Title ~= "EgyptianRush-Prelude" && numFullHealths == GroupMembers.Length;
        xp = GetGroupTaskPoints( groupindex );
        for( i = 0; i < GroupMembers.Length; ++ i )
        {
            CR = GetRep( PlayerController(GroupMembers[i]) );
            if (SubmitPlayerTime( PlayerController(GroupMembers[i]), CR, myLevel, playTime, xp, hasNewRecord, previousLeadTime )) {
                CurMode.ProcessPlayerRecord( PlayerController(GroupMembers[i]), CR, myLevel, playTime );
                isDirty = true;
            }

            if (hasManagedHealthAchievement) {
                PDatManager.ProgressAchievementByID( CR.PlayerIndex, 'prelude_1' );
            }
        }

        for( i = 0; i < GroupMembers.Length; ++ i )
        {
            LiftPlayer(PlayerController(GroupMembers[i]));
        }
    }
    else
    {
        if( SubmitPlayerTime( PC, CR, myLevel, playTime,, hasNewRecord, previousLeadTime ) )
        {
            CurMode.ProcessPlayerRecord( PC, CR, myLevel, playTime );
            isDirty = true;
        }
        LiftPlayer(PC);
    }

    if (isDirty) {
        RecordDisplacedLeads(myLevel.MapIndex, previousLeadTime);
        RDatManager.MarkDirty();
        UpdateLevelReplicationState( myLevel.MapIndex );
    }

    if (hasNewRecord == 1)
    {
        if( !bDontEndGameOnRecord )
        {
            // End-Round if a new record!
            if( PC.PlayerReplicationInfo.Team.TeamIndex == 0 )
            {
                GameEnd( ERER_AttackersWin, PC.Pawn, "Attackers Win!" );
                RecordByTeam = RT_Red;
            }
            else
            {
                GameEnd( ERER_AttackersLose, PC.Pawn, "Defenders Win!" );
                RecordByTeam = RT_Blue;
            }
        }
    }

    myLevel.ResetObjective();
}

private function LiftPlayer(PlayerController player)
{
    local BTClient_ClientReplication client;
    local BTLiftPawn liftPawn;
    local Pawn pawn;
    local Vehicle vehicle;

    if (player == none || BTGhostController(player) != none || BTClient_Ghost(player.Pawn) != none) {
        return;
    }

    player.ClientFlash( 0.10, vect(255, 255, 0));

    client = GetRep(player);
    if (client != none) {
        client.StopRunTimer();
    }

    if (player.Pawn != none && player.Pawn.IsA('Vehicle')) {
        vehicle = Vehicle(player.Pawn);
        pawn = xPawn(vehicle.Driver); // get the driver before we force the driver to leave

        vehicle.PlayTeleportEffect(true, true);
        vehicle.KDriverLeave(true);
        vehicle.Destroy();
    }

    if (pawn == none) {
        pawn = xPawn(player.Pawn);
        if (pawn == none) {
            return;
        }
    }

    liftPawn = Spawn(class'BTLiftPawn', pawn,, pawn.Location, pawn.Rotation);
    pawn.bCanUse = false;
    pawn.bBlockZeroExtentTraces = false;
    pawn.bBlockNonZeroExtentTraces = true;
    xPawn(pawn).bSkeletized = true; // Set true so that PlayDying will not trigger a death sound.
    player.PawnDied(pawn);

    player.GotoState('Dead', '');
    player.ClientGotoState('Dead', '');

    if (liftPawn != none) {
        liftPawn.BeginLift();
    }
}

final function ReportSlowWork(string operation, float elapsed)
{
    // Native Clock/UnClock can return an invalid wrapped duration on some
    // engine builds. Do not report it as a real stall on every operation.
    if (!(elapsed >= 0.0 && elapsed <= 86400.0)) {
        if (!bReportedInvalidWorkClock) {
            bReportedInvalidWorkClock = true;
            Log("Invalid native work-clock duration for" @ operation @ "(" $ elapsed $ "). Slow-work sample ignored.", 'BTRecords');
        }
        return;
    }
    if (elapsed >= 1.0) {
        Warn("Slow" @ operation @ "on" @ CurrentMapName @ "took" @ elapsed @ "seconds.");
    }
}

final private function bool SubmitPlayerTime(
    PlayerController player,
    BTClient_ClientReplication client,
    BTClient_LevelReplication myLevel,
    float playTime,
    optional int xp,
    optional out byte bNewTopRecord,
    optional float previousLeadTime,
    optional BTStructs.sPlayerReference roundPlayer )
{
    local float elapsed;
    local bool submitted;

    Clock(elapsed);
    submitted = SubmitPlayerTimeInternal(player, client, myLevel, playTime, xp, bNewTopRecord, previousLeadTime, roundPlayer);
    UnClock(elapsed);
    ReportSlowWork("record submission (time " $ playTime $ ")", elapsed);
    return submitted;
}

final private function bool SubmitPlayerTimeInternal(
    PlayerController player,
    BTClient_ClientReplication client,
    BTClient_LevelReplication myLevel,
    float playTime,
    optional int xp,
    optional out byte bNewTopRecord,
    optional float previousLeadTime,
    optional BTStructs.sPlayerReference roundPlayer )
{
    local bool bFirstRecord, wasHijacked, hasImprovised, bUsedPersonalCheckpoint, bWasRanked;
    local BTLevelCompletionEventInfo.sLevelCompletion completion;
    local int checkpoints, checkpointRespawns, previousRank, previousSlot;
    local int playerId, playerRecordIndex, storeTeamIndex, playerIndex;
    local byte oldMedals, recordMedals, newMedals;
    local float previousRecordTime, finishDiff, oldTopTime;
    local int numObjectives;
    local string ghostEventId;
    local BTServer_RecordsData.sSoloRecord newSoloRecord;
    local int mapIndex;
    local name mapAchievementId;
    local bool bRoundContributor;
    local float elapsed;

    bRoundContributor = roundPlayer.PlayerId > 0;
    if (bRoundContributor && player == none) {
        return SubmitDisconnectedPlayerTime(roundPlayer, myLevel, playTime, bNewTopRecord, previousLeadTime);
    }

    if (CheckPointHandler != none && CheckPointHandler.IsCheckpointPractice(player)) {
        return false;
    }

    FullLog( "Processing record for player" @ player.GetHumanReadableName() @ playTime @ myLevel.GetFullName( CurrentMapName ) );

    mapIndex = myLevel.MapIndex;
    if (RDat.Rec[mapIndex].PSRL.Length > 0) {
        oldTopTime = RDat.Rec[mapIndex].PSRL[0].SRT;
        if (previousLeadTime <= 0.0) {
            previousLeadTime = oldTopTime;
        }
    }
    completion.LevelName = myLevel.GetLevelName();
    completion.FinishTime = playTime;
    if (CheckPointHandler != none) {
        if (bRoundContributor) {
            bUsedPersonalCheckpoint = RoundSession.IsCheckpointRound();
            checkpointRespawns = roundPlayer.CheckpointUses;
        } else if (CheckPointHandler.UsesCheckpointLives()) {
            bUsedPersonalCheckpoint = CheckPointHandler.DidRoundUseCheckpoint();
            CheckPointHandler.GetCompletionCounts(client, checkpoints, checkpointRespawns);
        } else {
            bUsedPersonalCheckpoint = CheckPointHandler.IsClientSpawnPlayer(player.Pawn);
            CheckPointHandler.GetCompletionCounts(client, checkpoints, checkpointRespawns);
        }
        completion.bUsedCheckpoint = bUsedPersonalCheckpoint;
        completion.Checkpoints = checkpoints;
        completion.Respawns = checkpointRespawns;
    }

    if (bRoundContributor) {
        playerIndex = roundPlayer.PlayerIndex;
        playerId = roundPlayer.PlayerId;
    } else {
        playerIndex = client.PlayerIndex;
        playerId = client.PlayerId;
    }
    UpdatePlayerStand( player, playerIndex, True );      // Update names etc
    ++ PDat.Player[playerIndex].PLSF;               // Amount of times this user finished a solo map.
    ++ RDat.Rec[mapIndex].TMFinish;
    CurMode.PlayerCompletedMap( player, playerIndex, playTime );
    AchievementsManager.ProgressMapTierCompletion(self, playerIndex, mapIndex);

    if (bRoundContributor) {
        numObjectives = roundPlayer.Objectives + roundPlayer.FinalObjectives;
    } else if( bSoloMap && !bKeyMap && !bGroupMap )
    {
        numObjectives = 1;
    }
    else
    {
        numObjectives = GetPlayerObjectives( player );
    }

    bWasRanked = RDat.IsRankedMap(mapIndex);
    playerRecordIndex = RDat.FindRecordSlot( mapIndex, playerId );
    bFirstRecord = playerRecordIndex == -1;
    // Player was found!
    if( playerRecordIndex != -1 )
    {
        previousRecordTime = RDat.Rec[mapIndex].PSRL[playerRecordIndex].SRT;
        oldMedals = class'BTMedals'.static.GetDisplayMask(RDat, mapIndex, playerRecordIndex);
        finishDiff = previousRecordTime - playTime;

        // Player has improved his/her existing record's time.
        if (previousRecordTime > playTime)
        {
            previousRank = class'BTMedals'.static.GetTimeRank(RDat, mapIndex, playerRecordIndex);
            PDat.AddExperience( self, playerIndex, EXP_ImprovedRecord + numObjectives );
            hasImprovised = true;
        }
        // Player has failed to improve his/her record time
        else
        {
            completion.Medal = Medals.GetMedalForTime(mapIndex, playerRecordIndex, playTime);
            ++ RDat.Rec[mapIndex].TMFailures;
            // Tie?
            if (previousRecordTime == playTime)
            {
                completion.Outcome = LCO_PersonalTie;
                BroadcastFinishMessage(player, completion);

                PDat.AddExperience( self, playerIndex, EXP_TiedRecord + numObjectives );
                PDatManager.ProgressAchievementByType( playerIndex, 'Tied', 1 );
            }
            // Tie #1 time?
            else if (RDat.Rec[mapIndex].PSRL[0].SRT == playTime)
            {
                completion.Outcome = LCO_RecordTie;
                completion.Rank = 1;
                BroadcastFinishMessage(player, completion);

                PDat.AddExperience( self, playerIndex, EXP_TiedRecord + numObjectives );
                PDatManager.ProgressAchievementByType( playerIndex, 'Tied', 1 );
            }
            // Failed record
            else
            {
                completion.TimeDelta = -finishDiff;
                BroadcastFinishMessage(player, completion);

                if( client.BTWage > 0 )
                {
                    BTServer_SoloMode(CurMode).WageFailed( client, client.BTWage );
                }
            }
        }
    }
    // Player has set his/her first personal record.
    else
    {
        playerRecordIndex = RDat.OpenRecordSlot( RDat.Rec[mapIndex].PSRL, playTime );
        RDat.Rec[mapIndex].PSRL[playerRecordIndex].PLs = playerId;
        NotifyMapVoteProgressChanged(playerId);
        PDat.AddExperience( self, playerIndex, EXP_FirstRecord + numObjectives );

        // Update the total set of solo records here because UpdateLevelReplicationState() is only called for visible records.
        myLevel.NumRecords = RDat.Rec[mapIndex].PSRL.Length;
        if( myLevel.LockedLevel != none )
        {
            Level.Game.BroadcastLocalized( player, class'BTLevelUnlockedMessage', 0, none, player.PlayerReplicationInfo, myLevel.LockedLevel );
        }
        hasImprovised = true;
    }

    // Somebody improved his or her time.
    if( hasImprovised )
    {
        // Remove player's old time.
        if (GhostManager != none)
            GhostManager.RetirePlayback(RDat.Rec[mapIndex].TMN, playerIndex + 1);
        newSoloRecord = RDat.Rec[mapIndex].PSRL[playerRecordIndex];
        // This time has its own recording. The saver sets the flag after the package is written.
        newSoloRecord.Flags = newSoloRecord.Flags & ~0x08;
        newSoloRecord.RecordedAt = GetCurrentTimestamp();
        newSoloRecord.ExtraPoints = xp;
        newSoloRecord.ObjectivesCount = numObjectives;
        // Keep the run's count independent from RFLAG_CP, which retains its existing eligibility meaning.
        newSoloRecord.CheckpointUses = checkpointRespawns;
        if (bUsedPersonalCheckpoint)
        {
            newSoloRecord.Flags = newSoloRecord.Flags | 0x01/**RFLAG_CP*/;
        }
        else
        {
            newSoloRecord.Flags = newSoloRecord.Flags & ~0x01/**RFLAG_CP*/;
        }

        // Remove and insert record into its new index.
        previousSlot = playerRecordIndex;
        RDat.Rec[mapIndex].PSRL.Remove( playerRecordIndex, 1 );
        playerRecordIndex = RDat.OpenRecordSlot( RDat.Rec[mapIndex].PSRL, playTime );
        RDat.Rec[mapIndex].PSRL[playerRecordIndex] = newSoloRecord;

        SetSoloRecordTime( player, mapIndex, playerRecordIndex, playTime );
        if (Ranks != none) {
            if (bFirstRecord) {
                previousSlot = -1;
            }
            Clock(elapsed);
            Ranks.RecordChanged(mapIndex, playerRecordIndex, previousSlot);
            UnClock(elapsed);
            ReportSlowWork("ranking update", elapsed);
            newSoloRecord.Points = Ranks.GetPointsForTime(mapIndex, playTime);
            client.SoloRank = playerRecordIndex + 1;
        }
        if (bFirstRecord) {
            PDat.AppendCachedRecord(playerIndex, mapIndex, playerRecordIndex);
            AchievementsManager.ProgressDistinctMapRecordAchievements(self, playerIndex, mapIndex);
        }
        Clock(elapsed);
        Medals.AwardPersonalBest(mapIndex, playerRecordIndex, bWasRanked);
        UnClock(elapsed);
        ReportSlowWork("medal award", elapsed);
        ghostEventId = class'BTDiscordUtils'.static.NotifyRecord(self, mapIndex, playerRecordIndex, playerIndex, playTime, previousRecordTime);
        if (AchievementsManager.TestMapTrigger(mapAchievementId, playTime)) {
            AwardMapAchievement(player, mapAchievementId);
        }
        recordMedals = class'BTMedals'.static.GetDisplayMask(RDat, mapIndex, playerRecordIndex);
        newMedals = byte(recordMedals & ~oldMedals);
        if (bDebugMode) {
            Log("Completion feedback for" @ playerId @ "map" @ mapIndex
                @ "rank" @ playerRecordIndex + 1 @ "ranked" @ RDat.IsRankedMap(mapIndex)
                @ "previous medals" @ oldMedals @ "new medals" @ newMedals, Name);
        }
        completion.Rank = class'BTMedals'.static.GetTimeRank(RDat, mapIndex, playerRecordIndex);
        if (RecentRecordsManager != none) {
            AddRecentRecord(mapIndex, playerRecordIndex, playerIndex, completion.Rank, playTime, previousLeadTime, previousRecordTime);
        }
        if (previousRank > 0) {
            completion.RankGain = previousRank - completion.Rank;
        }
        completion.MedalMask = recordMedals;
        completion.NewMedals = newMedals;
        if (newMedals != 0) {
            completion.MedalTotal = Medals.GetPlayerMedalTotal(playerIndex);
        } else {
            completion.Medal = Medals.GetMedalForTime(mapIndex, playerRecordIndex, playTime);
        }
        ++PDat.Player[playerIndex].PersonalBestsSet;
        client.PersonalMedalMask = recordMedals;
        client.ClientSetPersonalTime( playTime );

        if (GhostManager != none && GhostManager.Saver != none && playTime <= 1800.00) {
            GhostManager.Saver.QueueGhost(player, playerIndex, mapIndex, playTime, ghostEventId, newSoloRecord.RecordedAt);
        }

        if (newSoloRecord.Points >= 1000.00) {
            PDatManager.ProgressAchievementByID(playerIndex, 'points_0');
            if (newSoloRecord.Points >= 1100.00) PDatManager.ProgressAchievementByID(playerIndex, 'points_1');
            if (newSoloRecord.Points >= 1200.00) PDatManager.ProgressAchievementByID(playerIndex, 'points_2');
            if (newSoloRecord.Points >= 1300.00) PDatManager.ProgressAchievementByID(playerIndex, 'points_3');
        }

        if( Store != none && Store.Teams.Length > 0 )
        {
            storeTeamIndex = Store.FindPlayerTeam( client );
            if( storeTeamIndex != -1 )
            {
                Store.AddPointsForTeam( self, client, storeTeamIndex, 1*(numObjectives*PointsPerObjective) );
                Level.Game.Broadcast( self, player.GetHumanReadableName() @ "scored" @ 1*(numObjectives*PointsPerObjective) @ "points for team" @ Store.Teams[storeTeamIndex].Name );
                PDat.GiveCurrencyPoints( self, client.PlayerIndex, 2 );
            }
            else
            {
                SendErrorMessage( player, "You haven't voted for a team! Please vote a team to get extra rewards!" );
            }
        }

        if( playerRecordIndex == 0 ) // This is the best one of all...
        {
            bNewTopRecord = 1;
            completion.Outcome = LCO_NewRecord;
            completion.Medal = 8;

            FullLog( "*** New Best Solo Speed-Record ***" );
            if (oldTopTime > playTime) {
                finishDiff = oldTopTime - playTime;
                completion.TimeDelta = -finishDiff;

                if( finishDiff <= 0.10f )
                    BroadcastAnnouncement( AnnouncementRecordImprovedVeryClose );
                else if( finishDiff <= 1.0f )
                    BroadcastAnnouncement( AnnouncementRecordImprovedClose );
                else BroadcastAnnouncement( AnnouncementRecordHijacked );

                // Check avoids to print a message if the record owner beated his own record!
                wasHijacked = RDat.Rec[mapIndex].PSRL.Length > 1 && playerId != RDat.Rec[mapIndex].PSRL[1].PLs;
                if( wasHijacked )
                {
                    BroadcastAnnouncement( AnnouncementRecordHijacked );

                    // Robin Hood
                    PDatManager.ProgressAchievementByType( playerIndex, 'StealRecord', 1 );

                    RDat.Rec[mapIndex].TMFailures = 0;
                    ++ RDat.Rec[mapIndex].TMHijacks;    // Amount of times this record has been hijacked.
                    ++ PDat.Player[playerIndex].PLHijacks;    // Amount of records this player has hijacked in total.
                }
                else
                {
                    if( finishDiff <= 0.10f )
                        BroadcastAnnouncement( AnnouncementRecordImprovedVeryClose );
                    else if( finishDiff <= 1.0f )
                        BroadcastAnnouncement( AnnouncementRecordImprovedClose );
                }

                if( RDat.Rec[mapIndex].TMFailures >= 50 ) PDatManager.ProgressAchievementByID( playerIndex, 'records_2' );
                if( RDat.Rec[mapIndex].TMFailures >= 250 ) PDatManager.ProgressAchievementByID( playerIndex, 'records_2_250' );
                if( RDat.Rec[mapIndex].TMFailures >= 500 ) PDatManager.ProgressAchievementByID( playerIndex, 'records_2_500' );
            }
            else    // 1st time record
            {
                RDat.Rec[mapIndex].TMFailures = 0;
                BroadcastAnnouncement( AnnouncementRecordSet );
            }

            myLevel.TopTime = playTime;
            if( client.BTWage > 0 )
            {
                BTServer_SoloMode(CurMode).WageSuccess( client, client.BTWage );
            }

            if( !bDontEndGameOnRecord )
            {
                MRI.RecordState = RS_Succeed;
                UpdateEndMsg("Completed" @ completion.LevelName);
                BroadcastFinishMessage(player, completion);
                if (CheckPointHandler != none) {
                    CheckPointHandler.RemoveSavedCheckPoint(player, false, true);
                }
                return true;
            }
            else
            {
                BroadcastFinishMessage(player, completion);
            }
        }
        else
        {
            completion.Outcome = LCO_PersonalBest;
            completion.TimeDelta = -finishDiff;
            BroadcastFinishMessage(player, completion);

            if( client.BTWage > 0 )
            {
                if( playerRecordIndex+1 < RDat.Rec[mapIndex].PSRL.Length )
                {
                    BTServer_SoloMode(CurMode).WageSuccess( client, client.BTWage );
                }
                else
                {
                    BTServer_SoloMode(CurMode).WageFailed( client, client.BTWage );
                }
            }
        }
    }

    if( CheckPointHandler != none )
    {
        CheckPointHandler.RemoveSavedCheckPoint(player, false, true);
    }
    return hasImprovised;
}

private function bool SubmitDisconnectedPlayerTime(
    BTStructs.sPlayerReference contributor,
    BTClient_LevelReplication myLevel,
    float playTime,
    optional out byte bNewTopRecord,
    optional float previousLeadTime)
{
    local BTServer_RecordsData.sSoloRecord newSoloRecord;
    local bool bFirstRecord, bWasRanked, bWasHijacked;
    local int mapIndex, playerIndex, playerId, playerRecordIndex, previousSlot;
    local int numObjectives, previousRank, recordRank;
    local byte oldMedals;
    local float previousRecordTime, oldTopTime, finishDiff;
    local name mapAchievementId;
    local float elapsed;

    mapIndex = myLevel.MapIndex;
    playerIndex = contributor.PlayerIndex;
    playerId = contributor.PlayerId;
    numObjectives = contributor.Objectives + contributor.FinalObjectives;
    if (bSoloMap && !bKeyMap && !bGroupMap) {
        numObjectives = 1;
    }

    FullLog("Processing round record for" @ PDat.Player[playerIndex].PLNAME @ playTime
        @ myLevel.GetFullName(CurrentMapName));
    if (RDat.Rec[mapIndex].PSRL.Length > 0) {
        oldTopTime = RDat.Rec[mapIndex].PSRL[0].SRT;
        if (previousLeadTime <= 0.0) {
            previousLeadTime = oldTopTime;
        }
    }

    ++PDat.Player[playerIndex].PLSF;
    ++RDat.Rec[mapIndex].TMFinish;
    CurMode.PlayerCompletedMapForPlayerIndex(playerIndex, playTime);
    AchievementsManager.ProgressMapTierCompletion(self, playerIndex, mapIndex);

    bWasRanked = RDat.IsRankedMap(mapIndex);
    playerRecordIndex = RDat.FindRecordSlot(mapIndex, playerId);
    bFirstRecord = playerRecordIndex == -1;
    if (bFirstRecord) {
        playerRecordIndex = RDat.OpenRecordSlot(RDat.Rec[mapIndex].PSRL, playTime);
        RDat.Rec[mapIndex].PSRL[playerRecordIndex].PLs = playerId;
        NotifyMapVoteProgressChanged(playerId);
        PDat.AddExperience(self, playerIndex, EXP_FirstRecord + numObjectives);
        myLevel.NumRecords = RDat.Rec[mapIndex].PSRL.Length;
    } else {
        previousRecordTime = RDat.Rec[mapIndex].PSRL[playerRecordIndex].SRT;
        oldMedals = class'BTMedals'.static.GetDisplayMask(RDat, mapIndex, playerRecordIndex);
        if (previousRecordTime <= playTime) {
            ++RDat.Rec[mapIndex].TMFailures;
            if (previousRecordTime == playTime || RDat.Rec[mapIndex].PSRL[0].SRT == playTime) {
                PDat.AddExperience(self, playerIndex, EXP_TiedRecord + numObjectives);
                PDatManager.ProgressAchievementByType(playerIndex, 'Tied', 1);
            }
            return false;
        }

        previousRank = class'BTMedals'.static.GetTimeRank(RDat, mapIndex, playerRecordIndex);
        PDat.AddExperience(self, playerIndex, EXP_ImprovedRecord + numObjectives);
    }

    if (GhostManager != none)
        GhostManager.RetirePlayback(RDat.Rec[mapIndex].TMN, playerIndex + 1);
    newSoloRecord = RDat.Rec[mapIndex].PSRL[playerRecordIndex];
    newSoloRecord.Flags = newSoloRecord.Flags & ~0x08;
    newSoloRecord.RecordedAt = GetCurrentTimestamp();
    newSoloRecord.ExtraPoints = 0;
    newSoloRecord.ObjectivesCount = numObjectives;
    newSoloRecord.CheckpointUses = contributor.CheckpointUses;
    if (RoundSession.IsCheckpointRound()) {
        newSoloRecord.Flags = newSoloRecord.Flags | 0x01/**RFLAG_CP*/;
    } else {
        newSoloRecord.Flags = newSoloRecord.Flags & ~0x01/**RFLAG_CP*/;
    }

    previousSlot = playerRecordIndex;
    RDat.Rec[mapIndex].PSRL.Remove(playerRecordIndex, 1);
    playerRecordIndex = RDat.OpenRecordSlot(RDat.Rec[mapIndex].PSRL, playTime);
    RDat.Rec[mapIndex].PSRL[playerRecordIndex] = newSoloRecord;
    SetSoloRecordTime(none, mapIndex, playerRecordIndex, playTime);
    if (Ranks != none) {
        if (bFirstRecord) {
            previousSlot = -1;
        }
        Clock(elapsed);
        Ranks.RecordChanged(mapIndex, playerRecordIndex, previousSlot);
        UnClock(elapsed);
        ReportSlowWork("ranking update", elapsed);
    }
    if (bFirstRecord) {
        PDat.AppendCachedRecord(playerIndex, mapIndex, playerRecordIndex);
        AchievementsManager.ProgressDistinctMapRecordAchievements(self, playerIndex, mapIndex);
    }
    Clock(elapsed);
    Medals.AwardPersonalBest(mapIndex, playerRecordIndex, bWasRanked);
    UnClock(elapsed);
    ReportSlowWork("medal award", elapsed);
    class'BTDiscordUtils'.static.NotifyRecord(self, mapIndex, playerRecordIndex, playerIndex, playTime, previousRecordTime);
    if (AchievementsManager.TestMapTrigger(mapAchievementId, playTime)) {
        AwardMapAchievementForPlayerIndex(playerIndex, mapAchievementId);
    }
    recordRank = class'BTMedals'.static.GetTimeRank(RDat, mapIndex, playerRecordIndex);
    if (RecentRecordsManager != none) {
        AddRecentRecord(mapIndex, playerRecordIndex, playerIndex, recordRank, playTime,
            previousLeadTime, previousRecordTime);
    }
    ++PDat.Player[playerIndex].PersonalBestsSet;

    if (Ranks != none && RDat.Rec[mapIndex].PSRL[playerRecordIndex].Points >= 1000.00) {
        PDatManager.ProgressAchievementByID(playerIndex, 'points_0');
        if (RDat.Rec[mapIndex].PSRL[playerRecordIndex].Points >= 1100.00) PDatManager.ProgressAchievementByID(playerIndex, 'points_1');
        if (RDat.Rec[mapIndex].PSRL[playerRecordIndex].Points >= 1200.00) PDatManager.ProgressAchievementByID(playerIndex, 'points_2');
        if (RDat.Rec[mapIndex].PSRL[playerRecordIndex].Points >= 1300.00) PDatManager.ProgressAchievementByID(playerIndex, 'points_3');
    }

    if (playerRecordIndex == 0) {
        bNewTopRecord = 1;
        if (oldTopTime > playTime) {
            finishDiff = oldTopTime - playTime;
            if (finishDiff <= 0.10f) {
                BroadcastAnnouncement(AnnouncementRecordImprovedVeryClose);
            } else if (finishDiff <= 1.0f) {
                BroadcastAnnouncement(AnnouncementRecordImprovedClose);
            } else {
                BroadcastAnnouncement(AnnouncementRecordHijacked);
            }

            bWasHijacked = RDat.Rec[mapIndex].PSRL.Length > 1
                && playerId != RDat.Rec[mapIndex].PSRL[1].PLs;
            if (bWasHijacked) {
                PDatManager.ProgressAchievementByType(playerIndex, 'StealRecord', 1);
                RDat.Rec[mapIndex].TMFailures = 0;
                ++RDat.Rec[mapIndex].TMHijacks;
                ++PDat.Player[playerIndex].PLHijacks;
            }
            if (RDat.Rec[mapIndex].TMFailures >= 50) PDatManager.ProgressAchievementByID(playerIndex, 'records_2');
            if (RDat.Rec[mapIndex].TMFailures >= 250) PDatManager.ProgressAchievementByID(playerIndex, 'records_2_250');
            if (RDat.Rec[mapIndex].TMFailures >= 500) PDatManager.ProgressAchievementByID(playerIndex, 'records_2_500');
        } else {
            RDat.Rec[mapIndex].TMFailures = 0;
            BroadcastAnnouncement(AnnouncementRecordSet);
        }

        myLevel.TopTime = playTime;
        if (!bDontEndGameOnRecord) {
            MRI.RecordState = RS_Succeed;
            UpdateEndMsg("Completed" @ myLevel.GetLevelName());
        }
    }

    return true;
}

// Process end game for regular trials, PC = instigator.
final private function ProcessRegularEnd( PlayerController PC, BTClient_LevelReplication myLevel )
{
    local int i;
    local array<BTStructs.sPlayerReference> contributors;
    local BTClient_ClientReplication CR;
    local byte inNewTopRecord;
    local bool isDirty;
    local float playTime, previousLeadTime;

    if (!RoundSession.TryClaimRegularCompletion()) {
        FullLog("Ignoring duplicate map completion submission for" @ CurrentMapName);
        return;
    }

    playTime = Level.TimeSeconds - MRI.MatchStartTime;
    previousLeadTime = GetDisplacedLeadTime(myLevel.MapIndex, playTime);

    contributors = GetBestPlayers(PC);
    for( i = 0; i < contributors.Length; ++ i )
    {
        CR = none;
        if (contributors[i].Player != none) {
            CR = GetRep(contributors[i].Player);
        }
        if (SubmitPlayerTime(
            contributors[i].Player,
            CR,
            myLevel,
            playTime,
            0,
            inNewTopRecord,
            previousLeadTime,
            contributors[i]))
        {
            isDirty = true;
            if (contributors[i].Player != none) {
                CurMode.ProcessPlayerRecord(contributors[i].Player, CR, myLevel, playTime);
            }
        }
    }

    if (isDirty) {
        RecordDisplacedLeads(myLevel.MapIndex, previousLeadTime);
        RDatManager.MarkDirty();
        UpdateLevelReplicationState( myLevel.MapIndex );
    }

    if (inNewTopRecord == 0)
    {
        MRI.RecordState = RS_Failure;

        if( playTime < (myLevel.TopTime+90) )
            BroadcastAnnouncement( AnnouncementRecordAlmost );
        else BroadcastAnnouncement( AnnouncementRecordFailed );
    }
}

private function float GetDisplacedLeadTime(int mapIndex, float playTime)
{
    local float bestTime;

    if (mapIndex >= 0 && mapIndex < RDat.Rec.Length
        && RDat.Rec[mapIndex].PSRL.Length > 0) {
        bestTime = RDat.Rec[mapIndex].PSRL[0].SRT;
        if (bestTime > playTime) {
            return bestTime;
        }
    }
    return 0.0;
}

private function RecordDisplacedLeads(int mapIndex, float previousLeadTime)
{
    local BTServer_RecentRecordsData.sLostRecord record;
    local int i, playerId, count;
    local float newLeadTime;
    local float elapsed;

    if (previousLeadTime <= 0.0) {
        return;
    }

    newLeadTime = RDat.Rec[mapIndex].PSRL[0].SRT;
    if (newLeadTime >= previousLeadTime) {
        return;
    }

    Clock(elapsed);

    // Read the final table so teammates who set the new best stay in first place.
    count = RDat.Rec[mapIndex].PSRL.Length;
    while (i < count && RDat.Rec[mapIndex].PSRL[i].SRT < previousLeadTime) {
        ++i;
    }
    if (i == count || RDat.Rec[mapIndex].PSRL[i].SRT != previousLeadTime) {
        return;
    }

    record.MapName = RDat.Rec[mapIndex].TMN;
    record.NewHolderId = RDat.Rec[mapIndex].PSRL[0].PLs;
    record.TimeGained = previousLeadTime - newLeadTime;
    while (i < count && RDat.Rec[mapIndex].PSRL[i].SRT == previousLeadTime) {
        playerId = RDat.Rec[mapIndex].PSRL[i].PLs;
        if (playerId > 0 && playerId <= PDat.Player.Length) {
            if (RecentRecordsManager != none) {
                RecentRecordsManager.AddLostRecord(playerId, record);
            }
            if (record.NewHolderId > 0 && record.NewHolderId <= PDat.Player.Length) {
                class'BTDiscordUtils'.static.NotifyRecord(self, mapIndex, 0, record.NewHolderId - 1,
                    newLeadTime, 0, playerId, previousLeadTime);
            }
        }
        ++i;
    }
    UnClock(elapsed);
    ReportSlowWork("displaced lead processing", elapsed);
}

private function QueryRecentTopRecords(out array<string> records, int limit)
{
    local int i;
    local array<BTClient_ClientReplication.sRecentRecordRow> recent;

    records.Length = 0;
    if (RecentRecordsManager == none) {
        return;
    }

    RecentRecordsManager.GetRecentTopRecords(recent, limit);
    records.Length = recent.Length;
    for (i = 0; i < recent.Length; ++i) {
        records[i] = recent[i].MapName @ class'BTClient_Interaction'.default.TimePrimaryColor
            $ TimeToStr(recent[i].RecordTime) $ cWhite @ "by" @ class'HUD'.default.GoldColor
            $ recent[i].PlayerName;
    }
}

// Team-Trial Method
// Get the best players of the current game
final function array<BTStructs.sPlayerReference> GetBestPlayers(optional PlayerController finalScorer)
{
    return RoundSession.GetBestPlayers(finalScorer);
}

// Objective score = 50 points, Final objective score = 20 points, DestroyedVehciles score = 30 points, W/e goals such as on britishbulldog = 10 points.
static final function int GetPlayerScore( PlayerController C )                              // .:..:
{
    local ASPlayerReplicationInfo Teh;

    Teh = ASPlayerReplicationInfo(C.PlayerReplicationInfo);
    return (Teh.DisabledObjectivesCount*50) + (Teh.DisabledFinalObjective*20);
}

static final function int GetPlayerObjectives( PlayerController PC )
{
    local ASPlayerReplicationInfo ASPRI;

    ASPRI = ASPlayerReplicationInfo(PC.PlayerReplicationInfo);
    if( ASPRI != None )
        return ASPRI.DisabledObjectivesCount+ASPRI.DisabledFinalObjective;

    return 0;
}

function bool CheckReplacement( Actor Other, out byte bSuperRelevant )
{
    local BTServer_NotifyLogin NL;
    local BTClient_ClientReplication CR;
    local BTServer_NameUpdateDelay NUD;
    local int i;

    if( UTServerAdminSpectator(Other) != none )
    {
        WebAdminActor = UTServerAdminSpectator(Other);
        if( WebAdminActor.PlayerReplicationInfo != none )
        {
            WebAdminActor.PlayerReplicationInfo.bBot = True;
            WebAdminActor.PlayerReplicationInfo.bOnlySpectator = false;
            WebAdminActor.PlayerReplicationInfo.bAdmin = true;
        }
        return true;
    }
    else if( PlayerController(Other) != none )
    {
        // Skip bots etc
        if( !PlayerController(Other).bIsPlayer )
            return true;

        NL = Spawn( Class'BTServer_NotifyLogin', self );
        NL.Player = PlayerController(Other);
        return true;
    }
    else if( PlayerReplicationInfo(Other) != none )
    {
        if( PlayerController(Other.Owner) != none && PlayerController(Other.Owner).bIsPlayer )
        {
            CR = Spawn( Class'BTClient_ClientReplication', Other.Owner );
            CR.MRI = MRI;
            if (ModeIsTrials() && DeathMatch(Level.Game) != none && DeathMatch(Level.Game).MaxLives == 0) {
                CR.bBriefingSpawnPending = true;
                PlayerReplicationInfo(Other).bOutOfLives = true;
            }

            CR.OnRequestAchievementCategories = InternalOnRequestAchievementCategories;
            CR.OnRequestAchievementsByCategory = InternalOnRequestAchievementsByCategory;
            CR.OnSetPersonalTitle = InternalOnSetPersonalTitle;
            CR.OnRequestPersonalTitles = InternalOnRequestPersonalTitles;
            CR.OnRequestAchievementSummary = InternalOnRequestAchievementSummary;
            CR.OnRequestCompetitorStats = InternalOnRequestCompetitorStats;
            CR.OnRequestTrialBriefing = InternalOnRequestTrialBriefing;
            CR.OnRequestMedalTarget = MedalTarget.Request;
            if (RecentRecordsManager != none) {
                CR.OnQueryRecentRecords = RecentRecordsManager.QueryRecentRecords;
            }
            CR.OnMedalTargetAction = MedalTarget.Act;
            CR.OnFinishTrialBriefing = InternalOnFinishTrialBriefing;
            CR.OnPlayBriefingTrial = InternalOnPlayBriefingTrial;
            CR.OnRequestPlayerCurrency = InternalOnRequestPlayerCurrency;
            CR.OnRequestPlayerItems = InternalOnRequestPlayerItems;
            CR.OnSetPlayerItemEquipped = PDatManager.SetItemEquipped;
            CR.OnUnequipAllPlayerItems = PDatManager.UnequipAllItems;
            CR.OnRequestStoreItems = InternalOnRequestStoreItems;
            CR.NextReplicationInfo = PlayerReplicationInfo(Other).CustomReplicationInfo;
            PlayerReplicationInfo(Other).CustomReplicationInfo = CR;
        }
        return true;
    }
    else if( Other.IsA('UTComp_PRI') )
    {
        if( PlayerController(Other.Owner) != none && PlayerController(Other.Owner).bIsPlayer )
        {
            NUD = Spawn( Class'BTServer_NameUpdateDelay', self );
            NUD.Client = PlayerController(Other.Owner);
            NUD.SetTimer( 5.0, false );
        }
        return true;
    }
    else if( WebServer(Other) != none )
    {
        if( WebServer(Other).bEnabled )
        {
            for( i = 0; i < 10; ++ i )
            {
                if( WebServer(Other).Applications[i] == "" )
                {
                    WebServer(Other).Applications[i] = string(class'BTAdmin');
                    WebServer(Other).ApplicationPaths[i] = "/BTAdmin";
                    break;
                }
            }
        }
        return true;
    }
    else if( CTFFlag(Other) != none )
    {
        ResembleFlag( CTFFlag(Other ) );
        return true;
    }
    return true;
}

// BunyMode
final function ResembleFlag( CTFFlag flag )
{
    local BTFlagResemblance resemblance;

    FullLog( "Resembling flag:" @ flag );
    if( BTBunny_FlagRed(flag) != none || BTBunny_FlagBlue(flag) != none )
        return;

    // The original flag shall not be touchable.
    flag.SetCollision( false, false, false );
    resemblance = Spawn( class'BTFlagResemblance', self,, flag.Location, flag.Rotation );
    resemblance.ResemblantFlag = flag;
    resemblance.SetCollisionSize( flag.CollisionRadius, flag.CollisionHeight );
}

private function UpdatePlayerCountry( PlayerController player, int playerIndex )
{
    local string ipStr;

    ipStr = class'BTUtils'.static.ParseIp( player.GetPlayerNetworkAddress() );
    if( PDat.Player[playerIndex].LastIpAddress != ipStr || PDat.Player[playerIndex].IpCountry == "" )
    {
        QueryPlayerCountry( playerIndex, ipStr );
    }
}

// Login activity is live only. Never replay old logins from the persistent record outbox.
private function ReportOnlineSession(string guid, int playerIndex, optional bool closing)
{
    local BTDiscordRecordNotifier request;
    local string key, serverTitle, fields;

    key = class'BTOnlineService'.default.RecordServerKey;
    if (key == "" || !class'BTOnlineService'.default.bSubmitRecords
        || !class'BTOnlineService'.static.IsConfigured() || !class'BTDiscordAuth'.static.IsHex(guid, 32))
        return;

    if (Level.Game.GameReplicationInfo != none)
        serverTitle = Level.Game.StripColor(Level.Game.GameReplicationInfo.ServerName);
    if (serverTitle == "")
        serverTitle = "UT2004";
    fields = "&server_key=" $ class'BTOnlineService'.static.EncodeField(key, 128)
        $ "&server=" $ class'BTOnlineService'.static.EncodeField(serverTitle, 128)
        $ "&guid=" $ guid $ "&hours=" $ Max(0, int(PDat.Player[playerIndex].PlayHours * 100.0));
    if (closing)
    {
        // Snapshot the group rating after this player's pending record writes.
        if (RecordOutbox != none)
            RecordOutbox.Enqueue("kind=logout" $ fields);
        return;
    }
    request = Spawn(class'BTDiscordRecordNotifier', self);
    if (request != none)
        request.Begin("kind=login" $ fields);
}

private final function RequestTrialsIdentity(PlayerController player, bool requestCode, optional bool copyCode, optional int knownPlayerId)
{
    local BTPlayerIdentityLink link;
    local int id;

    if (player == none)
        return;

    if (!class'BTOnlineService'.static.IsConfigured())
    {
        if (requestCode)
            player.ClientMessage("Trials linking needs a valid Host and ApiKey in BTOnlineService.");
        return;
    }

    if (class'BTOnlineService'.default.RecordServerKey == "")
    {
        if (requestCode)
            player.ClientMessage("Trials linking needs RecordServerKey in BTOnlineService.");

        return;
    }

    foreach AllActors(class'BTPlayerIdentityLink', link)
    {
        if (link.BelongsTo(player))
        {
            if (requestCode)
                link.RequestCode(copyCode);

            return;
        }
    }

    id = knownPlayerId;
    if (id <= 0) id = FastFindPlayerId(player);
    if (id <= 0)
    {
        if (requestCode)
            player.ClientMessage("Your Trials player identity is not ready. Rejoin the server and try again.");

        return;
    }

    link = Spawn(class'BTPlayerIdentityLink', self);
    if (link != none)
    {
        link.Begin(player, id);
        if (requestCode)
            link.RequestCode(copyCode);
    }
}

// A POST login means a connection has been established and that the player's guid has been retrieved.
final function NotifyPostLogin(PlayerController player, string playerGuid)
{
    local int playerId, playerIndex;
    local int loginDate;
    local BTClient_ClientReplication client;

    client = class'BTClient_ClientReplication'.static.GetCRI(player.PlayerReplicationInfo);
    if (client == none) {
        // Invalid client.
        Warn("Invalid client for login player" @ player.GetHumanReadableName());
        return;
    }

    FullLog("Initializing login for player" @ player.GetHumanReadableName());
    if (client.bBriefingSpawnPending) {
        class'BTTrialBriefing'.static.HoldSpawn(player);
    }

    loginDate = GetCurrentTimestamp();

    playerId = FindPlayerId(playerGuid);
    if (playerId == -1) {
        playerId = PDat.CreatePlayer(playerGuid, loginDate);
    }

    playerIndex = playerId - 1;

    // Ensure these are initialized as soon as possible.
    client.PlayerIndex = playerIndex;
    client.PlayerId = playerId;

    PDat.Player[playerIndex]._LastLoginTime = Level.TimeSeconds;
    if (class'BTUnixTime'.static.GetUnixDay(PDat.Player[playerIndex].LastPlayedAt)
        != class'BTUnixTime'.static.GetUnixDay(loginDate)) {
        PDat.RankingsDataStamp = "";
    }
    PDat.Player[playerIndex].LastPlayedAt = loginDate;
    ReportOnlineSession(playerGuid, playerIndex);
    if (Ranks != none) {
        Ranks.PlayerLoggedIn(playerIndex);
    }
    ++ PDat.Player[playerIndex].Played; // spam login? oh w/e

    RoundSession.RestorePlayerSession(player, playerId);
    ProcessPlayerLogin(player, playerIndex);

    InitClientReplication(player, client);
    RequestTrialsIdentity(player, false, false, playerId);

    PDatManager.MarkDirty();
}

private function ProcessPlayerLogin(PlayerController player, int playerIndex)
{
    local string ipStr;

    // Update record names, character etc
    UpdatePlayerStand(player, playerIndex, false);

    // Make a country query if the ip address has changed
    if (Level.NetMode != NM_Standalone && Class'BTHttpIpToCountry'.default.bEnabled) {
        ipStr = class'BTUtils'.static.ParseIp(player.GetPlayerNetworkAddress());
        if (PDat.Player[playerIndex].LastIpAddress != ipStr ||
            PDat.Player[playerIndex].IpCountry == "") {
            QueryPlayerCountry(playerIndex, ipStr);
        }
    }

    // Process these in login instead of logout, so the player can see them
    // Server love
    if( PDat.Player[playerIndex].PlayHours >= 10.00 )
    {
        PDatManager.ProgressAchievementByID( playerIndex, 'playtime_0' );
        if( PDat.Player[playerIndex].PlayHours >= 1000.00 )
        {
            PDatManager.ProgressAchievementByID( playerIndex, 'playtime_1' );
        }
    }
}

// Called for every player on logout or when the map is being reset (revoted)
private function ProcessPlayerLogout( PlayerController player )
{
    local int i;
    local float timeSpent;
    local int playerIndex;
    local BTClient_ClientReplication client;

    client = class'BTClient_ClientReplication'.static.GetCRI(player.PlayerReplicationInfo);
    if (client == none) {
        // Maybe left before the client was properly initialized. (server travel?)
        return;
    }

    if (client.PlayingLevel != none) {
        client.PlayingLevel.PlayerLeaveLevel(client);
    }

    if (!Level.bLevelChange) {
        if (GhostManager != none) {
            GhostManager.KillGhostFor( player );
            // Kill all the level ghosts if this meant that the level is now empty of players.
            GhostManager.RemoveEmptyLevelGhosts(client.PlayingLevel, player);
        }
        if (RecentRecordsManager != none) {
            RecentRecordsManager.RemoveSubscriber(client);
            client.OnQueryRecentRecords = none;
        }
    }

    if (CheckPointHandler != none) {
        CheckPointHandler.SavePlayerCheckpoint(player, true);
        CheckPointHandler.ClearPractice(player);
        CheckPointHandler.ClearStaleStart(player);
    }

    // Use find by hash, because the PlayerReplicationInfos are destroyed on ServerTravel!
    playerIndex = client.PlayerIndex;
    if( playerIndex == -1 )
    {
        // Maybe left before the client was properly initialized. (server travel?)
        return;
    }

    timeSpent = (Level.TimeSeconds - PDat.Player[playerIndex]._LastLoginTime) / 60.0 / 60.0;
    PDat.Player[playerIndex]._LastLoginTime = Level.TimeSeconds;

    PDat.Player[playerIndex].PlayHours += timeSpent;
    PDat.Player[playerIndex].LastKnownRank = GetOverallPlayerRank(playerIndex) - 1;
    PDat.Player[playerIndex].LastKnownPoints = PDat.Player[playerIndex].PLPoints[0]; // 0 = all time
    ReportOnlineSession(PDat.Player[playerIndex].PLID, playerIndex, true);

    if( PDat.HasItem( playerIndex, "exp_bonus_1", i ) )
    {
        PDat.Player[playerIndex].Inventory.BoughtItems[i].RawData = string(float(PDat.Player[playerIndex].Inventory.BoughtItems[i].RawData) + timeSpent);
        if( float(PDat.Player[playerIndex].Inventory.BoughtItems[i].RawData) >= 4.00f )
        {
            PDatManager.SilentRemoveItem( playerIndex, "exp_bonus_1" );
        }
    }

    if( PDat.HasItem( playerIndex, "exp_bonus_2", i ) )
    {
        PDat.Player[playerIndex].Inventory.BoughtItems[i].RawData = string(float(PDat.Player[playerIndex].Inventory.BoughtItems[i].RawData) + timeSpent);
        if( float(PDat.Player[playerIndex].Inventory.BoughtItems[i].RawData) >= 24.00f )
        {
            PDatManager.SilentRemoveItem( playerIndex, "exp_bonus_2" );
        }
    }

    if( PDat.HasItem( playerIndex, "cur_bonus_1", i ) )
    {
        PDat.Player[playerIndex].Inventory.BoughtItems[i].RawData = string(float(PDat.Player[playerIndex].Inventory.BoughtItems[i].RawData) + timeSpent);
        if( float(PDat.Player[playerIndex].Inventory.BoughtItems[i].RawData) >= 24.00f )
        {
            PDatManager.SilentRemoveItem( playerIndex, "cur_bonus_1" );
        }
    }

    if( PDat.HasItem( playerIndex, "drop_bonus_1", i ) )
    {
        PDat.Player[playerIndex].Inventory.BoughtItems[i].RawData = string(float(PDat.Player[playerIndex].Inventory.BoughtItems[i].RawData) + timeSpent);
        if( float(PDat.Player[playerIndex].Inventory.BoughtItems[i].RawData) >= 24.00f )
        {
            PDatManager.SilentRemoveItem( playerIndex, "drop_bonus_1" );
        }
    }
}

function NotifyLogout( Controller Exiting )
{
    class'BTDiscordUtils'.static.NotifyLogout(self, PlayerController(Exiting));
    if (ParticipationTracker != none)
        ParticipationTracker.Leave(Exiting);
    super.NotifyLogout( exiting );

    if( Exiting.PlayerReplicationInfo != none && !Level.bLevelChange
        && Exiting.bIsPlayer && !Exiting.PlayerReplicationInfo.bBot )
    {
        if (Exiting.IsA('PlayerController')) {
            RoundSession.RecordPlayerDisconnected(PlayerController(Exiting));
            ProcessPlayerLogout(PlayerController(Exiting));
        }

        // Because GameInfo does not broadcast a left game message for spectators.
        if( Exiting.PlayerReplicationInfo.bOnlySpectator && Level.NetMode != NM_Standalone )
        {
            Level.Game.BroadcastLocalizedMessage(Level.Game.GameMessageClass, 4, Exiting.PlayerReplicationInfo);
        }
    }

    if( Level.NetMode == NM_Standalone )
    {
        SaveAll(true);
    }
}

function ModifyLogin(out string Portal, out string Options)
{
    Super.ModifyLogin(Portal,Options);
    Level.Game.bWelcomePending = true;
}

final function FullLog( coerce string Print )
{
    // Suppress=MutBestTimes
    Log( Print, Name );

    if( bDebugMode )
        Level.Game.Broadcast( Self, Class'HUD'.Default.TurqColor$Name$":"@Print );
    else if( bShowDebugLogToWebAdmin && WebAdminActor != None )
        WebAdminActor.ClientMessage( Class'HUD'.Default.TurqColor$Print );
}

// Deprecated: Returns the player's PlayerId (one based: PlayerIndex + 1)
final function int FindPlayerSlot( string playerGuid )
{
    return FindPlayerId(playerGuid);
}

// Returns the player's PlayerId (one based: PlayerIndex + 1)
// Fallback for legacy data, where indices were stored as index + 1, we now refer to these as a PlayerId.
final function int FindPlayerId( string playerGuid )
{
    local int i;

    i = FindPlayerIndex(playerGuid);
    if (i != -1) {
        return i + 1; // id
    }

    return -1;
}

// Returns the player's PlayerIndex (zero based), if any
final function int FindPlayerIndex( string playerGuid )
{
    local int i, j;

    if (playerGuid == "") {
        return -1;
    }

    j = PDat.Player.Length;
    for( i = 0; i < j; ++ i )
    {
        if( PDat.Player[i].PLID ~= playerGuid )
            return i;
    }
    return -1;
}

// Deprecated: Returns the player's PlayerId (one based: PlayerIndex + 1)
final function int FastFindPlayerSlot( PlayerController player )
{
    return FastFindPlayerId(player);
}

// Returns the player's PlayerId (one based: PlayerIndex + 1)
// Fallback for legacy data, where indices were stored as index + 1, we now refer to these as a PlayerId.
final function int FastFindPlayerId( PlayerController player )
{
    local BTClient_ClientReplication CRI;

    CRI = GetRep( player );
    if( CRI != None && CRI.PlayerId > 0 )
    {
        return CRI.PlayerId;
    }
    return FindPlayerId( player.GetPlayerIDHash() );
}

// Returns the player's PlayerIndex (zero based)
final function int FastFindPlayerIndex( PlayerController player )
{
    local BTClient_ClientReplication CRI;

    CRI = GetRep( player );
    if( CRI != None && CRI.PlayerIndex >= 0 )
    {
        return CRI.PlayerIndex;
    }
    return -1;
}

// Update player account Name and character
// bUpdateScoreboard only set this to true after the BTClient_ClientReplication is initialized!
final function UpdatePlayerStand( PlayerController player, int playerIndex, Optional bool bUpdateScoreboard )
{
    local string s;

    if( player == None || player.PlayerReplicationInfo == None || MessagingSpectator(player) != None )
        return;

    if( playerIndex >= PDat.Player.Length || playerIndex < 0 )
    {
        FullLog( "UpdatePlayerStand::playerIndex is not valid!" );
        return;
    }

    PDat.Player[playerIndex].PLCHAR = player.PlayerReplicationInfo.CharacterName;
    // Try find the colored name
    s = Class'UTComp_PRIMock'.static.GetColoredName(player.PlayerReplicationInfo);
    if( s != "" && InStr( s, Chr( 0x1B ) ) != -1 )
    {
        PDat.Player[playerIndex].PLNAME = s$Class'HUD'.Default.WhiteColor;
        if( bUpdateScoreboard )
            UpdateScoreboard( player );

        return;
    }

    // Prevents the colored name from being overwritten
    if( %PDat.Player[playerIndex].PLNAME != %player.PlayerReplicationInfo.PlayerName )
    {
        PDat.Player[playerIndex].PLNAME = player.PlayerReplicationInfo.PlayerName$Class'HUD'.Default.WhiteColor;
        if( bUpdateScoreboard )
            UpdateScoreboard( player );
    }
}

final function QueryPlayerCountry( int playerIndex, string playerIp )
{
    local BTHttpIpToCountry ipToCountry;

    ipToCountry = Spawn( class'BTHttpIpToCountry', self );
    ipToCountry.OnCountryCodeReceived = InternalOnCountryCodeReceived;
    ipToCountry.GetCountryFromIp( playerIndex, playerIp );
}

function InternalOnCountryCodeReceived( BTHttpIpToCountry sender, string countryCode )
{
    local int playerIndex;

    playerIndex = sender.PlayerIndex;
    PDat.Player[playerIndex].LastIpAddress = sender.PlayerIp;
    PDat.Player[playerIndex].IpCountry = countryCode;

    if( bDebugIpToCountry )
    {
        bDebugIpToCountry = false;
        Log( "received IpToCountry data" @ PDat.Player[playerIndex].LastIpAddress @ PDat.Player[playerIndex].IpCountry );
    }
}

private function UpdateScoreboard( PlayerController player )
{
    local BTClient_ClientReplication myCR;

    if( !ModeIsTrials() )
    {
        return;
    }

    myCR = GetRep( player );
    // UpdateScoreboard can be called during initialization, before the CR becomes available.
    if( myCR == none || myCR.PlayerIndex == -1 )
        return;

    // Check if this player is the owner of the current ghost!
    if( GhostManager != none )
    {
        GhostManager.UpdateGhostsName( myCR.PlayerIndex, PDat.Player[myCR.PlayerIndex].PLName );
    }
}

// Generate a .html file containing records, players, etc, and attempt to upload to a remote server
// SS Array with the .html Text tags
// TR = Table Row       e.g. new line
// TD = Table Data      e.g. content
// TH = Table Header    e.g. title
//  Note:   This is called before GameReplicationInfo etc is initialized
private function CreateWebBTimes()
{
    local array<string> SS, recentRecords;
    local int Pos, i, j;
    local FileLog FF;
    local string S, T, versionString;

    if( Level.NetMode == NM_StandAlone )
        return;

    FullLog( "*** Generating ../UserLogs/WebBTimes.html ***" );

    T = chr( 34 );  // ""
    S = %Class'GameReplicationInfo'.default.ServerName;
    versionString = GetBuildVersionString();

    // Main stuff...
    SS.Length = 6;
    SS[0] =
    "<html><head><title>"$S@Name@"Stats</title>";

    SS[1] =
    "<link href="$T$"./WebBTimes_Style.CSS"$T$" rel="$T$"stylesheet"$T$" type="$T$"text/css"$T$"/>";

    // End Styles .CSS
    //==========================================================================

    //==========================================================================
    // Link to javascript
    SS[2] =
    "<script type="$T$"text/javascript"$T$" src="$T$"sortTable.js"$T$"></script>"
    $"<script type="$T$"text/javascript"$T$" src="$T$"WebBTimes_Tabs.js"$T$"></script>";
    // End javascript
    //==========================================================================

    // Header Title.
    SS[3] =
    "</head> <body onload=showDiv('d_Maps');>"
    $"<div align="$T$"center"$T$"> <table> <tr> <td class="$T$"servertitle"$T$"> <p>"$S$"<br />"$Left( Level.GetAddressURL(), InStr( Level.GetAddressURL(), ":" ) )
    $"</p> </td> </tr> </table> </div>";
    //FullLog( "Saving"@Len( SS[3] )@"Characters" );
    // End Header
    //==========================================================================

    // Tabs.
    SS[4] =
    "<div id="$T$"d_Tabs"$T$" align="$T$"center"$T$"> <table> <tr>"
    $"<td class="$T$"tab"$T$" id="$T$"a_d_Maps"$T$" onclick=showDiv('d_Maps'); onmouseover="$T$"tabHover('a_d_Maps', true);"$T$" onmouseout="$T$"tabHover('a_d_Maps', false);"$T$">Map Records </td>"
    $"<td class="$T$"tab"$T$" id="$T$"a_d_Players"$T$" onclick=showDiv('d_Players'); onmouseover="$T$"tabHover('a_d_Players', true);"$T$" onmouseout="$T$"tabHover('a_d_Players', false);"$T$">Player Points </td>"
    $"<td class="$T$"tab"$T$" id="$T$"a_d_Server"$T$" onclick=showDiv('d_Server'); onmouseover="$T$"tabHover('a_d_Server', true);"$T$" onmouseout="$T$"tabHover('a_d_Server', false);"$T$">Other </td> </tr> </table> </div>";
    //FullLog( "Saving"@Len( SS[4] )@"Characters" );
    // End Tabs
    //==========================================================================

    //==========================================================================
    // Table Map Records.
    SS[5] =
    "<div id="$T$"d_Maps"$T$" class="$T$"content"$T$" align="$T$"center"$T$"> <table id="$T$"t_Maps"$T$" class="$T$"sortable"$T$"> <tr>"
    $"<th><b>Map</b></th> <th><b>Time</b></th> <th><b>Player One</b></th> <th><b>Player Two</b></th> <th><b>Player Three</b></th> </tr>";
    //FullLog( "Saving"@Len( SS[5] )@"Characters" );

    // Write table content...
    Pos = 6;
    j = RDat.Rec.Length;
    if( j == 0 )
    {
        SS.Length = 7;
        SS[6] = "<tr><td><p><b>No records found!</b></p></td></tr></table>";
        ++ Pos;
    }
    else
    {
        // Print the map records.
        for( i = 0; i < j; ++ i )
        {
            // Write the MapName!
            SS.Length = Pos+1;
            SS[Pos] = "<tr><td><p>"$RDat.Rec[i].TMN$"</p></td>";

            // Write the Record BestTime!
            if( RDat.Rec[i].PSRL.Length > 0 )
            {
                // Solo Record Time
                SS[Pos] $= "<td><p>"$TimeToStr( RDat.Rec[i].PSRL[0].SRT )$"</p></td>";

                // Player Name
                SS[Pos] $= "<td><p>"$%PDat.Player[RDat.Rec[i].PSRL[0].PLs-1].PLNAME$"</p></td>";

                // Check if there are more record owners!
                if( RDat.Rec[i].PSRL.Length > 1 )
                {
                    SS[Pos] $= "<td><p>"$%PDat.Player[RDat.Rec[i].PSRL[1].PLs-1].PLNAME$"</p></td>";
                    if( RDat.Rec[i].PSRL.Length > 2 )
                        SS[Pos] $= "<td><p>"$%PDat.Player[RDat.Rec[i].PSRL[2].PLs-1].PLNAME$"</p></td>";
                    else SS[Pos] $= "<td><p>None</td>";
                }
                // Nobody found
                else SS[Pos] $= "<td><p>None</p></td><td><p>None</p></td>";
            }
            SS[Pos] $= "</tr>";                                                 // End this table row.
            ++ Pos;
        }
        SS.Length = Pos+1;
        SS[Pos] = "</table></div>";
        ++ Pos;
    }
    // End Map Records Table.
    //==========================================================================

    //==========================================================================
    // Table Player Stats.
    SS.Length = Pos;
    SS[Pos] =
    "<div id="$T$"d_Players"$T$" class="$T$"hidden"$T$" align="$T$"center"$T$"> <table id="$T$"t_Players"$T$" class="$T$"sortable"$T$"> <tr>"
    $"<th width="$T$"5%"$T$"><b>Rank</b></th> <th width="$T$"35%"$T$"><b>Player</b></th> <th width="$T$"20%"$T$"><b>ELO</b></th> <th width="$T$"17.5%"$T$"><b>Objectives</b></th> <th width="$T$"17.5%"$T$"><b>Stars</b></th> <th width="$T$"5%"$T$"><b>ID</b></th>  </tr>";

    // Write table content...
    ++ Pos;
    j = Ranks.OverallTopList.Items.Length;
    for( i = 0; i < j; ++ i )
    {
        SS.Length = Pos+1;
        SS[Pos] = "<tr><td>"$i+1$"</td><td><p>"$%PDat.Player[Ranks.OverallTopList.Items[i]].PLName$"</p></td><td><p>"$PDat.Player[Ranks.OverallTopList.Items[i]].PLPoints[0]$"</p></td><td><p>"$PDat.Player[Ranks.OverallTopList.Items[i]].PLObjectives$"</p></td><td><p>"$PDat.Player[Ranks.OverallTopList.Items[i]].PLTopRecords[0]$"</p></td><td><p>"$Ranks.OverallTopList.Items[i]+1$"</p></td></tr>";
        ++ Pos;
    }
    SS.Length = Pos+1;
    SS[Pos] = "</table></div>";
    // End Player Stats Table.
    //==========================================================================

    //==========================================================================
    // Table BestTimes Info.

    // Write BestTimes Info.

    ++ Pos;
    SS.Length = Pos+1;
    SS[Pos] =
    "<div id="$T$"d_Server"$T$" class="$T$"hidden"$T$" align="$T$"center"$T$"><table id="$T$"t_Server"$T$">"
    $"<tr><th><b>Name</b></th><th><b>Description</b></th></tr>"
    $"<tr><td><p>Version</p></td><td><p>"$versionString$"</p></td><tr>"
    $"<tr><td><p>Authors</p></td><td><p>"$CREDITS$"</p></td><tr>"
    $"<tr><td><p>Registered Maps</p></td><td><p>"$RDat.Rec.Length$"</p></td><tr>"
    $"<tr><td><p>Registered Players</p></td><td><p>"$PDat.Player.Length$"</p></td><tr>";

    QueryRecentTopRecords(recentRecords, MaxRecentRecords);
    if (recentRecords.Length > 0) {
        ++Pos;
        SS.Length = Pos + 1;
        SS[Pos] = "<tr><td><b>Recent #1 Records</b></td><td><b>Map</b></td></tr>";

        for (i = 0; i < recentRecords.Length; ++i) {
            S = %recentRecords[i];
            S = Repl(Repl(Repl(S, "&", "&amp;"), "<", "&lt;"), ">", "&gt;");
            ++Pos;
            SS.Length = Pos + 1;
            SS[Pos] = "<tr><td><p>Record("$(i + 1)$")</p></td><td><p>"$S$"</p></td></tr>";
        }
    }

    if( History.Length > 0 )
    {
        // Write Recent History
        ++ Pos;
        SS.Length = Pos+1;
        SS[Pos] = "<tr><td><b>Last "$MaxHistoryLength$" Recent History</b></td><td><b>History</b></td></tr>";

        // Note: Reverse printed!
        for( i = History.Length-1; i >= 0; -- i )
        {
            ++ Pos;
            SS.Length = Pos+1;
            SS[Pos] = "<tr><td><p>History("$(History.Length-i)$")</p></td><td><p>"$%History[i]$"</p></td><tr>";
        }
    }

    // Write CopyRight
    ++ Pos;
    SS.Length = Pos+1;
    SS[Pos] = "</table></div><table align="$T$"center"$T$"><tr class="$T$"nohover"$T$"><td class="$T$"copyright"$T$"><p>"
    $"Copyright (C) 2011 Eliot Van Uytfanghe. All Rights Reserved.</p></td></tr></table></body></html>";

    // End BestTimes Info Table.
    //==========================================================================

    // </HTML>
    //==========================================================================

    // Create the .html!.
    FF = Spawn(class'FileLog');
    if (FF == none) {
        return;
    }
    FF.OpenLog( "WebBTimes", "html", true );
    j = SS.Length;
    for( i = 0; i < j; ++ i )
        FF.Logf( SS[i] );
    FF.CloseLog();
    FF.Destroy();

    if (RecentRecordsManager != none) {
        RecentRecordsManager.MarkWebsiteUpdated();
    }
    FullLog( "*** Generated ../UserLogs/WebBTimes.html ***" );

    // Tell the remote server to download the WebBTimes.html from this server
    if( Notify != none )
    {
        Notify.NotifyUpdate();
    }
}

private static function string TimeToStr(float value)
{
    return class'BTClient_Interaction'.static.FormatTimeCompact(value, true);
}

function GetServerPlayers( out GameInfo.ServerResponseLine ServerState )
{
    if( bCountSpectatorsAsPlayers )
    {
        ServerState.CurrentPlayers = Level.Game.NumPlayers+Level.Game.NumSpectators;
        ServerState.MaxPlayers = Level.Game.MaxPlayers+Level.Game.NumSpectators;
    }
}

function GetServerDetails( out GameInfo.ServerResponseLine ServerState )
{
    local string versionString;
    local array<string> recentRecords;

    // Advertise separate counts even when spectators are included in CurrentPlayers.
    Level.Game.AddServerDetail(ServerState, "BTPlayers", Level.Game.NumPlayers);
    Level.Game.AddServerDetail(ServerState, "BTMaxPlayers", Level.Game.MaxPlayers);
    Level.Game.AddServerDetail(ServerState, "BTSpectators", Level.Game.NumSpectators);

    if( CurMode != None )
    {
        CurMode.GetServerDetails( ServerState );
    }

    Super.GetServerDetails(ServerState);

    versionString = GetBuildVersionString();
    Level.Game.AddServerDetail( ServerState, RulesGroup, "Version:"@versionString );
    if( ModeIsTrials() )
    {
        QueryRecentTopRecords(recentRecords, 1);
        if (recentRecords.Length > 0) {
            Level.Game.AddServerDetail(ServerState, RulesGroup, "Most Recent Record:" @ recentRecords[0]);
        }
        Level.Game.AddServerDetail( ServerState, RulesGroup, "Ghost Enabled:"@bSpawnGhost );
        Level.Game.AddServerDetail( ServerState, RulesGroup, "Rankings Enabled:"@bShowRankings );
        Level.Game.AddServerDetail( ServerState, RulesGroup, lzClientSpawn $ " Allowed:"@CurMode.CanSetClientSpawn() );

        if( RDat != none && MRI != none )
        {
            Level.Game.AddServerDetail( ServerState, RulesGroup, "Records:"@MRI.RecordsCount$"/"$RDat.Rec.Length );
        }

        if( PDat != none )
        {
            Level.Game.AddServerDetail( ServerState, RulesGroup, "Players:"@PDat.Player.Length );
        }
    }
}

final function BroadcastAnnouncement( name soundName )
{
    local Controller C;

    for( C = Level.ControllerList; C != none; C = C.NextController )
        if( PlayerController(C) != none )
            PlayerController(C).PlayRewardAnnouncement( soundName, 2, true );
}

final function BroadcastSound( sound Snd, optional Actor.ESoundSlot soundSlot )
{
    local Controller C;

    if( Snd == none )
        return;

    for( C = Level.ControllerList; C != None; C = C.NextController )
        if( PlayerController(C) != None )
            PlayerController(C).ClientPlaySound( Snd, true, 1.0, soundSlot );
}

final function BroadcastLocalMessage( Controller instigator, class<BTClient_LocalMessage> messageClass, string message, optional int switch )
{
    local Controller C;
    local BTClient_ClientReplication LRI;

    for( C = Level.ControllerList; C != None; C = C.NextController )
    {
        if( C.PlayerReplicationInfo == None )
        {
            continue;
        }

        LRI = GetRep( C );
        if( LRI == none )
        {
            continue;
        }
        LRI.ClientSendMessage( messageClass, message, switch, instigator.PlayerReplicationInfo );
    }
}

private function bool ReplicateLevelState( BTClient_ClientReplication CRI, BTClient_LevelReplication myLevel )
{
    local BTClient_LevelReplication.sPersonalLevelRecords records;
    local int mapIndex, recordIndex, neighborIndex;
    local float personalTime;

    recordIndex = -1;
    records.MapIndex = -1;
    if (myLevel != none) {
        mapIndex = myLevel.MapIndex;
        records.MapIndex = mapIndex;
        records.Podium = myLevel.Podium;
        recordIndex = RDat.FindRecordSlot(mapIndex, CRI.PlayerId);
    }

    if (recordIndex >= 0) {
        records.PersonalBest = BuildHUDRecord(myLevel, recordIndex, recordIndex + 1);
        personalTime = RDat.Rec[mapIndex].PSRL[recordIndex].SRT;
        for (neighborIndex = recordIndex - 1; neighborIndex >= 0; --neighborIndex) {
            if (RDat.Rec[mapIndex].PSRL[neighborIndex].SRT < personalTime) {
                records.Better = BuildHUDRecord(myLevel, neighborIndex, neighborIndex + 1);
                break;
            }
        }
        for (neighborIndex = recordIndex + 1; neighborIndex < RDat.Rec[mapIndex].PSRL.Length; ++neighborIndex) {
            if (RDat.Rec[mapIndex].PSRL[neighborIndex].SRT > personalTime) {
                records.Worse = BuildHUDRecord(myLevel, neighborIndex, neighborIndex + 1);
                break;
            }
        }
    }

    CRI.PersonalLevelRecords = records;
    CRI.ClientSetPersonalLevelRecords(records);
    CRI.PersonalMedalMask = records.PersonalBest.MedalMask;
    CRI.NetUpdateTime = Level.TimeSeconds - 1.0;
    CRI.SoloRank = recordIndex + 1;
    if (CRI.PersonalTime != personalTime) {
        CRI.ClientSetPersonalTime(personalTime);
    }
    return recordIndex >= 0;
}

final function int GetOverallPlayerRank(int playerIndex)
{
    if (Ranks != none) {
        return Ranks.GetOverallRank(playerIndex);
    }

    return 0;
}

private function InitClientReplication( PlayerController player, BTClient_ClientReplication client )
{
    local int playerIndex;

    playerIndex = client.PlayerIndex; // initialized before this call!
    client.OnDiscordLogin = InternalOnDiscordLogin;
    client.OnDiscordInviteRequest = InternalGetDiscordInviteCode;
    class'BTDiscordUtils'.static.InitReplication(self, player, client);

    if (CheckPointHandler != none) {
        CheckPointHandler.InitializeClient(client, player.Pawn);
    }

    if( !bSoloMap )
    {
        client.ClientMatchStarting( Level.TimeSeconds );
    }

    ApplyPersonalTitle(client, playerIndex);
    client.bHasPersonalTitles = SendPersonalTitles(client);
    client.CountryCode = PDat.Player[playerIndex].IpCountry;
    client.BTLevel = PDat.GetLevel( playerIndex, client.BTExperience );
    // Currency
    client.BTPoints = PDat.Player[playerIndex].LevelData.BTPoints;
    // Achievement points
    client.APoints = PDat.Player[playerIndex].PLAchiev;
    // Overalltop rank
    client.Rank = GetOverallPlayerRank(playerIndex);
    client.PublishedRating = Round(PDat.Player[playerIndex].PLPoints[0]*100.0);
    if (Ranks != none) {
        Ranks.CheckPlayerAchievements(playerIndex);
        client.RankingQualificationProgress = Min(PDat.Player[playerIndex].PLRankedRecords[0], Ranks.GetMinPlayerRecords());
    }
    client.bIsPremiumMember = PDat.Player[playerIndex].bHasPremium;
    if( client.bIsPremiumMember && Level.NetMode != NM_Standalone )
    {
        BroadcastLocalMessage( player, class'BTClient_PremLocalMessage', "Premium player %PLAYER% has entered the game" );
    }

    if (client.PlayingLevel != none)
    {
        ReplicateLevelState(client, client.PlayingLevel);
    }
    else if( MRI.MapLevel != none )
    {
        ReplicateLevelState( client, MRI.MapLevel );
    }

    if( Store != none )
    {
        if( ModeIsTrials() && PDat.Player[playerIndex].bPendingTeamReward )
        {
            Store.RewardTeamPlayer( self, client );
            PDat.Player[playerIndex].bPendingTeamReward = false;
            PDat.Player[playerIndex].TeamPointsContribution = 0;
        }
        PDatManager.ClearVaultedEquipment(playerIndex);
        // Apply passive items
        Store.ModifyPlayer( player, PDat, client );
    }
    class'BTTrialBriefing'.static.CaptureLoginRecap(self, client, RecentRecordsManager);
    if (client.BriefingRecap.LostLeads >= 5) {
        PDatManager.ProgressAchievementByID(playerIndex, 'records_1');
    }

    if (player.PlayerReplicationInfo.bOnlySpectator) {
        client.bBriefingSpawnPending = false;
    } else if (client.bBriefingSpawnPending) {
        client.bOpenTrialBriefing = true;
        client.NetUpdateTime = Level.TimeSeconds - 1.0;
    }
}

private function InternalOnFinishTrialBriefing(BTClient_ClientReplication client, bool bPlay, bool bRace)
{
    class'BTTrialBriefing'.static.FinishArrival(self, client, bPlay, bRace);
}

private function InternalOnRequestTrialBriefing(BTClient_ClientReplication client)
{
    class'BTTrialBriefing'.static.SendBriefing(self, client);
}

private function string InternalOnPlayBriefingTrial(BTClient_ClientReplication client, string trophyMap)
{
    return class'BTTrialBriefing'.static.PlayTrial(self, client, trophyMap);
}

private function BuildEventDescription( out array<string> messages )
{
    local string mapname;
    local int i, j, l;

    i = InStr( EventDescription, "<MapName>" );
    if( i != -1 )
    {
        mapname = Mid( EventDescription, i + 9 );
        mapname = Left( mapname, InStr( mapname, "</MapName>" ) );
        // erase..
        EventDescription = Repl( EventDescription, "<MapName>", "", false );
        EventDescription = Repl( EventDescription, "</MapName>", "", false );
    }

    Split( EventDescription, "\\n", messages );
    if( mapname != "" )
    {
        i = RDat.FindRecord( mapname );
        for( j = 0; j < RDat.Rec[i].PSRL.Length; ++ j )
        {
            l = messages.Length;
            messages.Length = l + 1;
            messages[l] = PDat.Player[RDat.Rec[i].PSRL[j].PLS-1].PLName @ "with a time of" @ TimeToStr( RDat.Rec[i].PSRL[j].SRT );
        }
    }
}

private function SendEventDescription( BTClient_ClientReplication CR )
{
    local int i;

    for( i = 0; i < EventMessages.Length; ++ i )
    {
        CR.ClientSendText( EventMessages[i] );
    }
}

private function BTClient_LevelReplication.sLevelPlayerRecord BuildHUDRecord(
    BTClient_LevelReplication myLevel,
    int recordIndex,
    int rank)
{
    local BTClient_LevelReplication.sLevelPlayerRecord row;
    local BTServer_RecordsData.sSoloRecord recordTime;
    local int playerIndex;

    recordTime = RDat.Rec[myLevel.MapIndex].PSRL[recordIndex];
    playerIndex = recordTime.PLs - 1;
    if (playerIndex >= 0 && playerIndex < PDat.Player.Length) {
        row.PlayerName = PDat.Player[playerIndex].PLName;
        row.CountryCode = PDat.Player[playerIndex].IpCountry;
    }
    row.Rank = rank;
    row.RecordTime = recordTime.SRT;
    row.bCheckpointTime = (recordTime.Flags & 0x01 /**RFLAG_CP*/) != 0;
    row.MedalMask = class'BTMedals'.static.GetDisplayMask(RDat, myLevel.MapIndex, recordIndex);
    row.bHasGhost = (recordTime.Flags & 0x08 /**RFLAG_GHOST*/) != 0;
    return row;
}

final function RefreshLevelTopRecords(BTClient_LevelReplication myLevel)
{
    local int mapIndex, i, place, firstIndex, tiedCount;
    local BTClient_LevelReplication.sPodium podium;
    local BTClient_LevelReplication.sLevelPlayerRecord row, tiedRow;
    local float time;

    mapIndex = myLevel.MapIndex;
    myLevel.NumRecords = RDat.Rec[mapIndex].PSRL.Length;
    myLevel.TopRanks = GetRecordTopHolders(mapIndex);
    myLevel.TopTime = 0;
    if (myLevel.NumRecords > 0) {
        myLevel.TopTime = RDat.Rec[mapIndex].PSRL[0].SRT;
    }

    for (place = 0; place < class'BTClient_LevelReplication'.default.TopRecordPlaces; ++place) {
        if (i >= myLevel.NumRecords) {
            continue;
        }

        firstIndex = i;
        time = RDat.Rec[mapIndex].PSRL[i].SRT;
        while (i < myLevel.NumRecords && RDat.Rec[mapIndex].PSRL[i].SRT == time) {
            tiedCount = i - firstIndex;
            if (tiedCount == 0) {
                row = BuildHUDRecord(myLevel, i, firstIndex + 1);
            } else if (tiedCount < class'BTClient_LevelReplication'.default.TopRecordTieSlots) {
                tiedRow = BuildHUDRecord(myLevel, i, firstIndex + 1);
                row.PlayerName $= ", " $ tiedRow.PlayerName;
            }
            ++i;
        }
        switch (place) {
            case 0: podium.First = row; break;
            case 1: podium.Second = row; break;
            case 2: podium.Third = row; break;
        }
    }
    myLevel.Podium = podium;
    myLevel.NetUpdateTime = Level.TimeSeconds - 1.0;
}

private function NotifyMapVoteProgressChanged(optional int playerId)
{
    local BTServer_VotingHandler voting;

    voting = BTServer_VotingHandler(Level.Game.VotingHandler);
    if (voting != none) {
        voting.NotifyMapVoteProgressChanged(playerId);
    }
}

final function UpdateLevelReplicationState(int mapIndex, optional int recordRank)
{
    local Controller C;
    local BTClient_ClientReplication rep;
    local BTClient_LevelReplication levelRep, clientLevel;
    local bool bWeeklyTrial;
    local BTServer_VotingHandler voting;
    local float elapsed;

    Clock(elapsed);
    voting = BTServer_VotingHandler(Level.Game.VotingHandler);
    if (voting != none) {
        voting.NotifyMapVoteMapChanged(mapIndex);
    }
    bWeeklyTrial = RDat.Rec[mapIndex].TMN ~= class'BTTrialBriefing'.default.WeeklyMap;
    // A map can have multiple level actors for the same record index. Keep
    // their HUD rows in sync so clients showing any active instance see updates.
    for (levelRep = MRI.BaseLevel; levelRep != none; levelRep = levelRep.NextLevel) {
        if (levelRep.MapIndex == mapIndex) {
            RefreshLevelTopRecords(levelRep);
        }
    }
    for( C = Level.ControllerList; C != none; C = C.NextController )
    {
        if( PlayerController(C) == none || C.PlayerReplicationInfo == none )
            continue;

        rep = GetRep( PlayerController(C) );
        if (rep == none)
            continue;

        if (bWeeklyTrial || rep.bOpenTrialBriefing) {
            rep.InvalidateTrialBriefing();
        }

        clientLevel = rep.PlayingLevel;
        if (clientLevel == none || clientLevel.MapIndex != mapIndex) {
            clientLevel = MRI.MapLevel;
        }
        if (clientLevel != none && clientLevel.MapIndex == mapIndex) {
            ReplicateLevelState(rep, clientLevel);
        }

        // Only update the records for clients who may have outdated records info.
        if( rep.RecordsPRI == none || rep.RecordsPRI.RecordsQuery != RDat.Rec[mapIndex].TMN )
            continue;

        if (recordRank > 0 && RDat.Rec[mapIndex].PSRL.Length != class'BTServer_RecordsData'.static.GetMinMapRecords() - 1)
        {
            rep.RecordsPRI.ClientRemoveRecordRank( recordRank - 1 );
        }
        else
        {
            rep.RecordsPRI.ClientClearRecordRanks(); // Clients will request new ranks by themselves.
        }
    }
    UnClock(elapsed);
    ReportSlowWork("level and record replication", elapsed);
}

final function float GetAverageRecordTime(int recordSlot)
{
    local int i;
    local float mean;

    if( RDat.Rec[recordSlot].PSRL.Length == 0 )
    {
        return 0.0;
    }

    for( i = 0; i < RDat.Rec[recordSlot].PSRL.Length; ++ i )
    {
        mean += RDat.Rec[recordSlot].PSRL[i].SRT;
    }
    return mean / i;
}

private function AddRecentRecord(
    int mapIndex,
    int recordIndex,
    int playerIndex,
    int rank,
    float playTime,
    float previousLeadTime,
    float previousPersonalTime)
{
    local BTServer_RecentRecordsData.sRecentRecord row;
    local float comparisonTime;

    row.Rank = rank;
    row.MapName = RDat.Rec[mapIndex].TMN;
    row.RecordTime = playTime;
    comparisonTime = previousPersonalTime;
    if (rank == 1) {
        comparisonTime = previousLeadTime;
    }
    if (comparisonTime > playTime) {
        row.TimeDelta = playTime - comparisonTime;
    }
    row.PlayerId = playerIndex + 1;
    row.MapId = mapIndex + 1;
    row.Flags = RDat.Rec[mapIndex].PSRL[recordIndex].Flags;
    row.Rating = RDat.Rec[mapIndex].PSRL[recordIndex].Points;
    row.RecordedAt = RDat.Rec[mapIndex].PSRL[recordIndex].RecordedAt;
    RecentRecordsManager.AddRecord(row, previousPersonalTime, previousLeadTime);
}

final function RefreshRecentRecordGhost(int mapIndex, int recordIndex)
{
    if (RecentRecordsManager != none) {
        RecentRecordsManager.RefreshRecordGhost(mapIndex, recordIndex);
    }
}

private function LoadData()
{
    local string cachePackage;
    local int i, attempt;

    PDatManager = Spawn(class'BTPlayersDataManager', self);
    RDatManager = Spawn(class'BTRecordsDataManager', self);

    // Check both before either migration runs. Record owners are indices into this player table.
    while (!PDatManager.TryLoad(DatabaseSuffix) || !RDatManager.TryLoad(DatabaseSuffix)) {
        ++attempt;
        DatabaseSuffix = "_Fallback" $ attempt;
        Warn("BestTimes database rejected. Original files preserved. Trying database suffix" @ DatabaseSuffix);
    }
    if (DatabaseSuffix != "") {
        Warn("BestTimes running with fallback packages" @ PDatManager.GetDataFileName() @ "and" @ RDatManager.GetDataFileName());
    }
    PDat = PDatManager.Init();
    RDat = RDatManager.Init();
    if (RDat.bMedalAwardsReset) {
        for (i = 0; i < PDat.Player.Length; ++i) {
            PDat.Player[i].LastBriefingMedals = 0;
        }
        PDatManager.MarkDirty();
    }

    if (bShowRankings) {
        cachePackage = class'BTServer_RankingsDataCache'.static.GetPackageName() $ DatabaseSuffix;
        RankingsDataCache = Level.Game.LoadDataObject(class'BTServer_RankingsDataCache', cachePackage, cachePackage);
        if ((RankingsDataCache == none && class'BTDataManagerBase'.static.PackageExists(Level.Game, cachePackage))
            || (RankingsDataCache != none && RankingsDataCache.SavedDataVersion > class'BTServer_RankingsDataCache'.static.GetDataVersion())) {
            Warn("Preserving incompatible rankings cache" @ cachePackage @ "and rebuilding in memory");
            RankingsDataCache = none;
            bSkipRankingsCacheSave = true;
        }
    }

    RecentRecordsManager = Spawn(class'BTRecentRecordsDataManager', self);
    if (RecentRecordsManager != none) {
        RecentRecordsManager.Init(DatabaseSuffix);
        if (DatabaseSuffix == "") {
            ImportLegacyRecentRecords();
        }
        class'BTLegacyRecentRecords'.static.ImportLostRecords(RecentRecordsManager, PDat);
    }
}

private function ImportLegacyRecentRecords()
{
    local int i;
    local array<string> legacyTopRecords;

    if (!RecentRecordsManager.NeedsLegacyImport()) {
        return;
    }

    legacyTopRecords.Length = ArrayCount(LastRecords);
    for (i = 0; i < legacyTopRecords.Length; ++i) {
        legacyTopRecords[i] = LastRecords[i];
    }
    class'BTLegacyRecentRecords'.static.Import(RecentRecordsManager, PDat, legacyTopRecords);
}

private function LockData()
{
    PDatManager.Lock();
    RDatManager.Lock();
    if (RecentRecordsManager != none) {
        RecentRecordsManager.Lock();
    }
}

final function bool SaveRecords()
{
    local float elapsed;
    local bool saved;

    if (LevelActivityTracker != none && !Level.bLevelChange) {
        LevelActivityTracker.FlushActive();
    }
    if (RDat.RankingsDataStamp == "") {
        RDat.RankingsDataStamp = class'BTServer_RankingsDataCache'.static.MakeSourceStamp(GetCurrentTimestamp());
    }

    Clock(elapsed);
    saved = RDatManager.Save();
    UnClock(elapsed);
    ReportSlowWork("records package save", elapsed);
    if (saved && GhostSync != none)
        GhostSync.RecordsSaved();
    return saved;
}

final function bool SavePlayers()
{
    local float elapsed;
    local bool saved;

    if (PDat.RankingsDataStamp == "") {
        PDat.RankingsDataStamp = class'BTServer_RankingsDataCache'.static.MakeSourceStamp(GetCurrentTimestamp());
    }

    Clock(elapsed);
    saved = PDatManager.Save();
    UnClock(elapsed);
    ReportSlowWork("players package save", elapsed);
    return saved;
}

final function SaveAll(optional bool bDrainRecordings, optional bool bLeavingMap, optional bool bServerTravel)
{
    local bool bSavedRecords, bSavedPlayers;

    if (CheckPointHandler != none) {
        CheckPointHandler.FlushSavedCheckpoints(bDrainRecordings);
    }

    if (bDrainRecordings && GhostManager != none && GhostManager.Saver != none) {
        GhostManager.Saver.FlushSaveQueue(bLeavingMap);
    }

    bSavedRecords = SaveRecords();
    bSavedPlayers = SavePlayers();

    if (!bSkipRankingsCacheSave && bServerTravel && bSavedRecords && bSavedPlayers && Ranks != none) {
        Ranks.SaveRankingsCache(RankingsDataCache);
    }
    if (RecentRecordsManager != none) {
        RecentRecordsManager.Save(true);
    }
}

private function bool MergeRecordsData( string uvxFileName )
{
    local BTServer_RecordsData sourceRDat;

    Log( "Loading records data from" @ uvxFileName, self.Name );
    sourceRDat = Level.Game.LoadDataObject( class'BTServer_RecordsData', RecordsDataFileName, uvxFileName );
    if( sourceRDat == none )
    {
        Log( "Couldn't find records data for file" @ uvxFileName, self.Name );
        foreach Level.Game.AllDataObjects( class'BTServer_RecordsData', sourceRDat, uvxFileName )
        {
            Log( string(sourceRDat), self.Name );
        }
        return false;
    }

    if (!sourceRDat.IsCompatible()) {
        Warn("Refusing to merge incompatible records from" @ uvxFileName);
        return false;
    }

    RDat.MergeDataFrom( PDat, sourceRDat, false, Ranks );
    MedalTarget.Rebuild();
    Medals.InitializeMedals(true);
    RDatManager.MarkDirty();
    return true;
}

// Exports a record array element out of RDat into a new .uvx file
private function bool ExportRecordData( string MapName )
{
    local BTServer_RecordObject tempRecObj;
    local int mapIdx;

    // Find 'Rec' slot...
    mapIdx = RDat.FindRecord( MapName );
    if( mapIdx == -1 )
    {
        FullLog( MapName@"was not found!" );
        return false;
    }

    tempRecObj = Level.Game.LoadDataObject( Class'BTServer_RecordObject', "BestTimes_RecordObject_"@MapName, "BestTimes_RecordObject_"@MapName );
    if (tempRecObj != none && !tempRecObj.IsCompatible()) {
        Warn("Refusing incompatible record object for" @ MapName);
        return false;
    }
    if (tempRecObj == none && class'BTDataManagerBase'.static.PackageExists(Level.Game, "BestTimes_RecordObject_"@MapName)) {
        Warn("Refusing to overwrite unreadable record object for" @ MapName);
        return false;
    }
    if( tempRecObj == None )
        tempRecObj = Level.Game.CreateDataObject( Class'BTServer_RecordObject', "BestTimes_RecordObject_"@MapName, "BestTimes_RecordObject_"@MapName );

    if( tempRecObj != None )
    {
        tempRecObj.Record = RDat.Rec[mapIdx];
        tempRecObj.SavedMedalsVersion = class'BTServer_RecordsData'.static.GetMedalsVersion();
        tempRecObj.SavedDataVersion = class'BTServer_RecordsData'.static.GetDataVersion();
        Level.Game.SavePackage( "BestTimes_RecordObject_"@MapName );
        return true;
    }
    return false;
}

// Imports a .uvx file into RDat
private function bool ImportRecordData( string MapName )
{
    local BTServer_RecordObject tempRecObj;
    local int mapIdx, i;
    local bool bWasActive;

    tempRecObj = Level.Game.LoadDataObject( Class'BTServer_RecordObject', "BestTimes_RecordObject_"@MapName, "BestTimes_RecordObject_"@MapName );
    if (tempRecObj != none && !tempRecObj.IsCompatible()) {
        Warn("Refusing incompatible record object for" @ MapName);
        return false;
    }
    if( tempRecObj == None )
    {
        FullLog( MapName@"was not found!" );
        return false;
    }

    if (tempRecObj.SavedDataVersion < class'BTServer_RecordsData'.static.GetCheckpointUsesVersion()) {
        for (i = 0; i < tempRecObj.Record.PSRL.Length; ++i) {
            tempRecObj.Record.PSRL[i].CheckpointUses = -1;
        }
    }

    // Find 'Rec' slot...
    mapIdx = RDat.FindRecord( MapName );
    if( mapIdx != -1 )
    {
        bWasActive = RDat.Rec[mapIdx].bMapIsActive;
        RDat.Rec[mapIdx] = tempRecObj.Record;
        RDat.Rec[mapIdx].bMapIsActive = bWasActive;
        Level.Game.DeletePackage( "BestTimes_RecordObject_"@MapName );
    }
    else
    {
        mapIdx = RDat.Rec.Length;
        RDat.Rec[mapIdx] = tempRecObj.Record;
    }
    if (tempRecObj.SavedMedalsVersion != class'BTServer_RecordsData'.static.GetMedalsVersion()) {
        RDat.ResetMapMedalAwards(mapIdx);
    }
    RDat.RankingsDataStamp = "";
    RDat.SetPendingRankPoints(mapIdx, true);
    if (Ranks != none) {
        Ranks.BlockRankingsCacheSave();
    }
    MedalTarget.Rebuild();
    Medals.InitializeMedals(true);
    return true;
}

static final function bool IsSpectator( PlayerReplicationInfo PRI )
{
    if( PRI != None && (PRI.bOnlySpectator || PRI.bIsSpectator) )
        return True;

    return False;
}

static final function bool IsAdmin( PlayerReplicationInfo PRI )
{
    if( PRI != None && (PRI.bAdmin || PRI.Level.NetMode == NM_StandAlone || MessagingSpectator(PRI.Owner) != none) )
        return True;

    return False;
}

state QuickStart
{
    function BeginState()
    {
        bQuickStart = true;
        MRI.RecordState = RS_QuickStart;
        UpdateEndMsg( "Preparing next round..." );  // Clear!
    }

    function EndState()
    {
        bQuickStart = false;
    }

Begin:
    Sleep( 0.25f );
    UpdateEndMsg("");
    for( CurCountdown = 5; CurCountdown > 0; -- CurCountdown )
    {
        Level.Game.BroadcastLocalizedMessage( Class'BTClient_QuickStartSound', CurCountdown );
        Sleep( 1.0f );
    }

    CurMode.PreRestartRound();
    UpdateEndMsg( "Next round initializing..." );
    Sleep( 0.5f );
    if( BTServer_VotingHandler(Level.Game.VotingHandler) != none )
    {
        BTServer_VotingHandler(Level.Game.VotingHandler).DisableMidGameVote();
    }
    PrepareRoundSession();
    CurMode.PostRestartRound();
    if (GhostManager != none) {
        GhostManager.RestartAfterQuickStart();
    }
    UpdateEndMsg( "" );
    GotoState( '' );
}

private function UpdateEndMsg( string endMsg )
{
    MRI.EndMsg = endMsg;
    MRI.NetUpdateTime = Level.TimeSeconds - 1;
}

private function AddHistory( string NewLine )
{
    if( History.Length >= MaxHistoryLength )
        History.Remove( 0, 1 );

    //History.Insert( History.Length-1, 1 );
    History[History.Length] = NewLine;
}

private function int GetGroupTaskPoints( int groupIndex )
{
    local int i, points;

    if( groupIndex != -1 )
    {
        for( i = 0; i < GroupManager.Groups[groupIndex].CompletedTasks.Length; ++ i )
        {
            if( GroupManager.Groups[groupIndex].CompletedTasks[i].bOptionalTask )
            {
                points += GroupManager.Groups[groupIndex].CompletedTasks[i].OptionalTaskReward;
            }
        }
    }
    return points;
}

static function FillPlayInfo( PlayInfo info )
{
    local int i;
    local BTStructs.sConfigProperty prop;

    super.FillPlayInfo( info );
    for( i = 0; i < default.ConfigurableProperties.Length; ++ i )
    {
        prop = default.ConfigurableProperties[i];
        if( prop.Category == "" )
        {
            prop.Category = default.RulesGroup;
        }

        if( prop.Type == "" )
        {
            switch( prop.Property.Class )
            {
                case class'BoolProperty':
                    prop.Type = "Check";
                    break;

                default:
                    prop.Type = "Text";
                    break;
            }
        }
        info.AddSetting( prop.Category, string(prop.Property.Name), prop.Description, prop.AccessLevel, prop.Weight, prop.Type, prop.Rules, prop.Privileges, prop.bMultiPlayerOnly, prop.bAdvanced );
    }

    info.AddClass( class'BTServer_RegularModeConfig' );
    class'BTServer_RegularModeConfig'.static.FillPlayInfo( info );
    info.PoPClass();

    info.AddClass( class'BTServer_GroupModeConfig' );
    class'BTServer_GroupModeConfig'.static.FillPlayInfo( info );
    info.PoPClass();

    info.AddClass( class'BTServer_BunnyModeConfig' );
    class'BTServer_BunnyModeConfig'.static.FillPlayInfo( info );
    info.PoPClass();

    info.AddClass( class'BTServer_SoloModeConfig' );
    class'BTServer_SoloModeConfig'.static.FillPlayInfo( info );
    info.PoPClass();

/**    for( i = 0; i < default.TrialModes.Length; ++ i )
    {
        info.AddClass( default.TrialModes[i].default.ConfigClass );
        default.TrialModes[i].default.ConfigClass.static.FillPlayInfo( info );
    }*/
}

static function string GetDescriptionText( string propertyName )
{
    local int i;

    for( i = 0; i < default.ConfigurableProperties.Length; ++ i )
    {
        if( string(default.ConfigurableProperties[i].Property.Name) == propertyName )
        {
            if( default.ConfigurableProperties[i].Hint == "" )
            {
                return default.ConfigurableProperties[i].Description;
            }
            return default.ConfigurableProperties[i].Hint;
        }
    }
    return super.GetDescriptionText( propertyName );
}

event Destroyed()
{
    super.Destroyed();
    Free();
}

defaultproperties
{
    UsedSlot=-1

    AnnouncementRecordImprovedVeryClose=HolyShit_F
    AnnouncementRecordImprovedClose=Unstoppable
    AnnouncementRecordHijacked=Hijacked
    AnnouncementRecordSet=WhickedSick
    AnnouncementRecordTied=Invulnerable
    AnnouncementRecordFailed=Denied
    AnnouncementRecordAlmost=Totalled

    TrailerInfoClass=class'BTClient_TrailerInfo'
    RankTrailerClass=class'BTClient_RankTrailer'
    NotifyClass=class'BTHttpNotificationClient'

    lzMapName="Map Name"
    lzPlayerName="Player Name"
    lzRecordTime="Record Time"
    lzRecordAuthor="Record Holder"
    lzRecordPoints="Points"
    lzFinished="Finished"
    lzHijacks="Hijacked"
    lzFailures="Failures"
    lzRecords="Records"

    lzRandomPick="Random Picks"

    lzCS_Set="Checkpoint set"
    lzCS_Deleted="Checkpoint cleared"
    lzCS_NotAllowed="You cannot set a checkpoint near objectives or certain triggers."
    lzCS_Failed="Could not set a checkpoint here. Try a nearby location."
    lzCS_ObjAndTrigger="You cannot interact with objectives or triggers while using a checkpoint."
    lzCS_Obj="You cannot interact with objectives while using a checkpoint."
    lzCS_AllowComplete="You can complete this map from a checkpoint."
    lzCS_NoPawn="You cannot set a checkpoint right now."
    lzCS_NotEnabled="Checkpoint use is disabled for this trials mode."
    lzCS_NoQuickStartDelete="You cannot clear your checkpoint while quick start is in progress."
    lzClientSpawn="Checkpoint"

    RecordsDataFileName="BestTimes_RecordsData"

    cDarkGray=(R=60,G=60,B=60,A=255)
    cGold=(R=255,G=255,B=0,A=255)
    cWhite=(R=255,G=255,B=255,A=255)
    cRed=(R=255,G=0,B=0,A=255)

    PointsPerObjective=0.25
    PointsPerLevel=1
    MaxLevel=100
    ObjectivesEXPDelay=10
    DropChanceCooldown=60

    TrialModes(0)=Class'BTServer_InvasionMode'
    TrialModes(1)=Class'BTServer_BunnyMode'
    TrialModes(2)=Class'BTServer_RegularMode'
    TrialModes(3)=Class'BTServer_GroupMode'
    TrialModes(4)=Class'BTServer_SoloMode'

    bDontEndGameOnRecord=true
    bTriggersKillClientSpawnPlayers=False
    bClientSpawnPlayersCanCompleteMap=True
    bNoRandomSpawnLocation=True
    bShowRankings=True
    bAddGhostTimerPaths=true
    bAllowCompetitiveMode=true
    MaxRankedPlayers=15
    bSpawnGhost=true
    bUseCompactGhostFormat=false
    GhostPlaybackFPS=10
    MinExchangeableTrophies=25
    MaxExchangeableTrophies=45
    DaysCountToConsiderPlayerInactive=30

    FriendlyName="BestTimes"
    Description="Records Best MapTime completion"
    RulesGroup="BestTimes"
    Group="BestTimes"

    CompetitiveTimeLimit=5.0
    TimeScaling=1.0
    bGenerateBTWebsite=True
    MaxItemsToReplicatePerTick=4


    Commands(0)=(Cmd="DeleteRecord",Params=("None"),Help="Deletes the record of the currently played map and creates a clean new record slot")
    Commands(1)=(Cmd="DeleteRecordByName",Params=("MapName"),Help="Deletes the record of the specified map but doesn't create a new record slot")
    Commands(2)=(Cmd="DeletePlayerRecord",Params=("PlayerId","MapId"),Help="Deletes a player's record on the current map, or optionally by MapId")
    Commands(3)=(Cmd="GhostFollow",Params=("PartOfPlayerName"),Help="Makes the current ghost follow the specified player(The Player must have ResetGhost checked)")
    Commands(4)=(Cmd="GhostFollowID",Params=("IDOfPlayer"),Help="Makes the current ghost follow the player with the specified ID(The Player must have ResetGhost checked)")
    Commands(5)=(Cmd="UpdateWebBTimes",Params=("None"),Help="Forces the mutator to generate a new WebBTimes.html file")
    Commands(6)=(Cmd="BT_BackupData",Params=("None"),Help="Creates a backup of the Saves\\*.uvx BestTimes related files")
    Commands(7)=(Cmd="BT_RestoreData",Params=("None"),Help="Restores the current used *.uvx BestTimes related files to the backedup files if available")
    Commands(8)=(Cmd="BT_ExportRecord ",Params=("MapName"),Help="")
    Commands(9)=(Cmd="BT_ImportRecord ",Params=("MapName"),Help="")
    Commands(10)=(Cmd="QuickStart",Params=("None"),Help="Forces the start of a new round")
    Commands(11)=(Cmd="ExitServer",Params=("None"),Help="Just like Admin Exit but this one also forces the mutator to save its *.uvx BestTimes related files")
    Commands(12)=(Cmd="ForceSave",Params=("None"),Help="Forces the mutator to save its *.uvx BestTimes related files")
    Commands(13)=(Cmd="MoveRecord",Params=("MapName","MapName"),Help="Moves a map's records and all its data to a new name (The server may not be running either of the two maps)")
    Commands(14)=(Cmd="DebugMode",Params=("None"),Help="Makes the debug logs display to all connected clients")
    Commands(15)=(Cmd="SetMaxRankedPlayers",Params=("Amount"),Help="Changes the amount of shown ranked players to the specified value")
    Commands(16)=(Cmd="SetGhostRecordFPS",Params=("Amount"),Help="Changes the amount of frames per second to the specified value")
    Commands(17)=(Cmd="SetQuickStartLimit",Params=("Amount"),Help="Changes the amount of maximum quickstarts to the specified value")
    Commands(18)=(Cmd="AddStart",Params=("TeamNum"),Help="Adds a player spawn for the specified team")
    Commands(19)=(Cmd="RemoveStarts",Params=("None"),Help="Removes all added player spawns")
    Commands(20)=(Cmd="GiveExperience",Params=("PartOfPlayerName","Amount"),Help="Gives experience to the specified player")
    Commands(21)=(Cmd="GiveCurrency",Params=("PartOfPlayerName","Amount"),Help="Gives Liandri Credits to the specified player")
    Commands(22)=(Cmd="GiveItem",Params=("PartOfPlayerName","ItemID"),Help="Gives an item to the specified player")
    Commands(23)=(Cmd="RemoveItem",Params=("PartOfPlayerName","ItemID"),Help="Remove an item from the specified player")
    Commands(24)=(Cmd="GivePremium",Params=("PartOfPlayerName"),Help="Gives premium to the specified player")
    Commands(25)=(Cmd="RemovePremium",Params=("PartOfPlayerName"),Help="Removes premium from the specified player")
    Commands(26)=(Cmd="BT_ResetAchievements",Params=("PartOfPlayerName or All"),Help="Resets accolade progress of the specified player")
    Commands(27)=(Cmd="BT_ResetExperience",Params=("None"),Help="Resets everyone experience to 0")
    Commands(28)=(Cmd="BT_ResetCurrency",Params=("None"),Help="Resets everyone's Liandri Credit balance to 0")
    Commands(29)=(Cmd="BT_ResetObjectives",Params=("None"),Help="Resets everyone completed objectives count to 0")
    Commands(30)=(Cmd="BT_UpdateMapPrefixes",Params=("None"),Help="Converts AS-* existing records to their corresponding prefixes such as STR-*")
    Commands(31)=(Cmd="CompetitiveMode",Params=("None"),Help="Starts the competitive mode")
    Commands(32)=(Cmd="SetEventDesc",Params=("Message(1024)"),Help="Sets the BestTimes MOTD")
	Commands(33)=(Cmd="SetMapRating",Params=("Tier"),Help="Sets the map tier rating")

    ConfigurableProperties(0)=(Property=BoolProperty'bGenerateBTWebsite',Description="Generate a WebBTimes.html File",AccessLevel=255,Weight=1,Hint="If Checked: BestTimes will create a WebBTimes.html file under Saves folder when a new record is set.")
    ConfigurableProperties(1)=(Property=BoolProperty'bSpawnGhost',Description="Record and Spawn Ghosts",AccessLevel=255,Weight=1,Hint="If Checked: BestTimes will record all players movements and spawn a ghost using the best player movements (ONLY FOR FAST SERVERS).")
    ConfigurableProperties(2)=(Property=BoolProperty'bDontEndGameOnRecord',Description="Don't End the Game on Record",AccessLevel=255,Weight=1,Hint="If Checked: The game will not end when a player sets a new record. bSpawnGhost must be disabled!")
    ConfigurableProperties(3)=(Property=BoolProperty'bEnhancedTime',Description="Dynamic RoundTime Limit",Weight=1,Hint="If Checked: BestTimes will adjust the RoundTimeLimit of Assault based on the record time.")
    ConfigurableProperties(4)=(Property=BoolProperty'bDisableForceRespawn',Description="Disable Instant Respawning",Weight=1,Hint="If Checked: BestTimes will not respawn dying players instantly.")
    ConfigurableProperties(5)=(Property=BoolProperty'bTriggersKillClientSpawnPlayers',Description="Kill Checkpoint Users Near Triggers",AccessLevel=255,Weight=1,Hint="If Checked: BestTimes will kill players using checkpoints who approach a trigger.")
    ConfigurableProperties(6)=(Property=BoolProperty'bClientSpawnPlayersCanCompleteMap',Description="Allow Checkpoint Users to Finish Maps",AccessLevel=255,Weight=1,Hint="If Checked: Players using checkpoints may finish solo maps.")
    ConfigurableProperties(7)=(Property=BoolProperty'bAddGhostTimerPaths',Description="Generate Ghost Time Paths",Weight=1,Hint="Whether to spawn ghost markers.")
    ConfigurableProperties(8)=(Property=IntProperty'GhostPlaybackFPS',Description="Ghost Recording Framerate",AccessLevel=255,Weight=1,Rules="2;1:25",Hint="Amount of frames recorded every second (DON'T SET THIS HIGH).")
    ConfigurableProperties(9)=(Property=IntProperty'MaxRankedPlayers',Description="Maximum Rankable Players",Weight=1,Rules="2;5:30",Hint="Amount of players to show in the ranking table and top records list.")
    ConfigurableProperties(10)=(Property=FloatProperty'TimeScaling',Description="Dynamic RoundTime Limit Scaler",Weight=1,Hint="RoundTimeLimit percent scaling.")
    ConfigurableProperties(11)=(Property=FloatProperty'CompetitiveTimeLimit',Description="RoundTime Limit for Competitive Mode",Weight=1,Hint="The time limit for the Competitive Mode.")
    ConfigurableProperties(12)=(Property=BoolProperty'bAllowCompetitiveMode',Description="Allow Competitive Mode",Weight=1)
    ConfigurableProperties(13)=(Property=IntProperty'MaxLevel',Description="Maximum Level a Player Can Become",AccessLevel=0,Weight=1,Rules="10:1000",Hint="")
    ConfigurableProperties(14)=(Property=IntProperty'PointsPerLevel',Description="Liandri Credit Bonus per Level",AccessLevel=0,Weight=1,Hint="")
    ConfigurableProperties(15)=(Property=IntProperty'ObjectivesEXPDelay',Description="Objective Experience Reward Cooldown",AccessLevel=0,Weight=1,Hint="")
    ConfigurableProperties(16)=(Property=IntProperty'DropChanceCooldown',Description="Objective Item Drop Chance Cooldown",AccessLevel=0,Weight=1,Hint="")
    ConfigurableProperties(17)=(Property=IntProperty'MinExchangeableTrophies',Description="Minimum Amount of Trophies Required",AccessLevel=0,Weight=1,Hint="")
    ConfigurableProperties(18)=(Property=IntProperty'MaxExchangeableTrophies',Description="Maximum Amount of Exchangeable Trophies",AccessLevel=0,Weight=1,Hint="")
    ConfigurableProperties(19)=(Property=IntProperty'DaysCountToConsiderPlayerInactive',Description="Amount of Days to Consider a Player Inactive",AccessLevel=0,Weight=1,Hint="If a player remains inactive for the specified amount of days then the player will be hidden from rankings.")
    ConfigurableProperties(20)=(Property=BoolProperty'bNoRandomSpawnLocation',Description="Enable Fixed Player Spawns",Weight=1,Hint="If Checked: BestTimes will force every player's spawn point to one fixed spawn point.")
    ConfigurableProperties(21)=(Property=StrProperty'EventDescription',Description="MOTD",AccessLevel=255,Weight=1,Rules="1024",Hint="Message of the day.")
    bEnableInstigatorEmpathy=true
    ConfigurableProperties(22)=(Property=BoolProperty'bEnableInstigatorEmpathy',Description="Reflect All Taken Damage from Players",AccessLevel=0,Weight=1,Hint="If checked: enemies cannot kill the enemy through means of weapons.")
    ConfigurableProperties(23)=(Property=BoolProperty'bCountSpectatorsAsPlayers',Description="Count Spectators",AccessLevel=0,Weight=1,Hint="If checked: Spectators will be counted as players for the total players.")
    ConfigurableProperties(24)=(Property=BoolProperty'bUseCompactGhostFormat',Description="Use Compact Ghost Format",AccessLevel=255,Weight=1,Hint="If checked: Use BT_ ghost packages with six-character player IDs and G- ghost labels. Existing BTGhost_ ghost packages are migrated when loaded.")
}
