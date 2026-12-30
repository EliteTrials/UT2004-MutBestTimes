//==============================================================================
// Copyright (C) 2005-2026 Eliot and .:..:. All Rights Reserved.
//==============================================================================
class BTClient_ClientReplication extends BTClient_DiscordLinkReplication
    dependson(BTClient_LevelReplication)
    dependson(BTClient_DodgeTiming)
    dependson(BTLevelCompletionEventInfo);

const MaxPendingNotices = 12;
const MaxNoticeWait = 15.0;
const MinimumBufferedSecondClick = 0.385;

enum ETitleEffectType
{
    TET_None,
    TET_Fade,
    TET_Pulse,
    TET_Blink,
    TET_Shine,
    TET_Scroll
};

//==============================================================================
// Structs

/** A structure that defines an earnable achievement. */
struct sAchievementState
{
    /** Title of the achievement e.g. "Recwhore" */
    var string Title;

    /** Description explaining what to do to earn this achievement. */
    var string Description;

    /** Icon portraying this achievement. */
    var string Icon;

    /** Progress of <type> this player has reached so far! */
    var int Progress;

    /** Amount of <type> necessary to earn this achievement. */
    var int Count;

    var int Points;
    var bool bEarned;
    var bool bCanUseAsTitle;

    var string CatId;
    var Color EffectColor;
};

struct sRecentAchievement
{
    var string Title;
    var string Icon;
    var int Points;
    var Color EffectColor;
};

/** A structure that defines a trophy. */
struct sTrophyClient
{
    /** Title of the trophy e.g. "STR-SoloMap Champion" */
    var string Title;
};

const VaultedItemAccess = 5; // BTStore.EAccess.Vaulted on the wire.

struct sPlayerItemClient
{
    var string Name;
    var string ID;
    var string ItemClass;

    var bool bEnabled;
    var byte Access;
    var byte Rarity;

    var string Desc;
    var Material IconTexture;

    var byte Count;
    var string ItemType, PreviewOverlay;
};

var(DEBUG) array<sPlayerItemClient> PlayerItems;

struct sStoreItemClient
{
    var string Name;
    var string ID;

    var int Cost;
    var byte Access;
    var byte Rarity;

    var string Desc;
    var Material IconTexture;

    var string ItemClass, ItemType, PreviewOverlay;

    var transient bool bSync;
    var transient bool bHasMeta;
    var transient bool bMetaRequested;
    var transient bool bOwned;
};

struct sCategoryClient
{
    var string Name;
    var Material IconTexture;
    var array<sStoreItemClient> CachedItems;
    var bool bItemsCached;
};

var(DEBUG) array<sCategoryClient> Categories;
var(DEBUG) bool bReceivedCategories;    // SERVER and LOCAL
var transient bool bStoreItemsPending, bStoreItemsReady, bSendingStoreItems;
var transient string StoreItemsCategory;
var transient int StoreItemsTotal;

// TODO: FIXME ugly dupe of BTAchievements.sCategory
var(DEBUG) array<struct sAchievementCategory
{
    /** Name of the category. */
    var string Name;

    /** Id of the category, this is the id that achievements can bind to using @CategoryId. */
    var string Id;

    /** The @Id of a parent sCategory for treenode building of categories. */
    var string ParentId;

    /** Icon shared by the category's achievements when they do not define one. */
    var string Icon;
}> AchievementCategories;
var(DEBUG) bool bReceivedAchievementCategories;

struct sAchievementCategoryProgress
{
    var string CategoryId;
    var int Completed;
    var int Total;
    var int EarnedPoints;
    var int TotalPoints;
};

var transient array<sAchievementCategoryProgress> AchievementSummary;
var private transient array<sAchievementCategoryProgress> PendingAchievementSummary;
var transient bool bAchievementSummaryPending, bAchievementSummaryReady;

struct sCompetitorStats
{
    var bool bReady;
    var int OverallRank;
    var int RankedPlayersCount;
    var float Rating;
    var int RankedRecords;
    var int NumberOneRecords;
    var int PersonalRecords;
    var int SoloFinishes;
    var int Objectives;
    var int Hijacks;
    var int RoundsPlayed;
    var int Accolades;
    var int AccoladePoints;
    var int Trophies;
    var int TrophiesExchanged;
    var int MedalsEarned;
    var int MedalsByTier[7];
    var int Level;
    var int Experience;
    var int Currency;
    var float PlayHours;
};

var transient sCompetitorStats CompetitorStats;

const RecentRecordLimit = 50;

struct sRecentRecordRow
{
    var int Sequence, Rank, Flags, PlayerId;
    var string MapName, PlayerName, CountryCode;
    var float RecordTime, TimeDelta, Rating;
    var int RecordedAt;
    var byte MedalMask;
};

var transient array<sRecentRecordRow> RecentRecordRows;
var transient int RecentRecordsTotal;
var private transient bool bRecentRecordsSubscribed, bRecentRecordsTopOnly, bRecentRecordsPagePending;
var private transient int RecentRecordsSubscriptionId;
var private transient int RecentRecordsServerTimestamp;
var private transient float RecentRecordsServerTimeSeconds;

struct sMedalTargetRow
{
    var int MapIndex;
    var string MapName;
    var float PersonalTime, TargetTime;
    var byte MedalMask, TargetTier, Difficulty;
    var bool bPinned, bHere, bCanRace;
};

struct sMedalTargetDifficulty
{
    var byte ID;
    var string Label;
};
var transient array<sMedalTargetDifficulty> MedalTargetDifficulties;

var transient int MedalTargetRequestSerial;
var transient bool bSentMedalTargetDifficulties;
var private transient float NextMedalTargetQuery, NextMedalTargetAction;

struct sBriefingRecap
{
    var bool bHasBaseline;
    var int RankChange, PersonalBests, LostLeads, Medals, MedalChange;
    var float RatingChange;
    var string LostMaps;
};

struct sTrialBriefing
{
    var string ServerName, Headline, Message, LinkLabel, LinkURL;
    var string WeeklyMap, PreviewMap, TargetMedal;
    var bool bWeeklyRanked;
    var string CurrentMap, ImproveLevel, ImproveMedal;
    var bool bArrival, bImprove, bCanRacePersonalBest, bHasImproveRecord;
    var float ImprovePersonalTime, ImproveTargetTime;
    var int RankedRecords, RequiredRecords, Rank, RankedPlayersCount;
    var int ImproveRank, WeeklyRank, WeeklyMapId, GhostPlayerId;
    var int DailyTrophiesResetSeconds;
    var float Rating, PersonalTime, TargetTime;
    var sBriefingRecap Recap;
    var byte ImproveMedalMask;
};

struct sDailyTrophy
{
    var string MapName, Description;
    var int Credits;
    var bool bEarned;
};

var transient sBriefingRecap BriefingRecap;
var transient sTrialBriefing TrialBriefing;
var transient array<sDailyTrophy> DailyTrophies;
var transient array<sAchievementState> BriefingAchievements;
var transient float DailyTrophiesResetAt;
var transient int TrialBriefingSerial;
var transient int BriefingActionSerial;
var private transient sTrialBriefing IncomingTrialBriefing;
var private transient array<sDailyTrophy> IncomingDailyTrophies;
var private transient array<sAchievementState> IncomingBriefingAchievements;
var private transient float NextBriefingRequest, NextBriefingRefresh, NextBriefingAction;
var private transient bool bSentTrialBriefing, bTrialBriefingDirty;
var transient bool bBriefingSpawnPending, bOpenTrialBriefing;
var transient int BriefingGhostMapId;
//==============================================================================

//==============================================================================
// REPLICATED VARIABLES

/** The states of all achievements that this player is working on. */
var(DEBUG) array<sAchievementState> AchievementsStates;
var(DEBUG) array<sRecentAchievement> RecentAchievements;

struct sRewardNotice
{
    var Info EventInfo;
    var float ExpiresAt;
};

struct sPendingRecordMedalEvent
{
    var byte MedalMask, NewMedals;
    var int MedalTotal;
    var float DeliverAt;
};

var transient array<sRewardNotice> RewardNotices;
var transient array<sPendingRecordMedalEvent> PendingRecordMedalEvents;

/** The Trophies that this player has earned via Challenges. */
var(DEBUG) array<sTrophyClient> Trophies;

/** The availabe items for sale and bought. */
var(DEBUG) array<sStoreItemClient> Items;

// --NOT REPLICATED
var(DEBUG) transient bool bItemsTransferComplete, bPlayerItemsRequestStarted;
var transient int PlayerItemsTotal;
var transient int DetailsQuerySerial;

// TextBox used by console commands
// Cleared when F12 is pressed
var(DEBUG) array<string> Text;

// Player's id = PlayerIndex + 1
var int PlayerId;
// The rank position of this user, and the solo rank of this user
var int Rank, SoloRank;
var transient int RankingQualificationProgress, PublishedRating;
var(DEBUG) string Title;
struct sPersonalTitle
{
    var string Title;
    var Color EffectColor;
    var ETitleEffectType EffectType;
};

var bool bHasPersonalTitles;
var transient bool bPersonalTitlesReady;
var transient int PersonalTitlesRevision;
var transient array<sPersonalTitle> PersonalTitles;
var private transient float NextPersonalTitlesRequest, NextServerPersonalTitlesRequest;

var Color PersonalTitleEffectColor;
var ETitleEffectType PersonalTitleEffectType;

// Pawn of this user
var Pawn myPawn;

struct sRunTimer
{
    var float StartedAt, StoppedAt;
    var bool bStarted, bStopped;
};

var transient sRunTimer RunTimer;
var private transient float RunTimerClockOffset, RunTimerClockRequestAt, NextRunTimerClockSync;
var private transient bool bRunTimerClockSynced;
var float PersonalTime; // Best time for this player
var byte PersonalMedalMask;

struct sSpectatorFireTiming
{
    var Pawn SourcePawn;
    var float EventTime;
    var int PackedCooldown, DeltaMilliseconds;
};

var transient sSpectatorFireTiming SpectatorFireTiming;
var private transient float NextFireTimingUpdate;
var private transient Weapon FireTimingWeapon;
var transient BTClient_DodgeTiming.sDodgeTiming SpectatorDodgeTiming;
var private transient float NextDodgeTimingUpdate;

// Keep local pawn and input references on this actor so they are cleared with its lifecycle.
struct sDodgeTimingTrackerState
{
    var BTClient_DodgeTiming.sDodgeTiming Timing;
    var float ReadySince[4], LastTapAt, CooldownStartedAt;
    var byte ReadyDirections, LastMovementDirections;
    var Actor.EDoubleClickDir LastTapDirection, PreviousDirection, PreviousPawnDirection;
    var bool bWasFalling, bHasCooldownStart;
    var float NextSendAt, NextRefreshAt, LastSentEventAt;
    var byte LastSentWalls, LastSentDirection;
    var bool bSentRecovery, bSentDodgeInProgress;
};

var private transient sDodgeTimingTrackerState LocalDodgeTiming;
var private transient PlayerInput DodgeMovementInput;
var private transient float NextDodgeInputLookupAt, BufferedDodgeTapAt, DodgeBufferCooldownStartedAt;
var private transient Pawn DodgeBufferPawn;
var private transient Actor.EDoubleClickDir BufferedDodgeTap, PreviousDodgeBufferDirection;
var private transient bool bDodgeTraceInitialized, bDodgeTraceHasDone;
var private transient float DodgeTraceLastTime, DodgeTraceLastTimer, DodgeTraceDoneAt;
var private transient Actor.EDoubleClickDir DodgeTraceLastDirection, DodgeTraceLastPawnDirection;

struct sLocalFireModeTiming
{
    var int FireCount;
    var float ObservedDeadline, ReadyAt, CooldownLength;
};

struct sLocalFireTiming
{
    var Weapon TrackedWeapon;
    var sLocalFireModeTiming Modes[2];
    var int CooldownMode;
    var float Delta, EventAt, DeniedUntil, LastRelayedAt, NextRelayAt;
    var bool bShow;
};

var private transient sLocalFireTiming LocalFireTiming;

struct sLevelMenuEntry
{
    var int MapIndex;
    var string Title, RecordName, Prerequisite, TopHolders;
    var int RecordCount, PersonalRank;
    var float TopTime, PersonalTime;
    var bool bCanEnter, bLocked, bCanResumeCheckpoint, bHasPersonalGhost;
};

var transient int LevelMenuRequestSerial;
var transient array<sLevelMenuEntry> CachedLevelMenuEntries, SentLevelMenuEntries;
var transient GUIComponent LevelMenuView;
var private transient float NextLevelMenuRequestTime, NextLevelSelectionTime;

var bool bCanResumeCheckpoint;
var vector CheckpointResumeStart;

var transient GUIComponent CheckpointHistoryView;
var transient int CheckpointHistoryRequestSerial;
var private transient float NextCheckpointHistoryRequestTime, NextCheckpointRestoreTime;

struct sGhostSpectatorRecord
{
    var int MapIndex, PlayerId;
    var int Rank;
    var string PlayerName;
    var float RecordTime;
    var Texture CountryFlag;
    var bool bPersonalBest;
};

var transient array<sGhostSpectatorRecord> GhostSpectatorRecords;
var BTClient_LevelReplication.sPersonalLevelRecords PersonalLevelRecords;
var transient float HUDTestRecordFlashUntil, HUDTestEndMsgUntil;
var transient string HUDTestEndMsg;
var transient int QuickStartCountdown;
var transient float QuickStartTickAt;
var transient float CheckpointLifeNoticeAt;
var transient int CheckpointLifeNoticeCount;
var transient bool bCheckpointLifeEarned, bShowCheckpointLifeNotice;

var int BTLevel;
// Not to be confused with actual Ranking Points!
var int BTPoints;
var int APoints;
var int BTWage;
var bool bIsPremiumMember;

var string CountryCode;
var transient Texture CountryFlag;

var Color PreferedColor;
// Server-side preference for this player's subsequent ghost watches.
var bool bLoopGhostWatch;

/** Percentage progress of the next level. */
var float BTExperience;
var float LastObjectiveCompletedTime;
var float LastDropChanceTime;
// LOCAL ONLY
var float LastRenderedBTExperience;
var float LastRenderedBTLevel;
var float BTExperienceChangeTime;
var float BTExperienceDiff;
//----

var float ClientMatchStartTime;

var Pawn ProhibitedCappingPawn;
var BTCheckpointReplicationInfo CPRI;
var Pawn ClientSpawnPawn;
var int CheckpointLivesRemaining;
var bool bRestoreCheckpointLives, bCheckpointLivesSpawn, bForcedCheckpointRespawn;
var bool bCheckpointCleared;

/** This player team's index, @MRI.Teams. */
var int EventTeamIndex;

var BTClient_LevelReplication PlayingLevel;
var byte SpawnPing;

//==============================================================================

//==============================================================================
// CLIENTSIDE VARIABLES
var /**bNetOwner*/ BTClient_Config Options;

//==============================================================================
// SERVERSIDE VARIABLES
var int PlayerIndex;               // Cached slot of the PDat.Player list for this player
var bool bReceivedRankings;
var bool bAutoPress;
var bool bPermitBoosting;
var bool bWantsToWage;
var int AmountToWage;
var transient float LastFlexTime;

// SIMULATED, only relevant to owner and server
var BTClient_MutatorReplicationInfo MRI;
var BTGUI_PlayerRankingsReplicationInfo Rankings[3];
var BTGUI_RecordRankingsReplicationInfo RecordsPRI;
var transient BTClient_RankingsPanel RankingsView;
var transient string PendingRecordsSource, PendingRecordsQuery;

var /**TEMP*/ string ClientMessage;
var transient byte CompletionMedalMask, CompletionNewMedals;
var transient byte CompletionMedalImpactMask;
var transient int CompletionMedalTotal, CompletionMedalsEarned;
var transient float CompletionMedalsUntil, CompletionMedalsStartedAt;
var transient BTLevelCompletionEventInfo CompletionNotice;
var private transient BTClient_ClientReplication LastSpectatedClient;
var private transient float SpectatedClientValidUntil;
var transient bool bTraceCompletionNotices;
var transient float CompletionRewardY;
var transient array<BTLevelCompletionEventInfo> PendingCompletionNotices;

replication
{
    reliable if( bNetInitial )
        CountryCode;

    /**should only be replicated to spectators!*/
    reliable if( bNetDirty )
        PersonalTime, PersonalMedalMask, Rank, SoloRank,
        BTLevel, BTExperience, BTPoints, APoints, BTWage,
        PreferedColor, bIsPremiumMember, Title, PersonalTitleEffectColor, PersonalTitleEffectType, EventTeamIndex,
        PlayingLevel,
        CPRI;

    reliable if (bNetInitial || bNetDirty)
        RunTimer, PlayerId;

    reliable if (bNetOwner && bNetDirty)
        PersonalLevelRecords, bHasPersonalTitles;

    reliable if( bNetOwner )
        ProhibitedCappingPawn, bCanResumeCheckpoint, CheckpointResumeStart,
        bOpenTrialBriefing;

    reliable if( Role == ROLE_Authority )
        // Reset Timer
        ClientMatchStarting,

        // Stats
        ClientSendAchievementState, ClientAchievementAccomplished, ClientAchievementProgressed, ClientCleanAchievements,
        ClientAchievementCategoriesCompleted, ClientAchievementStatesCompleted,
        ClientSendTrophy, ClientTrophyEarned, ClientCleanTrophies,
        ClientSendItem, ClientSendStoreCategory, ClientSendAchievementCategory,
        ClientBeginPlayerItems, ClientSendItemsCompleted, ClientSendStoreItemsCompleted, ClientSendItemMeta,
        ClientShowKeyActivationFeedback,
        ClientSendPlayerItem, ClientNotifyItemUpdated, ClientNotifyItemRemoved;

    reliable if (Role == ROLE_Authority)
        ClientBeginTrialBriefing, ClientSetBriefingMessage, ClientSetBriefingLink, ClientSetBriefingLostMaps,
        ClientReceiveDailyTrophy, ClientReceiveBriefingAchievement, ClientEndTrialBriefing, ClientInvalidateTrialBriefing;

    // RPCs route to the owning connection. bNetOwner is temporary during property replication.
    reliable if (Role == ROLE_Authority)
        ClientRankingUpdated, ClientBeginPersonalTitles, ClientAddPersonalTitle,
        ClientFinishPersonalTitles, ClientInvalidatePersonalTitles;

    reliable if (Role == ROLE_Authority)
        ClientSetPersonalLevelRecords;

    // unreliable
    reliable if( Role == ROLE_Authority )
        ClientSendText, ClientCleanText, ClientSendMessage, ClientSendConsoleMessage;

    reliable if (Role == ROLE_Authority)
        ClientReceiveLevelMenuEntry, ClientLevelMenuReady, ClientLevelSelectionResult,
        ClientBriefingActionResult,
        ClientBeginRecentRecords, ClientAddRecentRecord, ClientUpdateRecentRecord, ClientEndRecentRecords,
        ClientBeginMedalTargetPage, ClientAddMedalTargetRow, ClientEndMedalTargetPage,
        ClientMedalTargetActionResult, ClientAddMedalTargetDifficulty,
        ClientOpenCheckpointMenu, ClientCheckpointLifeNotice,
        ClientCheckpointHistoryEntry, ClientCheckpointHistoryComplete, ClientCheckpointActionResult,
        ClientClearGhostSpectatorRecords, ClientSetGhostSpectatorRecord,
        ClientReceiveCompetitorStats, ClientReceiveAchievementSummary, ClientShowRecordMedals, ClientShowLevelCompletion,
        ClientTestRecordRowFlash, ClientTestEndMsg,
        ClientAchievementSummaryCompleted, ClientInvalidateAchievementSummary,
        ClientStoreCategoriesCompleted, ClientBeginStoreItems;

    reliable if( Role < ROLE_Authority )
        ServerSetPreferedColor, ServerSetLoopGhostWatch,
        ServerRequestAchievementCategories, ServerRequestAchievementsByCategory,
        ServerSetPersonalTitle, ServerRequestPersonalTitles,
        ServerRequestAchievementSummary, ServerRequestCompetitorStats,
        ServerRequestPlayerCurrency,
        ServerRequestPlayerItems, ServerRequestStoreItems, ServerSetItemEquipped,
        ServerUnequipAllPlayerItems,
        ServerRequestTrialBriefing, ServerFinishTrialBriefing,
        ServerPlayBriefingTrial, ServerRequestMedalTarget, ServerMedalTargetAction,
        ServerRequestPlayerRanks, ServerRequestRecordRanks, ServerQueryRecentRecords,
        ServerPerformQuery,
        ServerRequestLevelMenu, ServerSelectTrialLevel,
        ServerRequestCheckpointHistory, ServerRestoreCheckpointHistory, ServerClearCheckpoint;

    unreliable if( Role < ROLE_Authority )
        ServerUpdateFireTiming, ServerUpdateDodgeTiming, ServerRequestRunTimerClock;

    unreliable if (Role == ROLE_Authority)
        ClientReceiveSpectatorFireTiming, ClientReceiveSpectatorDodgeTiming, ClientReceiveRunTimerClock;
}

static simulated function BTClient_ClientReplication GetCRI( PlayerReplicationInfo PRI )
{
    local LinkedReplicationInfo LRI;

    if (PRI == none || PRI.bDeleteMe) {
        return none;
    }
    for( LRI = PRI.CustomReplicationInfo; LRI != none; LRI = LRI.NextReplicationInfo )
    {
        if (LRI.bDeleteMe) {
            return none;
        }
        if( BTClient_ClientReplication(LRI) != none )
        {
            return BTClient_ClientReplication(LRI);
        }
    }
    return none;
}

simulated final function BTClient_ClientReplication ResolveSpectatedClient(PlayerController viewer)
{
    local Actor target;
    local Controller realTarget;
    local PlayerReplicationInfo viewedPRI;
    local BTClient_ClientReplication client;
    local bool bSpectating;

    if (viewer == none || viewer.bDeleteMe || viewer.PlayerReplicationInfo == none
        || viewer.PlayerReplicationInfo.bDeleteMe) {
        LastSpectatedClient = none;
        return self;
    }

    bSpectating = viewer.PlayerReplicationInfo.bIsSpectator || viewer.PlayerReplicationInfo.bOnlySpectator;
    target = viewer.ViewTarget;
    if (target != none && target.bDeleteMe) {
        target = none;
    }
    if ((target != none && target == viewer.Pawn) || (target == viewer && !bSpectating)) {
        LastSpectatedClient = none;
        return self;
    }

    if (Pawn(target) != none) {
        viewedPRI = Pawn(target).PlayerReplicationInfo;
    } else if (Controller(target) != none && target != viewer) {
        viewedPRI = Controller(target).PlayerReplicationInfo;
    } else {
        viewedPRI = PlayerReplicationInfo(target);
    }

    if (viewedPRI == none && bSpectating && (target == none || target == viewer || Pawn(target) != none)) {
        realTarget = viewer.RealViewTarget;
        if (realTarget != none && !realTarget.bDeleteMe && realTarget != viewer) {
            viewedPRI = realTarget.PlayerReplicationInfo;
        }
    }

    if (viewedPRI != none && !viewedPRI.bDeleteMe && viewedPRI != viewer.PlayerReplicationInfo) {
        client = GetCRI(viewedPRI);
        if (client != none && !client.bDeleteMe && client != self) {
            LastSpectatedClient = client;
            SpectatedClientValidUntil = Level.TimeSeconds + 1.0;
            return client;
        }
    } else if (viewedPRI == viewer.PlayerReplicationInfo
        || (target != none && target != viewer && Pawn(target) == none && Controller(target) == none)) {
        LastSpectatedClient = none;
        return self;
    }

    // Keep the watched replication actor briefly while its pawn is replaced.
    if (bSpectating && LastSpectatedClient != none && !LastSpectatedClient.bDeleteMe
        && Level.TimeSeconds < SpectatedClientValidUntil) {
        return LastSpectatedClient;
    }
    LastSpectatedClient = none;
    return self;
}

// Server hooks
delegate OnRequestAchievementCategories( PlayerController requester, BTClient_ClientReplication CRI );
delegate OnRequestAchievementsByCategory( PlayerController requester, BTClient_ClientReplication CRI, string catID );
delegate OnRequestPersonalTitles(BTClient_ClientReplication client);
delegate OnSetPersonalTitle( BTClient_ClientReplication CRI, string title );
delegate OnRequestAchievementSummary(BTClient_ClientReplication client);
delegate OnRequestCompetitorStats(BTClient_ClientReplication client);
delegate OnRequestTrialBriefing(BTClient_ClientReplication client);
delegate OnFinishTrialBriefing(BTClient_ClientReplication client, bool bPlay, bool bRace);
delegate string OnPlayBriefingTrial(BTClient_ClientReplication client, string trophyMap)
{
    return "The selected trial is unavailable.";
}
delegate OnBriefingActionResult(int requestId, string status);
delegate OnRequestMedalTarget(BTClient_ClientReplication client, int requestId, int page, byte tier, byte difficulty, bool bPinned);
delegate OnMedalTargetAction(BTClient_ClientReplication client, int requestId, int mapIndex, string mapName, byte action);
delegate OnBeginMedalTargetPage(int requestId, int page, int pages, int total);
delegate OnAddMedalTargetRow(int requestId, sMedalTargetRow row);
delegate OnEndMedalTargetPage(int requestId);
delegate OnMedalTargetActionResult(int requestId, string status, bool bPinned);

delegate OnQueryRecentRecords(BTClient_ClientReplication client, int subscriptionId, bool bTopOnly, bool bUnsubscribe);
delegate OnRecentRecordsChanged();

static final function int GetRecentRecordLimit()
{
    return RecentRecordLimit;
}

final simulated function SetRecentRecordsSubscribed(bool bSubscribe, optional bool bTopOnly)
{
    if (bRecentRecordsSubscribed == bSubscribe && (!bSubscribe || bRecentRecordsTopOnly == bTopOnly)) {
        return;
    }

    bRecentRecordsSubscribed = bSubscribe;
    bRecentRecordsTopOnly = bTopOnly;
    bRecentRecordsPagePending = bSubscribe;
    RecentRecordRows.Length = 0;
    RecentRecordsTotal = -1;
    if (bSubscribe) {
        ++RecentRecordsSubscriptionId;
    }
    ServerQueryRecentRecords(RecentRecordsSubscriptionId, bTopOnly, !bSubscribe);
}

final simulated function RequestNextRecentRecordsPage()
{
    if (!bRecentRecordsSubscribed || bRecentRecordsPagePending || RecentRecordRows.Length >= RecentRecordsTotal) {
        return;
    }

    bRecentRecordsPagePending = true;
    ServerQueryRecentRecords(RecentRecordsSubscriptionId, bRecentRecordsTopOnly, false);
}

final simulated function int GetRecentRecordsReferenceTimestamp()
{
    if (RecentRecordsServerTimestamp <= 0 || Level == none) {
        return 0;
    }

    return RecentRecordsServerTimestamp + Max(0, int(Level.TimeSeconds - RecentRecordsServerTimeSeconds));
}

final function ServerQueryRecentRecords(int subscriptionId, bool bTopOnly, bool bUnsubscribe)
{
    if (Owner != none && subscriptionId > 0) {
        OnQueryRecentRecords(self, subscriptionId, bTopOnly, bUnsubscribe);
    }
}

final simulated function ClientBeginRecentRecords(int subscriptionId, int serverTimestamp)
{
    if (bRecentRecordsSubscribed && RecentRecordsSubscriptionId == subscriptionId) {
        RecentRecordsServerTimestamp = serverTimestamp;
        RecentRecordsServerTimeSeconds = Level.TimeSeconds;
    }
}

final simulated function ClientAddRecentRecord(int subscriptionId, sRecentRecordRow row)
{
    if (bRecentRecordsSubscribed && RecentRecordsSubscriptionId == subscriptionId && bRecentRecordsPagePending) {
        // The server walks both retained rings from newest to oldest.
        RecentRecordRows[RecentRecordRows.Length] = row;
    }
}

final simulated function ClientUpdateRecentRecord(int subscriptionId, sRecentRecordRow row, int total, int evictedSequence)
{
    local int i;

    if (!bRecentRecordsSubscribed || RecentRecordsSubscriptionId != subscriptionId) {
        return;
    }

    if (total > 0) {
        // A newly accepted record precedes every row in the in-flight page.
        RecentRecordRows.Insert(0, 1);
        RecentRecordRows[0] = row;
        for (i = RecentRecordRows.Length - 1; i > 0 && evictedSequence > 0; --i) {
            if (RecentRecordRows[i].Sequence == evictedSequence) {
                RecentRecordRows.Remove(i, 1);
                break;
            }
        }
        RecentRecordsTotal = total;
    } else {
        for (i = 0; i < RecentRecordRows.Length; ++i) {
            if (RecentRecordRows[i].Sequence == row.Sequence) {
                RecentRecordRows[i] = row;
                break;
            }
        }
        if (i == RecentRecordRows.Length) {
            return;
        }
    }

    OnRecentRecordsChanged();
}

final simulated function ClientEndRecentRecords(int subscriptionId, int total)
{
    if (bRecentRecordsSubscribed && RecentRecordsSubscriptionId == subscriptionId && bRecentRecordsPagePending) {
        RecentRecordsTotal = total;
        bRecentRecordsPagePending = false;
        OnRecentRecordsChanged();
    }
}

final function ServerRequestMedalTarget(int requestId, int page, byte tier, byte difficulty, bool bPinned)
{
    if (PlayerIndex >= 0 && Level.TimeSeconds >= NextMedalTargetQuery) {
        NextMedalTargetQuery = Level.TimeSeconds + 0.35;
        OnRequestMedalTarget(self, requestId, page, tier, difficulty, bPinned);
    }
}

final function ServerMedalTargetAction(int requestId, int mapIndex, string mapName, byte action)
{
    if (PlayerIndex < 0 || Level.TimeSeconds < NextMedalTargetAction || action > 2) {
        ClientMedalTargetActionResult(requestId, "Please try again.");
        return;
    }
    NextMedalTargetAction = Level.TimeSeconds + 0.5;
    OnMedalTargetAction(self, requestId, mapIndex, mapName, action);
}

final simulated function ClientBeginMedalTargetPage(int requestId, int page, int pages, int total)
{
    OnBeginMedalTargetPage(requestId, page, pages, total);
}

final simulated function ClientAddMedalTargetRow(int requestId, sMedalTargetRow row)
{
    OnAddMedalTargetRow(requestId, row);
}

final simulated function ClientEndMedalTargetPage(int requestId)
{
    OnEndMedalTargetPage(requestId);
}

final simulated function ClientMedalTargetActionResult(int requestId, string status, optional bool bPinned)
{
    OnMedalTargetActionResult(requestId, status, bPinned);
}

final simulated function ClientAddMedalTargetDifficulty(byte id, string label)
{
    local int index;

    index = MedalTargetDifficulties.Length;
    MedalTargetDifficulties.Length = index + 1;
    MedalTargetDifficulties[index].ID = id;
    MedalTargetDifficulties[index].Label = label;
}

delegate OnRequestPlayerCurrency( PlayerController requester, BTClient_ClientReplication CRI );
delegate OnRequestPlayerItems( PlayerController requester, BTClient_ClientReplication CRI, string filter );
delegate OnSetPlayerItemEquipped(BTClient_ClientReplication client, string itemId, bool bEquip);
delegate OnUnequipAllPlayerItems(BTClient_ClientReplication client);

delegate OnRequestStoreItems( PlayerController requester, BTClient_ClientReplication CRI, string filter );

delegate string OnResumeCheckpoint(PlayerController player);
delegate string OnRequestCheckpointHistory(BTClient_ClientReplication client, int requestId);
delegate string OnClearCheckpoint(BTClient_ClientReplication client);
delegate string OnRestoreCheckpointHistory(BTClient_ClientReplication client, int snapshotId);

// UI hooks
delegate OnClientNotify( string message, byte ranksId );

delegate OnAchievementStateReceived( int index );
delegate OnAchievementCategoryReceived( int index );
delegate OnAchievementCategoriesCompleted();
delegate OnAchievementStatesCompleted( string categoryId );

delegate OnPlayerItemReceived( int index );
delegate OnPlayerItemRemoved( int index );
delegate OnPlayerItemUpdated( int index );
delegate OnPlayerItemsTransferChanged();

delegate OnStoreItemReceived( int index );
delegate OnStoreItemsCompleted();
delegate OnStoreCategoriesCompleted();
delegate OnStoreItemsStarted();

delegate OnLevelMenuReady(int requestId, bool bReceived);
delegate OnLevelSelectionResult(int requestId, string errorText);

delegate OnCheckpointHistoryEntry(int requestId, int snapshotId, float elapsed, bool bCurrent, string label);
delegate OnCheckpointHistoryComplete(int requestId, string errorText, bool bRetry);
delegate OnCheckpointActionResult(int requestId, string errorText);

simulated event PostBeginPlay()
{
    super.PostBeginPlay();
    if( Level.NetMode != NM_DedicatedServer )
    {
        if( Role == ROLE_Authority && Level.GetLocalPlayerController() == Owner ) // e.g. offline client
        {
            InitializeClient();
        }
    }
}

simulated event PostNetBeginPlay()
{
    super.PostNetBeginPlay();
    if (Role < ROLE_Authority && bNetOwner) {
        InitializeClient();
    }
}

simulated event PostNetReceive()
{
    super.PostNetReceive();
    if (bNetOwner && Options != none && Options.bAutoBehindView) {
        Level.GetLocalPlayerController().BehindView(true);
    }
}

function Reset()
{
    local PlayerController player;

    ClearTimingReferences();
    super.Reset();
    player = PlayerController(Owner);
    if (bBriefingSpawnPending && player != none && player.PlayerReplicationInfo != none) {
        player.PlayerReplicationInfo.bOutOfLives = true;
    }
}

simulated function InitializeClient( optional BTClient_Interaction myInter )
{
    Options = class'BTClient_Config'.static.FindSavedData();
    if( Options == none )
    {
        Log( "BTClient_Config not found!", Name );
    }

    ServerSetPreferedColor( Options.PreferedColor );
    ServerSetLoopGhostWatch( Options.bLoopGhostWatch );
}

function bool SetActiveLevel( BTClient_LevelReplication myLevel )
{
    local Pawn p;

    if (bBriefingSpawnPending) {
        return false;
    }

    if( !MRI.OnPlayerChangeLevel( Controller(Owner), self, myLevel ) )
        return false;

    PlayingLevel = myLevel;
    NetUpdateTime = Level.TimeSeconds - 1;

    p = Controller(Owner).Pawn;
    Level.Game.RestartPlayer( Controller(Owner) );
    Controller(Owner).PawnDied( p );
    if( p != none )
        p.Destroy();

    return true;
}

function ServerSetPreferedColor( Color newPreferedColor )
{
    PreferedColor = newPreferedColor;
}

function ServerSetLoopGhostWatch(bool bEnabled)
{
    bLoopGhostWatch = bEnabled;
}

simulated function ClientSendMessage(
    class<BTClient_LocalMessage> messageClass,
    string message,
    optional byte switch,
    optional PlayerReplicationInfo PRI2)
{
    // Temporary copy for the LocalMessage class to copy.
    ClientMessage = message;
    PlayerController(Owner).ReceiveLocalizedMessage( messageClass,
        int(switch),
        PlayerController(Owner).PlayerReplicationInfo, PRI2,
        self
    );
}

final function float GetPingCompensationInTime()
{
    return FMin(SpawnPing*4, 80.0)/1000.0;
}

final function PlayerSpawned()
{
    SetRunTimerStart(Level.TimeSeconds + GetPingCompensationInTime());
}

final function RestoreCheckpointTimer(float elapsed)
{
    SetRunTimerStart(Level.TimeSeconds - FMax(0.0, elapsed));
}

final function SetRunTimerStart(float startedAt)
{
    local sRunTimer timer;

    timer.StartedAt = startedAt;
    timer.bStarted = true;
    RunTimer = timer;
    NetUpdateTime = Level.TimeSeconds - 1.0;
}

final function ResumeRunTimer()
{
    if (RunTimer.bStopped) {
        SetRunTimerStart(RunTimer.StartedAt);
    }
}

final function StopRunTimer()
{
    local sRunTimer timer;

    if (RunTimer.bStarted && !RunTimer.bStopped) {
        // Assign the whole replicated struct so UE2 marks the property dirty.
        timer = RunTimer;
        timer.StoppedAt = Level.TimeSeconds;
        timer.bStopped = true;
        RunTimer = timer;
        NetUpdateTime = Level.TimeSeconds - 1.0;
    }
}

final simulated function UpdateRunTimerClock()
{
    if (Role < ROLE_Authority && Level.TimeSeconds >= NextRunTimerClockSync) {
        RunTimerClockRequestAt = Level.TimeSeconds;
        NextRunTimerClockSync = Level.TimeSeconds + 2.0;
        ServerRequestRunTimerClock(RunTimerClockRequestAt);
    }
}

private final function ServerRequestRunTimerClock(float clientTime)
{
    if (Level.TimeSeconds >= NextRunTimerClockSync) {
        NextRunTimerClockSync = Level.TimeSeconds + 1.0;
        ClientReceiveRunTimerClock(clientTime, Level.TimeSeconds);
    }
}

private final simulated function ClientReceiveRunTimerClock(float clientTime, float serverTime)
{
    if (clientTime == RunTimerClockRequestAt) {
        // Estimate the client time at which the server handled the request.
        RunTimerClockOffset = serverTime - (clientTime + Level.TimeSeconds)*0.5;
        bRunTimerClockSynced = true;
        NextRunTimerClockSync = Level.TimeSeconds + 15.0;
    }
}

final simulated function float GetRunTimerElapsed(BTClient_ClientReplication source)
{
    if (source == none || !source.RunTimer.bStarted) {
        return 0.0;
    }

    if (source.RunTimer.bStopped) {
        return FMax(0.0, source.RunTimer.StoppedAt - source.RunTimer.StartedAt);
    }

    if (Role < ROLE_Authority && !bRunTimerClockSynced) {
        return 0.0;
    }

    return FMax(0.0, (Level.TimeSeconds + RunTimerClockOffset) - source.RunTimer.StartedAt);
}

function ClientSetPersonalTime( float CPT )
{
    PersonalTime = CPT;
}

simulated final function ClientSetPersonalLevelRecords(
    BTClient_LevelReplication.sPersonalLevelRecords records)
{
    PersonalLevelRecords = records;
}

static final function int GetFireTimingRemaining(int packedCooldown)
{
    local int remaining;

    remaining = packedCooldown & 65535;
    if (remaining >= 32768) {
        remaining -= 65536;
    }
    return remaining;
}

final simulated function sLocalFireTiming GetLocalFireTiming()
{
    return LocalFireTiming;
}

final simulated function ClearLocalFireTiming()
{
    local sLocalFireTiming emptyTiming;

    LocalFireTiming.TrackedWeapon = none;
    emptyTiming.TrackedWeapon = none;
    LocalFireTiming = emptyTiming;
}

final simulated function UpdateLocalFireTiming(PlayerController player, bool bRelay)
{
    if (player == none) {
        ClearLocalFireTiming();
        return;
    }
    if (player.bDeleteMe || player.Level == none) {
        ClearLocalFireTiming();
        return;
    }

    TrackLocalFireTiming(player);
    if (bRelay) {
        RelayLocalFireTiming(player);
    }
}

final simulated function ObserveLocalFirePress(PlayerController player, byte key)
{
    local WeaponFire mode;
    local string binding, keyName;
    local byte modeIndex;
    local float timeLeft;

    if (player == none || player.bDeleteMe || player.Level == none
        || !LocalFireTiming.bShow || LocalFireTiming.TrackedWeapon == none
        || player.Pawn == none || player.Pawn.Weapon != LocalFireTiming.TrackedWeapon
        || player.ViewTarget != player.Pawn || player.Level.Pauser != none) {
        return;
    }

    keyName = player.ConsoleCommand("KEYNAME" @ int(key));
    binding = " " $ Caps(Repl(player.ConsoleCommand("KEYBINDING" @ keyName), "|", " ")) $ " ";
    if (InStr(binding, " ALTFIRE ") >= 0) {
        modeIndex = 1;
    } else if (InStr(binding, " FIRE ") < 0) {
        return;
    }

    mode = LocalFireTiming.TrackedWeapon.GetFireMode(modeIndex);
    if (mode != none) {
        timeLeft = mode.NextFireTime - player.Level.TimeSeconds - mode.PreFireTime;
        if (timeLeft > 0.0) {
            LocalFireTiming.EventAt = player.Level.TimeSeconds;
            LocalFireTiming.Delta = -timeLeft;
            LocalFireTiming.DeniedUntil = LocalFireTiming.EventAt + 0.25;
        }
    }
}

private simulated function TrackLocalFireTiming(PlayerController player)
{
    local Weapon weapon;
    local WeaponFire mode;
    local int i;
    local float now, deadline;
    local bool bWeaponChanged, bFired;

    if (player.Pawn != none && player.Pawn.Health > 0 && player.ViewTarget == player.Pawn) {
        weapon = player.Pawn.Weapon;
    }
    if (weapon == none || weapon.ClientState != WS_ReadyToFire) {
        ClearLocalFireTiming();
        return;
    }

    now = player.Level.TimeSeconds;
    bWeaponChanged = weapon != LocalFireTiming.TrackedWeapon;
    if (bWeaponChanged) {
        LocalFireTiming.TrackedWeapon = weapon;
        LocalFireTiming.CooldownMode = 0;
        LocalFireTiming.Delta = 0.0;
        LocalFireTiming.EventAt = -1.0;
        LocalFireTiming.DeniedUntil = 0.0;
        LocalFireTiming.bShow = false;
        LocalFireTiming.LastRelayedAt = 0.0;
        LocalFireTiming.NextRelayAt = 0.0;
    }

    for (i = 0; i < 2; ++i) {
        mode = weapon.GetFireMode(i);
        if (mode == none || (i == 1 && mode == weapon.GetFireMode(0))) {
            continue;
        }

        deadline = mode.NextFireTime;
        // Some modes reuse their fire counter or only advance the native cooldown deadline.
        bFired = mode.FireCount > LocalFireTiming.Modes[i].FireCount
            || (deadline > LocalFireTiming.Modes[i].ObservedDeadline
                && deadline > now + FMax(mode.PreFireTime, 0.01));
        if (bWeaponChanged) {
            LocalFireTiming.Modes[i].ReadyAt = FMax(now, deadline);
            LocalFireTiming.Modes[i].CooldownLength = FMax(mode.FireRate, deadline - now);
            if (deadline > now && (!LocalFireTiming.bShow
                || deadline > LocalFireTiming.Modes[LocalFireTiming.CooldownMode].ReadyAt)) {
                LocalFireTiming.CooldownMode = i;
                LocalFireTiming.bShow = true;
            }
        } else if (bFired) {
            LocalFireTiming.Delta = FMax(0.0, now - LocalFireTiming.Modes[i].ReadyAt);
            LocalFireTiming.EventAt = now;
            LocalFireTiming.Modes[i].ReadyAt = FMax(now, deadline);
            LocalFireTiming.Modes[i].CooldownLength = FMax(deadline - now, 0.01);
            LocalFireTiming.CooldownMode = i;
            LocalFireTiming.bShow = true;
        }
        LocalFireTiming.Modes[i].ObservedDeadline = deadline;
        LocalFireTiming.Modes[i].FireCount = mode.FireCount;
    }
}

private simulated function RelayLocalFireTiming(PlayerController player)
{
    local float now, readyAt;

    now = player.Level.TimeSeconds;
    readyAt = LocalFireTiming.Modes[LocalFireTiming.CooldownMode].ReadyAt;
    if (LocalFireTiming.TrackedWeapon == none
        || LocalFireTiming.EventAt < 0.0
        || LocalFireTiming.EventAt <= LocalFireTiming.LastRelayedAt
        || now < LocalFireTiming.NextRelayAt
        || (now - LocalFireTiming.EventAt >= 1.0 && now - readyAt >= 0.35)) {
        return;
    }

    LocalFireTiming.LastRelayedAt = LocalFireTiming.EventAt;
    LocalFireTiming.NextRelayAt = now + 0.1;
    PublishFireTiming(player.Pawn, LocalFireTiming.EventAt, readyAt,
        LocalFireTiming.Modes[LocalFireTiming.CooldownMode].CooldownLength, LocalFireTiming.Delta);
}

final simulated function PublishFireTiming(
    Pawn sourcePawn,
    float eventTime,
    float readyAt,
    float cooldownLength,
    float timingDelta)
{
    local int remaining, duration, delta;
    local byte eventAge;

    eventAge = byte(Clamp(int((Level.TimeSeconds - eventTime)*100.0 + 0.5), 0, 255));
    remaining = Clamp(int((readyAt - eventTime)*100.0), -200, 32767);
    duration = Clamp(int(cooldownLength*100.0 + 0.5), 1, 65535);
    delta = int(FClamp(timingDelta, -3600.0, 3600.0)*1000.0);
    if (timingDelta < 0.0) {
        delta = Min(-1, delta);
    }

    // Pack signed time remaining and total cooldown as two 16-bit centisecond values.
    ServerUpdateFireTiming(sourcePawn, eventAge, (duration << 16) | (remaining & 65535), delta);
}

private final function ServerUpdateFireTiming(
    Pawn sourcePawn,
    byte eventAge,
    int packedCooldown,
    int deltaMilliseconds)
{
    local PlayerController player;
    local int remaining, duration;

    player = PlayerController(Owner);
    if (player == none
        || sourcePawn == none
        || sourcePawn != player.Pawn
        || sourcePawn.Health <= 0
        || sourcePawn.Weapon == none
        || Level.TimeSeconds < NextFireTimingUpdate) {
        return;
    }

    remaining = GetFireTimingRemaining(packedCooldown);
    duration = (packedCooldown >> 16) & 65535;
    if (duration == 0 || remaining < -200 || remaining > duration
        || deltaMilliseconds < -3600000 || deltaMilliseconds > 3600000) {
        return;
    }

    NextFireTimingUpdate = Level.TimeSeconds + 0.075;
    FireTimingWeapon = sourcePawn.Weapon;
    SetSpectatorFireTiming(sourcePawn, eventAge, packedCooldown, deltaMilliseconds);
    RelaySpectatorFireTiming(sourcePawn, eventAge, packedCooldown, deltaMilliseconds);
}

private final function RelaySpectatorFireTiming(
    Pawn sourcePawn,
    byte eventAge,
    int packedCooldown,
    int deltaMilliseconds)
{
    local Controller controller;
    local BTClient_ClientReplication client;

    for (controller = Level.ControllerList; controller != none; controller = controller.NextController) {
        client = GetTimingViewer(PlayerController(controller), sourcePawn);
        if (client != none) {
            client.ClientReceiveSpectatorFireTiming(sourcePawn, eventAge, packedCooldown, deltaMilliseconds);
        }
    }
}

private final function BTClient_ClientReplication GetTimingViewer(PlayerController viewer, Pawn sourcePawn)
{
    if (viewer == none || viewer.Player == none || viewer == Owner
        || (viewer.ViewTarget != sourcePawn && viewer.ViewTarget != Owner
            && viewer.ViewTarget != sourcePawn.PlayerReplicationInfo && viewer.RealViewTarget != Owner)) {
        return none;
    }
    return GetCRI(viewer.PlayerReplicationInfo);
}

final simulated function BTClient_DodgeTiming.sDodgeTiming GetLocalDodgeTiming()
{
    local BTClient_DodgeTiming.sDodgeTiming timing;
    local PlayerController player;
    local float now, dilation;

    timing = LocalDodgeTiming.Timing;
    if (DodgeMovementInput == none) {
        return timing;
    }
    player = DodgeMovementInput.Outer;
    if (player == none || player.Pawn != timing.SourcePawn) {
        return timing;
    }

    // Sample after PlayerInput has ticked, when the HUD is actually drawn.
    timing.bDodgeInProgress = player.DoubleClickDir == DCLICK_Active;
    if (timing.bDodgeInProgress) {
        timing.CooldownProgress = 0.0;
        timing.bHasCooldownProgress = true;
        timing.ReadyAt = 0.0;
    } else if (player.DoubleClickDir == DCLICK_Done) {
        now = player.Level.TimeSeconds;
        dilation = FMax(0.01, player.Level.TimeDilation);
        timing.CooldownProgress = FClamp(-DodgeMovementInput.DoubleClickTimer
            /class'BTClient_DodgeTiming'.default.DodgeLockout, 0.0, 1.0);
        timing.bHasCooldownProgress = true;
        timing.ReadyAt = now + FMax(0.0, class'BTClient_DodgeTiming'.default.DodgeLockout
            + DodgeMovementInput.DoubleClickTimer)*dilation/class'BTClient_DodgeTiming'.default.DodgeInputRate;
    } else if (timing.bHasCooldownProgress) {
        timing.CooldownProgress = 1.0;
        if (timing.ReadyAt > player.Level.TimeSeconds) {
            timing.ReadyAt = player.Level.TimeSeconds;
        }
    }
    return timing;
}

final simulated function ClearDodgeTiming()
{
    local sDodgeTimingTrackerState emptyState;

    LocalDodgeTiming.Timing.SourcePawn = none;
    emptyState.Timing.SourcePawn = none;
    LocalDodgeTiming = emptyState;
}

final simulated function ClearTimingReferences()
{
    ResetDodgeTrace();
    ClearDodgeTiming();
    ClearDodgeInputBuffer();
    DodgeMovementInput = none;
    NextDodgeInputLookupAt = 0.0;
    ClearLocalFireTiming();
    myPawn = none;
    SpectatorDodgeTiming.SourcePawn = none;
    SpectatorFireTiming.SourcePawn = none;
    FireTimingWeapon = none;
    NextDodgeTimingUpdate = 0.0;
    NextFireTimingUpdate = 0.0;
}

private simulated function ClearDodgeInputBuffer()
{
    DodgeBufferPawn = none;
    BufferedDodgeTap = DCLICK_None;
    PreviousDodgeBufferDirection = DCLICK_None;
    BufferedDodgeTapAt = 0.0;
    DodgeBufferCooldownStartedAt = 0.0;
}

private simulated function Actor.EDoubleClickDir ReadDodgeBufferPress(PlayerInput input)
{
    if (input.bEdgeForward && input.bWasForward) {
        return DCLICK_Forward;
    }
    if (input.bEdgeBack && input.bWasBack) {
        return DCLICK_Back;
    }
    if (input.bEdgeLeft && input.bWasLeft) {
        return DCLICK_Left;
    }
    if (input.bEdgeRight && input.bWasRight) {
        return DCLICK_Right;
    }
    return DCLICK_None;
}

private simulated function RepeatDodgeBufferEdge(PlayerInput input, Actor.EDoubleClickDir direction)
{
    // Let PlayerInput process a press on the reset frame during its next normal tick.
    switch (direction) {
        case DCLICK_Forward: input.bWasForward = false; break;
        case DCLICK_Back: input.bWasBack = false; break;
        case DCLICK_Left: input.bWasLeft = false; break;
        case DCLICK_Right: input.bWasRight = false; break;
    }
}

// Observe the physical press before the optional buffer changes the input edges.
final simulated function ObserveDodgeClick(PlayerController player)
{
    local PlayerInput input;
    local Actor.EDoubleClickDir press, direction;
    local float now, remaining, tapDelta;
    local bool bHasTiming, bEarly;

    if (player == none || player.Pawn == none || player.Pawn.Health <= 0
        || !player.IsInState('PlayerWalking') || player.Level.Pauser != none) {
        return;
    }
    now = player.Level.TimeSeconds;
    input = FindDodgeMovementInput(player, now);
    if (input == none || !input.bEnableDodging) {
        return;
    }
    press = ReadDodgeBufferPress(input);
    if (press == DCLICK_None) {
        return;
    }

    direction = player.DoubleClickDir;
    LocalDodgeTiming.Timing.TapAt = now;
    // A successful dodge can already be active by the time we observe its press.
    bEarly = direction == DCLICK_Done || (direction == DCLICK_Active
        && !(LocalDodgeTiming.Timing.EventAt == now && LocalDodgeTiming.Timing.Delta >= 0.0));
    LocalDodgeTiming.Timing.bTapEarly = bEarly;
    if (direction == DCLICK_Done) {
        remaining = FMax(0.0, class'BTClient_DodgeTiming'.default.DodgeLockout + input.DoubleClickTimer)
            *FMax(0.01, player.Level.TimeDilation)/class'BTClient_DodgeTiming'.default.DodgeInputRate;
        tapDelta = -remaining;
        bHasTiming = true;
    } else if (direction != DCLICK_Active && LocalDodgeTiming.bHasCooldownStart
        && LocalDodgeTiming.Timing.ReadyAt > 0.0) {
        if (LocalDodgeTiming.PreviousDirection != DCLICK_Done) {
            tapDelta = FMax(0.0, now - LocalDodgeTiming.Timing.ReadyAt);
        }
        bHasTiming = true;
    }
    if (bHasTiming) {
        // A subsequent untimed tap or dodge must not erase the fading label.
        LocalDodgeTiming.Timing.TapTimingAt = now;
        LocalDodgeTiming.Timing.TapDelta = tapDelta;
        LocalDodgeTiming.Timing.bTapTimingEarly = bEarly;
        LocalDodgeTiming.Timing.bTapHasTiming = true;
    }
}

final simulated function ResetDodgeTrace()
{
    bDodgeTraceInitialized = false;
    bDodgeTraceHasDone = false;
    DodgeTraceLastTime = 0.0;
    DodgeTraceLastTimer = 0.0;
    DodgeTraceDoneAt = 0.0;
    DodgeTraceLastDirection = DCLICK_None;
    DodgeTraceLastPawnDirection = DCLICK_None;
}

private static function string DodgeTraceDirection(Actor.EDoubleClickDir direction)
{
    switch (direction) {
        case DCLICK_Left: return "Left";
        case DCLICK_Right: return "Right";
        case DCLICK_Forward: return "Forward";
        case DCLICK_Back: return "Back";
        case DCLICK_Active: return "Active";
        case DCLICK_Done: return "Done";
    }
    return "None";
}

// Samples after the controller tick, before the optional buffer changes input.
final simulated function TraceDodgeTiming(PlayerController player)
{
    local PlayerInput input;
    local xPawn pawn;
    local Actor.EDoubleClickDir direction, edge, current;
    local float now, sinceDone, frameTime;

    if (player == none || player.Pawn == none || !player.IsInState('PlayerWalking')) {
        ResetDodgeTrace();
        return;
    }
    now = player.Level.TimeSeconds;
    input = FindDodgeMovementInput(player, now);
    if (input == none) {
        return;
    }
    pawn = xPawn(player.Pawn);
    direction = player.DoubleClickDir;
    edge = ReadDodgeBufferPress(input);
    if (pawn != none) {
        current = pawn.CurrentDir;
    }
    if (direction == DCLICK_Done && (!bDodgeTraceInitialized || DodgeTraceLastDirection != DCLICK_Done)) {
        DodgeTraceDoneAt = now;
        bDodgeTraceHasDone = true;
    }
    if (bDodgeTraceHasDone) {
        sinceDone = now - DodgeTraceDoneAt;
    }
    if (bDodgeTraceInitialized) {
        frameTime = now - DodgeTraceLastTime;
    }
    if (!bDodgeTraceInitialized || direction != DodgeTraceLastDirection || edge != DCLICK_None
        || (current != DCLICK_None && current != DodgeTraceLastPawnDirection)) {
        Log("t=" $ now $ " frame=" $ frameTime
            $ " dir=" $ DodgeTraceDirection(direction) $ " timer=" $ input.DoubleClickTimer
            $ " prevTimer=" $ DodgeTraceLastTimer $ " edge=" $ DodgeTraceDirection(edge)
            $ " pawnDir=" $ DodgeTraceDirection(current) $ " sinceDone=" $ sinceDone
            $ " tMs=" $ int(now * 1000.0 + 0.5) $ " frameMs=" $ int(frameTime * 1000.0 + 0.5)
            $ " timerMs=" $ int(input.DoubleClickTimer * 1000.0)
            $ " prevTimerMs=" $ int(DodgeTraceLastTimer * 1000.0)
            $ " sinceDoneMs=" $ int(sinceDone * 1000.0 + 0.5)
            $ " sinceDoneNormalizedMs=" $ int(sinceDone * 1000.0
                /FMax(0.01, player.Level.TimeDilation) + 0.5)
            $ " dilationPermille=" $ int(player.Level.TimeDilation * 1000.0 + 0.5)
            $ " windowMs=" $ int(input.DoubleClickTime * 1000.0 + 0.5), 'BTDodgeTrace');
    }
    bDodgeTraceInitialized = true;
    DodgeTraceLastTime = now;
    DodgeTraceLastTimer = input.DoubleClickTimer;
    DodgeTraceLastDirection = direction;
    DodgeTraceLastPawnDirection = current;
}

final simulated function UpdateDodgeInputBuffer(PlayerController player, bool bEnabled, optional bool bTrace)
{
    local PlayerInput input;
    local Actor.EDoubleClickDir direction, press;
    local float now, remaining, dilation, sinceCooldown;

    if (!bEnabled || player == none || player.Pawn == none || player.Pawn.Health <= 0
        || !player.IsInState('PlayerWalking') || !player.DodgingIsEnabled()
        || player.Level.Pauser != none) {
        ClearDodgeInputBuffer();
        return;
    }
    now = player.Level.TimeSeconds;
    input = FindDodgeMovementInput(player, now);
    if (input == none || !input.bEnableDodging || input.DoubleClickTime <= 0.0) {
        ClearDodgeInputBuffer();
        return;
    }
    if (DodgeBufferPawn != player.Pawn) {
        ClearDodgeInputBuffer();
        DodgeBufferPawn = player.Pawn;
    }

    direction = player.DoubleClickDir;
    press = ReadDodgeBufferPress(input);
    dilation = FMax(0.01, player.Level.TimeDilation);
    if (direction == DCLICK_Done) {
        if (PreviousDodgeBufferDirection != DCLICK_Done) {
            // The input timer has already advanced on the first observed cooldown frame.
            DodgeBufferCooldownStartedAt = now + FMin(0.0, input.DoubleClickTimer)*dilation
                /class'BTClient_DodgeTiming'.default.DodgeInputRate;
            BufferedDodgeTap = DCLICK_None;
        }
        if (press != DCLICK_None) {
            BufferedDodgeTap = press;
            BufferedDodgeTapAt = now;
        }
    } else if (BufferedDodgeTap != DCLICK_None) {
        remaining = input.DoubleClickTime
            - (now - BufferedDodgeTapAt)*class'BTClient_DodgeTiming'.default.DodgeInputRate
                /dilation;
        if (press != DCLICK_None) {
            sinceCooldown = (now - DodgeBufferCooldownStartedAt)/dilation;
            if (press == BufferedDodgeTap && remaining > 0.0 && DodgeBufferCooldownStartedAt > 0.0
                && sinceCooldown > MinimumBufferedSecondClick
                && (direction == DCLICK_None || direction == press)) {
                // Restore only on the matching second press, after the minimum interval.
                if (bTrace) {
                    Log("Buffer restored " $ DodgeTraceDirection(press) $ " sinceCooldown=" $ sinceCooldown
                        $ " remaining=" $ remaining, 'BTDodgeTrace');
                }
                player.DoubleClickDir = BufferedDodgeTap;
                input.DoubleClickTimer = remaining;
                RepeatDodgeBufferEdge(input, press);
            }
            BufferedDodgeTap = DCLICK_None;
        } else if (remaining <= 0.0 || direction == DCLICK_Active) {
            BufferedDodgeTap = DCLICK_None;
        }
    }
    PreviousDodgeBufferDirection = direction;
}

final simulated function UpdateDodgeTiming(PlayerController player)
{
    local xPawn pawn;
    local PlayerInput input;
    local Actor.EDoubleClickDir direction, performedDirection, movementPress;
    local float now, dilation, successDelta, successInterval, tapWindow;
    local byte availableDirections;
    local int i, performedBit;
    local bool bCanDodge, bDoubleTap, bNewPawn;
    local int packed, deltaMilliseconds, intervalMilliseconds;

    if (player == none) {
        ClearDodgeTiming();
        return;
    }
    if (player.bDeleteMe || player.Level == none) {
        ClearDodgeTiming();
        return;
    }

    pawn = xPawn(player.Pawn);
    if (pawn == none || pawn.Health <= 0 || !player.IsInState('PlayerWalking') || !player.DodgingIsEnabled()) {
        if (LocalDodgeTiming.Timing.SourcePawn != none) {
            ClearDodgeTiming();
        }
        return;
    }

    now = player.Level.TimeSeconds;
    dilation = FMax(0.01, player.Level.TimeDilation);
    bNewPawn = LocalDodgeTiming.Timing.SourcePawn != pawn;
    if (bNewPawn) {
        ClearDodgeTiming();
        LocalDodgeTiming.Timing.SourcePawn = pawn;
    }
    input = FindDodgeMovementInput(player, now);
    movementPress = ReadDodgeMovementPress(input);
    if (player.Level.Pauser != none) {
        LocalDodgeTiming.LastTapDirection = DCLICK_None;
        return;
    }

    direction = player.DoubleClickDir;
    if (direction == DCLICK_Done && LocalDodgeTiming.PreviousDirection != DCLICK_Done) {
        // PlayerInput starts its dodge lockout when the active dodge lands.
        LocalDodgeTiming.CooldownStartedAt = now;
        LocalDodgeTiming.bHasCooldownStart = true;
    }
    LocalDodgeTiming.Timing.bDodgeInProgress = direction == DCLICK_Active;
    // The local bar follows the actual input countdown on every frame.
    if (direction == DCLICK_Done && input != none) {
        LocalDodgeTiming.Timing.CooldownProgress = FClamp(-input.DoubleClickTimer
            /class'BTClient_DodgeTiming'.default.DodgeLockout, 0.0, 1.0);
        LocalDodgeTiming.Timing.bHasCooldownProgress = true;
    } else if (direction == DCLICK_Active) {
        LocalDodgeTiming.Timing.CooldownProgress = 0.0;
        LocalDodgeTiming.Timing.bHasCooldownProgress = true;
    } else if (LocalDodgeTiming.PreviousDirection == DCLICK_Done) {
        LocalDodgeTiming.Timing.CooldownProgress = 1.0;
        LocalDodgeTiming.Timing.bHasCooldownProgress = true;
    }
    LocalDodgeTiming.Timing.StatusExpiresAt = now
        + class'BTClient_DodgeTiming'.static.GetStatusLifetime()*dilation;
    // PlayerInput counts down at 1.1 times the undilated frame time in PlayerWalking.
    if (direction == DCLICK_Done && input != none) {
        LocalDodgeTiming.Timing.ReadyAt = now + FMax(0.0,
            class'BTClient_DodgeTiming'.default.DodgeLockout + input.DoubleClickTimer)*dilation
            /class'BTClient_DodgeTiming'.default.DodgeInputRate;
    } else if (direction != LocalDodgeTiming.PreviousDirection) {
        if (direction == DCLICK_Done) {
            LocalDodgeTiming.Timing.ReadyAt = now + class'BTClient_DodgeTiming'.default.DodgeLockout
                /class'BTClient_DodgeTiming'.default.DodgeInputRate*dilation;
        } else if (LocalDodgeTiming.Timing.bDodgeInProgress) {
            LocalDodgeTiming.Timing.ReadyAt = 0.0;
        } else if (LocalDodgeTiming.PreviousDirection == DCLICK_Done) {
            LocalDodgeTiming.Timing.ReadyAt = now;
        }
    }

    if (input != none) {
        tapWindow = input.DoubleClickTime;
    } else {
        tapWindow = class'PlayerInput'.default.DoubleClickTime;
    }
    bCanDodge = !pawn.bIsCrouched && !pawn.bWantsToCrouch && tapWindow > 0.0;
    if (!bNewPawn && movementPress != DCLICK_None) {
        bDoubleTap = movementPress == LocalDodgeTiming.LastTapDirection
            && now - LocalDodgeTiming.LastTapAt <= tapWindow*dilation
                /class'BTClient_DodgeTiming'.default.DodgeInputRate;
        LocalDodgeTiming.LastTapDirection = movementPress;
        LocalDodgeTiming.LastTapAt = now;
    }
    LocalDodgeTiming.Timing.WallDirections = 0;
    if (direction < DCLICK_Active && bCanDodge) {
        if (pawn.Physics == PHYS_Walking) {
            availableDirections = 15;
        } else if (pawn.Physics == PHYS_Falling && pawn.bCanWallDodge) {
            availableDirections = class'BTClient_DodgeTiming'.static.GetWallDodgeDirections(pawn);
            LocalDodgeTiming.Timing.WallDirections = availableDirections;
        }
    }
    for (i = 0; i < 4; ++i) {
        if ((availableDirections & ~LocalDodgeTiming.ReadyDirections & (1 << i)) != 0) {
            LocalDodgeTiming.ReadySince[i] = now;
        }
    }

    performedDirection = pawn.CurrentDir;
    // CurrentDir belongs to the pawn. Observe the controller's dodge transition
    // without consuming or clearing the pawn's movement state.
    if (direction == DCLICK_Active && performedDirection > DCLICK_None && performedDirection < DCLICK_Active
        && (LocalDodgeTiming.PreviousDirection != DCLICK_Active
            || performedDirection != LocalDodgeTiming.PreviousPawnDirection)) {
        if (LocalDodgeTiming.bHasCooldownStart) {
            successInterval = FMax(0.0, now - LocalDodgeTiming.CooldownStartedAt);
        }
        LocalDodgeTiming.bHasCooldownStart = false;
        performedBit = int(performedDirection) - 1;
        if ((LocalDodgeTiming.ReadyDirections & (1 << performedBit)) != 0) {
            successDelta = FMax(0.0, now - LocalDodgeTiming.ReadySince[performedBit]);
        }
        // A successful dodge immediately replaces any earlier denial.
        SetDodgeFeedback(now, performedDirection, successDelta, successInterval);
        LocalDodgeTiming.Timing.bTapEarly = false;
        if (direction != DCLICK_Done) {
            LocalDodgeTiming.Timing.ReadyAt = 0.0;
        }
        LocalDodgeTiming.LastTapDirection = DCLICK_None;
    } else if (!bNewPawn && movementPress != DCLICK_None && bCanDodge) {
        ObserveDodgeDenial(now, movementPress, direction, bDoubleTap);
    }
    LocalDodgeTiming.PreviousDirection = direction;
    LocalDodgeTiming.PreviousPawnDirection = performedDirection;
    LocalDodgeTiming.ReadyDirections = availableDirections;
    LocalDodgeTiming.bWasFalling = pawn.Physics == PHYS_Falling;

    if (player.Level.NetMode != NM_Standalone
        && BuildDodgeNetworkUpdate(player.Level, packed, deltaMilliseconds, intervalMilliseconds)) {
        ServerUpdateDodgeTiming(LocalDodgeTiming.Timing.SourcePawn, packed, deltaMilliseconds, intervalMilliseconds);
    }
}

private simulated function PlayerInput FindDodgeMovementInput(PlayerController player, float now)
{
    local PlayerInput input;

    if (DodgeMovementInput != none && DodgeMovementInput.Outer == player) {
        return DodgeMovementInput;
    }
    if (now >= NextDodgeInputLookupAt) {
        NextDodgeInputLookupAt = now + 0.5;
        // PlayerController keeps its PlayerInput reference private.
        foreach AllObjects(class'PlayerInput', input) {
            if (input.Outer == player) {
                DodgeMovementInput = input;
                return input;
            }
        }
    }
    return none;
}

private simulated function Actor.EDoubleClickDir ReadDodgeMovementPress(PlayerInput input)
{
    local byte held, pressed;

    if (input == none) {
        return DCLICK_None;
    }
    if (input.bWasLeft) {
        held = held | 1;
    }
    if (input.bWasRight) {
        held = held | 2;
    }
    if (input.bWasForward) {
        held = held | 4;
    }
    if (input.bWasBack) {
        held = held | 8;
    }
    pressed = held & ~LocalDodgeTiming.LastMovementDirections;
    LocalDodgeTiming.LastMovementDirections = held;

    // Match PlayerInput's priority when two movement axes change on the same frame.
    if ((pressed & 4) != 0) {
        return DCLICK_Forward;
    }
    if ((pressed & 8) != 0) {
        return DCLICK_Back;
    }
    if ((pressed & 1) != 0) {
        return DCLICK_Left;
    }
    if ((pressed & 2) != 0) {
        return DCLICK_Right;
    }
    return DCLICK_None;
}

private simulated function ObserveDodgeDenial(
    float now,
    Actor.EDoubleClickDir movementPress,
    Actor.EDoubleClickDir direction,
    bool bDoubleTap)
{
    if (bDoubleTap && direction == DCLICK_Done) {
        SetDodgeFeedback(now, movementPress,
            FMin(-0.001, now - LocalDodgeTiming.Timing.ReadyAt));
    } else if ((bDoubleTap && direction == DCLICK_Active)
        || (LocalDodgeTiming.bWasFalling && LocalDodgeTiming.PreviousDirection == movementPress)) {
        // A dodge is still active or the engine tried a wall dodge without producing one.
        SetDodgeFeedback(now, movementPress, -0.001);
    }
}

private simulated function SetDodgeFeedback(float now, byte direction, float delta, optional float interval)
{
    LocalDodgeTiming.Timing.EventAt = now;
    LocalDodgeTiming.Timing.EventDirection = direction;
    LocalDodgeTiming.Timing.Delta = delta;
    LocalDodgeTiming.Timing.Interval = interval;
}

private simulated function bool BuildDodgeNetworkUpdate(
    LevelInfo level,
    out int packed,
    out int deltaMilliseconds,
    out int intervalMilliseconds)
{
    local float now, dilation, eventLifetime;
    local int cooldown, age;
    local byte direction;
    local bool bRecovery, bChanged;

    if (LocalDodgeTiming.Timing.SourcePawn == none || level.Pauser != none) {
        return false;
    }

    now = level.TimeSeconds;
    if (now < LocalDodgeTiming.NextSendAt) {
        return false;
    }
    dilation = FMax(0.01, level.TimeDilation);
    bRecovery = LocalDodgeTiming.Timing.ReadyAt > 0.0
        && now - LocalDodgeTiming.Timing.ReadyAt
            < class'BTClient_DodgeTiming'.default.RecoveryFade*dilation;
    if (LocalDodgeTiming.Timing.EventDirection != 0) {
        eventLifetime = class'BTClient_DodgeTiming'.default.TimingFade;
        if (LocalDodgeTiming.Timing.Delta < 0.0) {
            eventLifetime = class'BTClient_DodgeTiming'.default.DenialHoldTime
                + class'BTClient_DodgeTiming'.default.DenialFadeTime;
        }
        if (now - LocalDodgeTiming.Timing.EventAt < eventLifetime*dilation) {
            direction = LocalDodgeTiming.Timing.EventDirection;
        }
    }
    bChanged = LocalDodgeTiming.Timing.WallDirections != LocalDodgeTiming.LastSentWalls
        || bRecovery != LocalDodgeTiming.bSentRecovery
        || LocalDodgeTiming.Timing.bDodgeInProgress != LocalDodgeTiming.bSentDodgeInProgress
        || direction != LocalDodgeTiming.LastSentDirection
        || (direction != 0 && LocalDodgeTiming.Timing.EventAt != LocalDodgeTiming.LastSentEventAt);
    if (!bChanged && ((LocalDodgeTiming.Timing.WallDirections == 0 && !bRecovery
        && !LocalDodgeTiming.Timing.bDodgeInProgress && direction == 0)
        || now < LocalDodgeTiming.NextRefreshAt)) {
        return false;
    }

    if (bRecovery) {
        cooldown = 128 + Clamp(Round((LocalDodgeTiming.Timing.ReadyAt - now)*100.0/dilation), -127, 127);
    }
    if (direction != 0) {
        age = Clamp(Round((now - LocalDodgeTiming.Timing.EventAt)*100.0/dilation), 0, 127);
        deltaMilliseconds = Round(FClamp(LocalDodgeTiming.Timing.Delta, -1.0, 3600.0)*1000.0);
        intervalMilliseconds = Round(FClamp(LocalDodgeTiming.Timing.Interval, 0.0, 3600.0)*1000.0);
        if (LocalDodgeTiming.Timing.Delta < 0.0) {
            deltaMilliseconds = Min(-1, deltaMilliseconds);
        }
    }
    packed = int(LocalDodgeTiming.Timing.WallDirections) | (cooldown << 4)
        | (int(direction) << 12) | (age << 15);
    if (LocalDodgeTiming.Timing.bDodgeInProgress) {
        packed = packed | (1 << 22);
    }
    LocalDodgeTiming.LastSentWalls = LocalDodgeTiming.Timing.WallDirections;
    LocalDodgeTiming.bSentRecovery = bRecovery;
    LocalDodgeTiming.bSentDodgeInProgress = LocalDodgeTiming.Timing.bDodgeInProgress;
    LocalDodgeTiming.LastSentDirection = direction;
    LocalDodgeTiming.LastSentEventAt = LocalDodgeTiming.Timing.EventAt;
    LocalDodgeTiming.NextSendAt = now + 0.10*dilation;
    LocalDodgeTiming.NextRefreshAt = now + 0.20*dilation;
    return true;
}

final function ServerUpdateDodgeTiming(Pawn sourcePawn, int packed, int deltaMilliseconds, int intervalMilliseconds)
{
    local PlayerController player;
    local Controller controller;
    local BTClient_ClientReplication client;

    player = PlayerController(Owner);
    if (player == none || sourcePawn == none || sourcePawn != player.Pawn
        || sourcePawn.Health <= 0 || Level.TimeSeconds < NextDodgeTimingUpdate
        || packed < 0 || packed >= (1 << 25) || ((packed >> 12) & 7) > 4
        || ((packed >> 23) & 3) > 2
        || deltaMilliseconds < -1000 || deltaMilliseconds > 3600000
        || intervalMilliseconds < 0 || intervalMilliseconds > 3600000) {
        return;
    }

    NextDodgeTimingUpdate = Level.TimeSeconds + 0.075*Level.TimeDilation;
    if (Level.NetMode == NM_ListenServer) {
        class'BTClient_DodgeTiming'.static.UnpackTiming(sourcePawn, packed, deltaMilliseconds,
            intervalMilliseconds, SpectatorDodgeTiming);
    }
    for (controller = Level.ControllerList; controller != none; controller = controller.NextController) {
        client = GetTimingViewer(PlayerController(controller), sourcePawn);
        if (client != none) {
            client.ClientReceiveSpectatorDodgeTiming(sourcePawn, packed, deltaMilliseconds, intervalMilliseconds);
        }
    }
}

private final simulated function ClientReceiveSpectatorDodgeTiming(
    Pawn sourcePawn, int packed, int deltaMilliseconds, int intervalMilliseconds)
{
    local BTClient_ClientReplication source;

    if (sourcePawn != none && Role < ROLE_Authority) {
        source = GetCRI(sourcePawn.PlayerReplicationInfo);
        if (source != none) {
            class'BTClient_DodgeTiming'.static.UnpackTiming(sourcePawn, packed, deltaMilliseconds,
                intervalMilliseconds, source.SpectatorDodgeTiming);
        }
    }
}

private final simulated function ClientReceiveSpectatorFireTiming(
    Pawn sourcePawn,
    byte eventAge,
    int packedCooldown,
    int deltaMilliseconds)
{
    local BTClient_ClientReplication source;

    if (sourcePawn != none && Role < ROLE_Authority) {
        source = GetCRI(sourcePawn.PlayerReplicationInfo);
        if (source != none) {
            source.SetSpectatorFireTiming(sourcePawn, eventAge, packedCooldown, deltaMilliseconds);
        }
    }
}

private final simulated function SetSpectatorFireTiming(
    Pawn sourcePawn,
    byte eventAge,
    int packedCooldown,
    int deltaMilliseconds)
{
    SpectatorFireTiming.SourcePawn = sourcePawn;
    SpectatorFireTiming.EventTime = Level.TimeSeconds - float(eventAge)*0.01;
    SpectatorFireTiming.PackedCooldown = packedCooldown;
    SpectatorFireTiming.DeltaMilliseconds = deltaMilliseconds;
}

private final function ClearSpectatorFireTiming()
{
    local sSpectatorFireTiming emptyTiming;

    FireTimingWeapon = none;
    SpectatorFireTiming = emptyTiming;
}

simulated function ClientSendConsoleMessage( coerce string Msg )
{
    PlayerController(Owner).Player.Console.Message( Msg, 1.0 );
}

simulated final function ClientTestRecordRowFlash()
{
    HUDTestRecordFlashUntil = Level.TimeSeconds + 0.65;
}

simulated final function ClientCheckpointLifeNotice(int remaining, bool bEarned)
{
    CheckpointLifeNoticeAt = Level.TimeSeconds;
    CheckpointLifeNoticeCount = remaining;
    bCheckpointLifeEarned = bEarned;
    bShowCheckpointLifeNotice = true;
}

simulated final function ClientTestEndMsg(optional string message)
{
    HUDTestEndMsg = message;
    if (HUDTestEndMsg == "") {
        HUDTestEndMsg = "Test EndMsg";
    }
    HUDTestEndMsgUntil = Level.TimeSeconds + 3.0;
}

simulated function ClientShowKeyActivationFeedback( coerce string message )
{
    local PlayerController PC;
    local GUIController GUI;
    local BTGUI_KeyActivationFeedback feedbackPage;

    PC = PlayerController(Owner);
    if( PC.Player != none )
    {
        GUI = GUIController(PC.Player.GUIController);
    }

    if( GUI == none )
    {
        PC.ClientMessage( message );
        return;
    }

    GUI.OpenMenu( string(class'BTGUI_KeyActivationFeedback') );
    feedbackPage = BTGUI_KeyActivationFeedback(GUI.TopPage());
    if( feedbackPage == none )
    {
        PC.ClientMessage( message );
        return;
    }

    feedbackPage.SetMessage( message );
}

simulated function ClientSendText( string Packet )
{
    Text[Text.Length] = Packet;
}

simulated function ClientCleanText()
{
    Text.Length = 0;
}

simulated function ClientMatchStarting( float serverTime )
{
    ClientMatchStartTime = serverTime - Level.TimeSeconds;
}

final function ServerRequestAchievementCategories()
{
    OnRequestAchievementCategories( PlayerController(Owner), self );
}

final function ServerRequestAchievementsByCategory( string catID )
{
    OnRequestAchievementsByCategory( PlayerController(Owner), self, catID );
}

final simulated function RequestPersonalTitles()
{
    if (!bHasPersonalTitles || bPersonalTitlesReady || Level.TimeSeconds < NextPersonalTitlesRequest) {
        return;
    }
    NextPersonalTitlesRequest = Level.TimeSeconds + 3.0;
    ServerRequestPersonalTitles();
}

private final function ServerRequestPersonalTitles()
{
    if (PlayerIndex < 0 || !bHasPersonalTitles || Level.TimeSeconds < NextServerPersonalTitlesRequest) {
        return;
    }
    NextServerPersonalTitlesRequest = Level.TimeSeconds + 1.0;
    OnRequestPersonalTitles(self);
}

final simulated function ClientBeginPersonalTitles()
{
    PersonalTitles.Length = 0;
    bPersonalTitlesReady = false;
}

final simulated function ClientAddPersonalTitle(sPersonalTitle option)
{
    PersonalTitles[PersonalTitles.Length] = option;
}

final simulated function ClientFinishPersonalTitles()
{
    bPersonalTitlesReady = true;
    ++PersonalTitlesRevision;
}

final simulated function ClientInvalidatePersonalTitles()
{
    bPersonalTitlesReady = false;
    NextPersonalTitlesRequest = 0.0;
    ++PersonalTitlesRevision;
}

final function ServerSetPersonalTitle( string title )
{
    OnSetPersonalTitle( self, title );
}

final simulated function RequestAchievementSummary()
{
    if (!bAchievementSummaryReady && !bAchievementSummaryPending) {
        bAchievementSummaryPending = true;
        PendingAchievementSummary.Length = 0;
        ServerRequestAchievementSummary();
    }
}

final function ServerRequestAchievementSummary()
{
    OnRequestAchievementSummary(self);
}

final simulated function ClientReceiveAchievementSummary(sAchievementCategoryProgress summary)
{
    PendingAchievementSummary[PendingAchievementSummary.Length] = summary;
}

final simulated function ClientAchievementSummaryCompleted()
{
    bAchievementSummaryPending = false;
    bAchievementSummaryReady = true;
    AchievementSummary = PendingAchievementSummary;
    PendingAchievementSummary.Length = 0;
}

final simulated function ClientInvalidateAchievementSummary()
{
    bAchievementSummaryReady = false;
}

final function ServerRequestCompetitorStats()
{
    OnRequestCompetitorStats(self);
}

final simulated function ClientShowLevelCompletion(
    BTLevelCompletionEventInfo.sLevelCompletion completion,
    string playerName,
    int instigatorPlayerId)
{
    local PlayerController player;
    local BTLevelCompletionEventInfo notice;
    local int discardIndex;

    player = PlayerController(Owner);
    if (player == none) {
        return;
    }

    if (bTraceCompletionNotices) {
        Log("Received finish" @ instigatorPlayerId @ completion.Outcome @ completion.FinishTime @ "medals" @ completion.NewMedals, 'BTNotice');
    }
    player.ClientMessage(class'BTLevelCompletedMessage'.static.GetConsoleText(completion, playerName));

    notice = Spawn(class'BTLevelCompletionEventInfo', Owner);
    if (notice == none) {
        return;
    }
    notice.LifeSpan = 0.0;
    // Bound queue age even when the HUD or interaction stops ticking.
    notice.ExpiresAt = Level.TimeSeconds + MaxNoticeWait;
    notice.Completion = completion;
    notice.PlayerName = playerName;
    notice.InstigatorPlayerId = instigatorPlayerId;
    if (playerName == "" && completion.NewMedals != 0) {
        UpdateBriefingMedalTotal(completion.MedalTotal);
    }
    // A player's own finish should never wait behind other players' finishes.
    if (playerName == "" && CompletionNotice != none && CompletionNotice.PlayerName != "") {
        CompletionNotice.Destroy();
        CompletionNotice = none;
    }
    if (PendingCompletionNotices.Length >= MaxPendingNotices) {
        for (discardIndex = PendingCompletionNotices.Length - 1; discardIndex >= 0; --discardIndex) {
            if (PendingCompletionNotices[discardIndex] == none || PendingCompletionNotices[discardIndex].PlayerName != "") {
                break;
            }
        }
        if (discardIndex < 0 && playerName != "") {
            notice.Destroy();
            return;
        }
        discardIndex = Max(0, discardIndex);
        if (PendingCompletionNotices[discardIndex] != none) {
            PendingCompletionNotices[discardIndex].Destroy();
        }
        PendingCompletionNotices.Remove(discardIndex, 1);
    }
    if (playerName == "") {
        PendingCompletionNotices.Insert(0, 1);
        PendingCompletionNotices[0] = notice;
    } else {
        PendingCompletionNotices[PendingCompletionNotices.Length] = notice;
    }
}

final simulated function UpdateCompletionNotices(BTClient_ClientReplication watched)
{
    local BTLevelCompletionEventInfo notice;
    local int i, noticeIndex, spectatedPlayerId;
    local bool bShowMedals;

    if (watched != none) {
        spectatedPlayerId = watched.PlayerId;
    }
    if (CompletionNotice != none && (CompletionNotice.bDeleteMe
        || Level.TimeSeconds >= CompletionNotice.ExpiresAt || Level.TimeSeconds < CompletionNotice.StartedAt)) {
        if (bTraceCompletionNotices) {
            Log("Expired finish" @ CompletionNotice.InstigatorPlayerId, 'BTNotice');
        }
        if (!CompletionNotice.bDeleteMe) {
            CompletionNotice.Destroy();
        }
        CompletionNotice = none;
        CompletionRewardY = 0;
    }

    if (CompletionNotice != none && (spectatedPlayerId <= 0 || CompletionNotice.PlayerName == ""
        || CompletionNotice.InstigatorPlayerId == spectatedPlayerId)) {
        return;
    }

    for (i = PendingCompletionNotices.Length - 1; i >= 0; --i) {
        notice = PendingCompletionNotices[i];
        if (notice == none || notice.bDeleteMe || Level.TimeSeconds >= notice.ExpiresAt) {
            if (notice != none && !notice.bDeleteMe) {
                notice.Destroy();
            }
            PendingCompletionNotices.Remove(i, 1);
            if (bTraceCompletionNotices) {
                Log("Discarded stale queued finish", 'BTNotice');
            }
        }
    }

    if (CompletionNotice != none) {
        for (i = 0; i < PendingCompletionNotices.Length; ++i) {
            if (PendingCompletionNotices[i].InstigatorPlayerId == spectatedPlayerId) {
                CompletionNotice.Destroy();
                CompletionNotice = none;
                break;
            }
        }
        if (CompletionNotice != none) {
            return;
        }
    }

    if (PendingCompletionNotices.Length == 0) {
        return;
    }

    // Prefer the watched player's finish over unrelated public messages.
    if (spectatedPlayerId > 0 && PendingCompletionNotices[0].PlayerName != "") {
        for (i = 0; i < PendingCompletionNotices.Length; ++i) {
            if (PendingCompletionNotices[i].InstigatorPlayerId == spectatedPlayerId) {
                noticeIndex = i;
                break;
            }
        }
    }
    notice = PendingCompletionNotices[noticeIndex];
    bShowMedals = notice.PlayerName == ""
        || (spectatedPlayerId > 0 && notice.InstigatorPlayerId == spectatedPlayerId);
    // A finish takes priority over an unrelated standalone medal animation.
    PendingCompletionNotices.Remove(noticeIndex, 1);
    if (!bShowMedals) {
        notice.Completion.MedalMask = 0;
        notice.Completion.NewMedals = 0;
        notice.Completion.MedalTotal = 0;
    }
    notice.StartedAt = Level.TimeSeconds;
    notice.ExpiresAt = notice.StartedAt + notice.GetDisplayDuration();
    if (bTraceCompletionNotices) {
        Log("Showing finish" @ notice.InstigatorPlayerId @ notice.Completion.Outcome @ "pending" @ PendingCompletionNotices.Length, 'BTNotice');
    }
    CompletionNotice = notice;
    if (notice.Completion.NewMedals != 0) {
        ApplyRecordMedalEvent(notice.Completion.MedalMask, notice.Completion.NewMedals, notice.Completion.MedalTotal);
    } else {
        notice.PlayNotificationSound();
    }
}

final simulated function ClientShowRecordMedals(byte medals, byte newMedals, optional int medalTotal)
{
    local sPendingRecordMedalEvent pendingEvent;
    local int eventIndex;

    if (bTraceCompletionNotices) {
        Log("Received medal award" @ newMedals @ medalTotal, 'BTNotice');
    }
    if (PendingRecordMedalEvents.Length >= MaxPendingNotices) {
        PendingRecordMedalEvents.Remove(0, 1);
    }
    eventIndex = PendingRecordMedalEvents.Length;
    PendingRecordMedalEvents.Length = eventIndex + 1;
    pendingEvent.MedalMask = medals;
    pendingEvent.NewMedals = newMedals;
    pendingEvent.MedalTotal = medalTotal;
    pendingEvent.DeliverAt = Level.TimeSeconds + 1.0;
    PendingRecordMedalEvents[eventIndex] = pendingEvent;

    UpdateBriefingMedalTotal(medalTotal);
    if (eventIndex == 0) {
        SetTimer(1.0, false);
    }
}

private simulated function UpdateBriefingMedalTotal(int medalTotal)
{
    if (TrialBriefingSerial > 0 && medalTotal > TrialBriefing.Recap.Medals) {
        TrialBriefing.Recap.MedalChange += medalTotal - TrialBriefing.Recap.Medals;
        TrialBriefing.Recap.Medals = medalTotal;
        ++TrialBriefingSerial;
    }
}

simulated event Timer()
{
    local sPendingRecordMedalEvent pendingEvent;
    local float delay;

    while (PendingRecordMedalEvents.Length > 0 && Level.TimeSeconds - PendingRecordMedalEvents[0].DeliverAt >= MaxNoticeWait) {
        PendingRecordMedalEvents.Remove(0, 1);
    }
    if (PendingRecordMedalEvents.Length == 0) {
        return;
    }

    delay = PendingRecordMedalEvents[0].DeliverAt - Level.TimeSeconds;
    if (delay > 0.0) {
        SetTimer(delay, false);
        return;
    }
    if (CompletionNewMedals != 0 && Level.TimeSeconds >= CompletionMedalsStartedAt
        && Level.TimeSeconds < CompletionMedalsUntil) {
        SetTimer(CompletionMedalsUntil - Level.TimeSeconds, false);
        return;
    }

    pendingEvent = PendingRecordMedalEvents[0];
    PendingRecordMedalEvents.Remove(0, 1);
    ApplyRecordMedalEvent(pendingEvent.MedalMask, pendingEvent.NewMedals, pendingEvent.MedalTotal);

    if (PendingRecordMedalEvents.Length > 0) {
        delay = PendingRecordMedalEvents[0].DeliverAt - Level.TimeSeconds;
        SetTimer(FMax(delay, 0.01), false);
    }
}

private simulated function ApplyRecordMedalEvent(byte medals, byte newMedals, int medalTotal)
{
    local int tier, earnedTiers;
    local Sound medalSound;
    local PlayerController player;

    if (bTraceCompletionNotices) {
        Log("Showing medals" @ medals @ "new" @ newMedals, 'BTNotice');
    }
    CompletionMedalMask = medals;
    CompletionNewMedals = newMedals;
    CompletionMedalTotal = medalTotal;
    CompletionMedalsEarned = class'BTStaticUtils'.static.CountEarnedRecordMedals(newMedals);
    CompletionMedalImpactMask = 0;
    CompletionMedalsStartedAt = Level.TimeSeconds;
    CompletionMedalsUntil = Level.TimeSeconds + class'BTLevelCompletionEventInfo'.default.LifeSpan;
    if (newMedals == 0 || !class'BTClient_Config'.static.FindSavedData().bPlaySetCue) {
        return;
    }

    if ((newMedals & class'BTClient_Resources'.default.MedalStarMask) != 0) {
        tier = 6;
    } else {
        earnedTiers = newMedals;
        while (earnedTiers != 0) {
            ++tier;
            earnedTiers = earnedTiers >> 1;
        }
    }
    medalSound = class'BTClient_Resources'.default.RecordMedalSounds[tier];
    player = PlayerController(Owner);
    if (player != none && medalSound != none) {
        player.ClientPlaySound(medalSound, true, 1.4, SLOT_Talk);
    }
}

final simulated function ClientReceiveCompetitorStats(sCompetitorStats stats)
{
    CompetitorStats = stats;
}

final function ServerRequestTrialBriefing()
{
    if (PlayerIndex >= 0 && Level.TimeSeconds >= NextBriefingRequest) {
        NextBriefingRequest = Level.TimeSeconds + 1.0;
        bSentTrialBriefing = true;
        OnRequestTrialBriefing(self);
    }
}

final simulated function bool HasFreshTrialBriefing()
{
    return TrialBriefingSerial != 0 && !bTrialBriefingDirty
        && TrialBriefing.bArrival == bOpenTrialBriefing && Level.TimeSeconds < DailyTrophiesResetAt;
}

final simulated function RequestTrialBriefingRefresh()
{
    if (Level.TimeSeconds >= NextBriefingRefresh) {
        NextBriefingRefresh = Level.TimeSeconds + 4.0;
        ServerRequestTrialBriefing();
    }
}

final function InvalidateTrialBriefing()
{
    if (bSentTrialBriefing) {
        bSentTrialBriefing = false;
        ClientInvalidateTrialBriefing();
    }
}

final simulated function ClientInvalidateTrialBriefing()
{
    bTrialBriefingDirty = true;
}

final function ServerFinishTrialBriefing(bool bPlay, bool bRace)
{
    if (bOpenTrialBriefing && bBriefingSpawnPending) {
        OnFinishTrialBriefing(self, bPlay, bRace);
    }
}

// An empty trophy map requests the server's featured trial.
final function ServerPlayBriefingTrial(int requestId, optional string trophyMap)
{
    if (requestId <= 0) {
        return;
    }
    if (PlayerIndex < 0 || Level.TimeSeconds < NextBriefingAction) {
        ClientBriefingActionResult(requestId, "Please try again.");
        return;
    }

    NextBriefingAction = Level.TimeSeconds + 0.5;
    ClientBriefingActionResult(requestId, OnPlayBriefingTrial(self, trophyMap));
}

// An empty status acknowledges an action that starts gameplay.
final simulated function ClientBriefingActionResult(int requestId, string status)
{
    OnBriefingActionResult(requestId, status);
}

final simulated function ClientBeginTrialBriefing(sTrialBriefing briefing)
{
    IncomingTrialBriefing = briefing;
    IncomingDailyTrophies.Length = 0;
    IncomingBriefingAchievements.Length = 0;
}

final simulated function ClientReceiveDailyTrophy(sDailyTrophy trophy)
{
    IncomingDailyTrophies[IncomingDailyTrophies.Length] = trophy;
}

final simulated function ClientReceiveBriefingAchievement(sAchievementState achievement)
{
    InitializeAchievementState(achievement);
    IncomingBriefingAchievements[IncomingBriefingAchievements.Length] = achievement;
}

final simulated function ClientSetBriefingMessage(string headline, string message)
{
    IncomingTrialBriefing.Headline = headline;
    IncomingTrialBriefing.Message = message;
}

final simulated function ClientSetBriefingLink(string label, string url)
{
    IncomingTrialBriefing.LinkLabel = label;
    IncomingTrialBriefing.LinkURL = url;
}

final simulated function ClientSetBriefingLostMaps(string lostMaps)
{
    IncomingTrialBriefing.Recap.LostMaps = lostMaps;
}

final simulated function ClientEndTrialBriefing()
{
    TrialBriefing = IncomingTrialBriefing;
    DailyTrophies = IncomingDailyTrophies;
    BriefingAchievements = IncomingBriefingAchievements;
    IncomingDailyTrophies.Length = 0;
    IncomingBriefingAchievements.Length = 0;
    DailyTrophiesResetAt = Level.TimeSeconds + TrialBriefing.DailyTrophiesResetSeconds;
    bTrialBriefingDirty = false;
    ++TrialBriefingSerial;
}

final function ServerRequestPlayerRanks(int firstRank, byte ranksId, optional int rowCount)
{
    MRI.OnRequestPlayerRanks(PlayerController(Owner), self, firstRank, ranksId, rowCount);
}

final function ServerRequestRecordRanks( int pageIndex, optional string query )
{
    MRI.OnRequestRecordRanks( PlayerController(Owner), self, pageIndex, Level.Game.StripColor( query ) );
}

simulated final function ClientSendAchievementState( string title, string description, string icon, int progress, int count, int points, optional Color effectColor, optional bool bCanUseAsTitle )
{
    local int i;
    local sAchievementState achievement;

    achievement.Title = title;
    achievement.Description = description;
    achievement.Icon = icon;
    achievement.Progress = progress;
    achievement.Count = count;
    achievement.Points = points;
    achievement.EffectColor = effectColor;
    achievement.bCanUseAsTitle = bCanUseAsTitle;
    InitializeAchievementState(achievement);
    i = AchievementsStates.Length;
    AchievementsStates[i] = achievement;
    OnAchievementStateReceived( i );
}

private static final function InitializeAchievementState(out sAchievementState achievement)
{
    achievement.bEarned = achievement.Progress == -1 || (achievement.Count > 0 && achievement.Progress >= achievement.Count);
    if (achievement.EffectColor.A == 0) {
        achievement.EffectColor.A = 255;
        achievement.EffectColor.R = 0;
        achievement.EffectColor.G = 255;
        achievement.EffectColor.B = 0;
    }
}

simulated final function ClientSendAchievementCategory( sAchievementCategory cat )
{
    local int i;

    i = AchievementCategories.Length;
    AchievementCategories.Length = i + 1;
    AchievementCategories[i] = cat;
    OnAchievementCategoryReceived( i );
}

simulated final function ClientAchievementCategoriesCompleted()
{
    bReceivedAchievementCategories = true;
    OnAchievementCategoriesCompleted();
}

simulated final function ClientAchievementStatesCompleted( string categoryId )
{
    OnAchievementStatesCompleted( categoryId );
}

final function ServerRequestPlayerItems( optional string filter )
{
    OnRequestPlayerItems( PlayerController(Owner), self, filter );
}

final function ServerRequestPlayerCurrency()
{
    OnRequestPlayerCurrency( PlayerController(Owner), self );
}

final function ServerRequestStoreItems( string filter )
{
    OnRequestStoreItems( PlayerController(Owner), self, filter );
}

static final function bool IsVaultedItem(byte access)
{
    return access == VaultedItemAccess;
}

simulated final function ClientSendPlayerItem( sPlayerItemClient item )
{
    local int i;

    SetCachedStoreOwnership(item.ID, true);
    for( i = 0; i < PlayerItems.Length; ++ i )
    {
        if( PlayerItems[i].ID ~= item.ID )
        {
            PlayerItems[i] = item;
            OnPlayerItemUpdated( i );
            return;
        }
    }

    i = PlayerItems.Length;
    PlayerItems.Length = i + 1;
    PlayerItems[i] = item;
    OnPlayerItemReceived( i );
}

// NotifyAdded ^ ClientSendPlayerItem
simulated function ClientNotifyItemRemoved( string id )
{
    local int i;

    SetCachedStoreOwnership(id, false);
    for( i = 0; i < PlayerItems.Length; ++ i )
    {
        if( PlayerItems[i].Id ~= id )
        {
            OnPlayerItemRemoved( i );
            PlayerItems.Remove( i, 1 );
            break;
        }
    }
}

simulated function ClientNotifyItemUpdated( string id, bool bEnabled, byte newCount )
{
    local int i;

    for( i = 0; i < PlayerItems.Length; ++ i )
    {
        if( PlayerItems[i].Id ~= id )
        {
            PlayerItems[i].bEnabled = bEnabled;
            PlayerItems[i].Count = newCount;
            OnPlayerItemUpdated( i );
            break;
        }
    }
}

simulated final function ClientSendTrophy( string title )
{
    Trophies.Insert( 0, 1 );
    Trophies[0].Title = title;
}

private simulated function QueueRewardNotice(Info eventInfo)
{
    local sRewardNotice notice;

    eventInfo.LifeSpan = 0;
    notice.EventInfo = eventInfo;
    RewardNotices[RewardNotices.Length] = notice;
}

simulated final function ClientTrophyEarned(string title)
{
    local BTTrophyEventInfo info;

    info = Spawn(Class'BTTrophyEventInfo', Owner);
    info.TrophyEvent.Title = title;
    QueueRewardNotice(info);
}

simulated final function ClientRankingUpdated(
    int previousRank,
    int currentRank,
    int progress,
    int required,
    optional int rating,
    optional int ratingChange)
{
    local BTAchievementEventInfo info;

    info = Spawn(class'BTAchievementEventInfo', Owner);
    info.bRankingNotice = true;
    info.PreviousRank = previousRank;
    info.CurrentRank = currentRank;
    info.Rating = rating;
    info.RatingChange = ratingChange;
    if (currentRank > 0 || previousRank > 0) {
        info.AchievementEvent.Title = "All-time Rank";
        info.AchievementEvent.bEarned = currentRank > 0 && (previousRank == 0 || currentRank < previousRank);
    } else {
        info.AchievementEvent.Title = "Rank Qualification";
        info.AchievementEvent.Count = required;
        info.AchievementEvent.Progress = progress;
    }
    QueueRewardNotice(info);
}

simulated final function ClientCleanTrophies()
{
    Trophies.Length = 0;
}

simulated final function ClientAchievementProgressed( string title, string icon, int progress, int count, optional int points, optional Color effectColor )
{
    local BTAchievementEventInfo info;

    // Worth noting?
    if( progress % Max( Round( count * 0.10 ), 1 ) == 0 )
    {
        info = Spawn(Class'BTAchievementEventInfo', Owner);
        info.AchievementEvent.Title = title;
        info.AchievementEvent.Icon = icon;
        info.AchievementEvent.Progress = progress;
        info.AchievementEvent.Count = count;
        info.AchievementEvent.Points = points;
        info.AchievementEvent.EffectColor = effectColor;
        info.AchievementEvent.bEarned = false;
        QueueRewardNotice(info);
    }

    ClientSendConsoleMessage( "You have made progress on the accolade" @ title );
}

simulated final function ClientAchievementAccomplished( string title, optional string icon, optional int points, optional Color effectColor )
{
    local BTAchievementEventInfo info;

    info = Spawn(Class'BTAchievementEventInfo', Owner);
    info.AchievementEvent.Title = title;
    info.AchievementEvent.Icon = icon;
    info.AchievementEvent.Progress = 0;
    info.AchievementEvent.Count = 0;
    info.AchievementEvent.Points = points;
    info.AchievementEvent.EffectColor = effectColor;
    info.AchievementEvent.bEarned = true;
    QueueRewardNotice(info);

    RecentAchievements.Insert(0, 1);
    RecentAchievements[0].Title = title;
    RecentAchievements[0].Icon = icon;
    RecentAchievements[0].Points = points;
    RecentAchievements[0].EffectColor = effectColor;

    ClientSendConsoleMessage( "You earned the accolade" @ title );
}

simulated final function ClientCleanAchievements()
{
    AchievementsStates.Length = 0;
}

final simulated function SelectStoreCategory(string category)
{
    local int categoryIndex;

    if (bStoreItemsPending || (bStoreItemsReady && StoreItemsCategory ~= category)) {
        return;
    }

    categoryIndex = FindStoreCategory(StoreItemsCategory);
    if (bStoreItemsReady && categoryIndex >= 0) {
        Categories[categoryIndex].CachedItems = Items;
        Categories[categoryIndex].bItemsCached = true;
    }

    StoreItemsCategory = category;
    categoryIndex = FindStoreCategory(category);
    bStoreItemsReady = categoryIndex >= 0 && Categories[categoryIndex].bItemsCached;
    if (bStoreItemsReady) {
        Items = Categories[categoryIndex].CachedItems;
        StoreItemsTotal = Items.Length;
        return;
    }

    Items.Length = 0;
    StoreItemsTotal = 0;
    bStoreItemsPending = true;
    ServerRequestStoreItems(category);
}

final simulated function int FindStoreCategory(string category)
{
    local int i;

    for (i = 0; i < Categories.Length; ++i) {
        if (Categories[i].Name ~= category) {
            return i;
        }
    }

    return -1;
}

simulated final function ClientBeginStoreItems(int total)
{
    StoreItemsTotal = total;
    OnStoreItemsStarted();
}

simulated final function ClientSendItem(string itemName, string id, int cost, byte flags, Material icon)
{
    local int itemIndex;

    itemIndex = Items.Length;
    Items.Length = itemIndex + 1;

    Items[itemIndex].Name = itemName;
    Items[itemIndex].ID = id;
    Items[itemIndex].Cost = cost;
    Items[itemIndex].Access = flags & 0x0F;
    Items[itemIndex].Rarity = (flags & 0x70) >> 4;
    Items[itemIndex].bOwned = (flags & 0x80) != 0;
    Items[itemIndex].IconTexture = icon;
    OnStoreItemReceived( itemIndex );
}

simulated final function ClientSendItemMeta(
    string id,
    string desc,
    string itemClass,
    string itemType,
    string previewOverlay)
{
    local int categoryIndex, i;

    for (i = 0; i < Items.Length; ++i) {
        if (Items[i].ID == id) {
            ApplyStoreItemMetadata(Items[i], desc, itemClass, itemType, previewOverlay);
            break;
        }
    }
    for (categoryIndex = 0; categoryIndex < Categories.Length; ++categoryIndex) {
        for (i = 0; i < Categories[categoryIndex].CachedItems.Length; ++i) {
            if (Categories[categoryIndex].CachedItems[i].ID == id) {
                ApplyStoreItemMetadata(Categories[categoryIndex].CachedItems[i], desc, itemClass, itemType, previewOverlay);
                break;
            }
        }
    }
}

private simulated function ApplyStoreItemMetadata(
    out sStoreItemClient item,
    string desc,
    string itemClass,
    string itemType,
    string previewOverlay)
{
    item.Desc = desc;
    item.ItemClass = itemClass;
    item.ItemType = itemType;
    item.PreviewOverlay = previewOverlay;
    item.bSync = true;
    item.bHasMeta = true;
    item.bMetaRequested = false;
}

private simulated function SetCachedStoreOwnership(string id, bool bOwned)
{
    local int categoryIndex;

    SetStoreOwnership(Items, id, bOwned);
    for (categoryIndex = 0; categoryIndex < Categories.Length; ++categoryIndex) {
        SetStoreOwnership(Categories[categoryIndex].CachedItems, id, bOwned);
    }
}

private simulated function SetStoreOwnership(out array<sStoreItemClient> storeItems, string id, bool bOwned)
{
    local int i;

    for (i = 0; i < storeItems.Length; ++i) {
        if (storeItems[i].ID == id) {
            storeItems[i].bOwned = bOwned;
            return;
        }
    }
}

simulated final function ClientSendStoreCategory(string categoryName, Material iconTexture)
{
    Categories.Insert( 0, 1 );
    Categories[0].Name = categoryName;
    Categories[0].IconTexture = iconTexture;
}

simulated final function ClientStoreCategoriesCompleted()
{
    bReceivedCategories = true;
    OnStoreCategoriesCompleted();
}

simulated final function ClientBeginPlayerItems(int total)
{
    PlayerItemsTotal = total;
    OnPlayerItemsTransferChanged();
}

simulated final function ClientSendItemsCompleted()
{
    bItemsTransferComplete = true;
    OnPlayerItemsTransferChanged();
}

simulated final function ClientSendStoreItemsCompleted()
{
    bStoreItemsPending = false;
    bStoreItemsReady = true;
    OnStoreItemsCompleted();
}

simulated function ServerToggleItem( string id )
{
    PlayerController(Owner).ConsoleCommand( "Store ToggleItem" @ id );
}

final function ServerSetItemEquipped(string id, bool bEquip)
{
    if (PlayerController(Owner) != none && PlayerIndex >= 0) {
        OnSetPlayerItemEquipped(self, id, bEquip);
    }
}

final function ServerUnequipAllPlayerItems()
{
    if (PlayerController(Owner) != none && PlayerIndex >= 0) {
        OnUnequipAllPlayerItems(self);
    }
}

simulated function ServerBuyItem( string id )
{
    PlayerController(Owner).ConsoleCommand( "Store BuyItem" @ id );
}

simulated function ServerSellItem( string id )
{
    PlayerController(Owner).ConsoleCommand( "Store SellItem" @ id );
}

simulated function ServerDestroyItem( string id )
{
    PlayerController(Owner).ConsoleCommand( "Store DestroyItem" @ id );
}

simulated function ServerPerformQuery(string query, optional int requestId)
{
    MRI.OnServerQuery(PlayerController(Owner), self, query, requestId);
}

final function ServerRequestLevelMenu(int requestId)
{
    if (requestId <= 0 || PlayerController(Owner) == none) {
        return;
    }
    if (MRI == none || PlayerId <= 0 || Level.TimeSeconds < NextLevelMenuRequestTime) {
        ClientLevelMenuReady(requestId, false);
        return;
    }

    NextLevelMenuRequestTime = Level.TimeSeconds + 1.0;
    MRI.OnRequestLevelMenu(self, requestId);
    ClientLevelMenuReady(requestId, true);
}

// The hub is represented by map index -1.
final function ServerSelectTrialLevel(
    int requestId,
    int mapIndex,
    optional bool bResumeCheckpoint,
    optional bool bRacePersonalBest,
    optional bool bReset)
{
    if (requestId <= 0 || PlayerController(Owner) == none) {
        return;
    }
    if (MRI == none || PlayerId <= 0 || Level.TimeSeconds < NextLevelSelectionTime) {
        ClientLevelSelectionResult(requestId, "Please try again.");
        return;
    }

    NextLevelSelectionTime = Level.TimeSeconds + 0.5;
    ClientLevelSelectionResult(requestId, MRI.OnSelectTrialLevel(self, mapIndex, bResumeCheckpoint, bRacePersonalBest, bReset));
}

simulated final function bool IsAtCheckpointResumeSpawn(Pawn playerPawn)
{
    return bCanResumeCheckpoint && playerPawn != none && playerPawn.Health > 0
        && playerPawn.Controller == Owner
        && VSize(playerPawn.Location - CheckpointResumeStart) <= 96.0;
}

simulated final function ClientOpenCheckpointMenu()
{
    local PlayerController player;
    local GUIController menus;

    player = PlayerController(Owner);
    if (CheckpointHistoryView != none || player == none || player.Player == none) {
        return;
    }

    menus = GUIController(player.Player.GUIController);
    if (menus != none) {
        menus.OpenMenu(string(class'BTGUI_CheckpointHistory'));
    }
}

final function ServerRequestCheckpointHistory(int requestId)
{
    if (requestId <= 0 || PlayerController(Owner) == none) {
        return;
    }
    if (Level.TimeSeconds < NextCheckpointHistoryRequestTime) {
        ClientCheckpointHistoryComplete(requestId, "", true);
        return;
    }

    NextCheckpointHistoryRequestTime = Level.TimeSeconds + 0.5;
    ClientCheckpointHistoryComplete(requestId, OnRequestCheckpointHistory(self, requestId));
}

private function bool BeginCheckpointMenuAction(int requestId)
{
    if (requestId <= 0 || PlayerController(Owner) == none) {
        return false;
    }
    if (Level.TimeSeconds < NextCheckpointRestoreTime) {
        ClientCheckpointActionResult(requestId, "Please wait before trying again.");
        return false;
    }

    NextCheckpointRestoreTime = Level.TimeSeconds + 0.5;
    return true;
}

final function ServerRestoreCheckpointHistory(int requestId, int snapshotId)
{
    local PlayerController player;

    if (!BeginCheckpointMenuAction(requestId)) {
        return;
    }

    if (snapshotId == 0) {
        player = PlayerController(Owner);
        if (!IsAtCheckpointResumeSpawn(player.Pawn)) {
            ClientCheckpointActionResult(requestId, "Return to the level start to restore your saved checkpoint.");
            return;
        }
        ClientCheckpointActionResult(requestId, OnResumeCheckpoint(player));
    } else {
        ClientCheckpointActionResult(requestId, OnRestoreCheckpointHistory(self, snapshotId));
    }
}

final function ServerClearCheckpoint(int requestId)
{
    if (BeginCheckpointMenuAction(requestId)) {
        ClientCheckpointActionResult(requestId, OnClearCheckpoint(self));
    }
}

simulated final function ClientClearGhostSpectatorRecords()
{
    GhostSpectatorRecords.Length = 0;
}

simulated final function ClientSetGhostSpectatorRecord(
    int mapIndex,
    int playerId,
    int rank,
    string playerName,
    float recordTime,
    string countryCode,
    bool bPersonalBest)
{
    local int index;

    for (index = 0; index < GhostSpectatorRecords.Length; ++index) {
        if (GhostSpectatorRecords[index].MapIndex == mapIndex && GhostSpectatorRecords[index].PlayerId == playerId) {
            break;
        }
    }
    if (index == GhostSpectatorRecords.Length) {
        GhostSpectatorRecords.Length = index + 1;
    }
    GhostSpectatorRecords[index].MapIndex = mapIndex;
    GhostSpectatorRecords[index].PlayerId = playerId;
    GhostSpectatorRecords[index].Rank = rank;
    GhostSpectatorRecords[index].PlayerName = playerName;
    GhostSpectatorRecords[index].RecordTime = recordTime;
    GhostSpectatorRecords[index].CountryFlag = class'BTClient_CountryFlags'.static.LoadCountryFlag(countryCode);
    GhostSpectatorRecords[index].bPersonalBest = bPersonalBest;
}

simulated final function ClientCheckpointHistoryEntry(int requestId, int snapshotId, float elapsed, bool bCurrent, string label)
{
    OnCheckpointHistoryEntry(requestId, snapshotId, elapsed, bCurrent, label);
}

simulated final function ClientCheckpointHistoryComplete(int requestId, string errorText, optional bool bRetry)
{
    OnCheckpointHistoryComplete(requestId, errorText, bRetry);
}

simulated final function ClientCheckpointActionResult(int requestId, string errorText)
{
    OnCheckpointActionResult(requestId, errorText);
}

simulated final function ClientReceiveLevelMenuEntry(int requestId, sLevelMenuEntry entry)
{
    local int i;

    for (i = 0; i < CachedLevelMenuEntries.Length; ++i) {
        if (CachedLevelMenuEntries[i].MapIndex == entry.MapIndex) {
            break;
        }
    }
    CachedLevelMenuEntries[i] = entry;
}

simulated final function ClientLevelMenuReady(int requestId, bool bReceived)
{
    OnLevelMenuReady(requestId, bReceived);
}

simulated final function ClientLevelSelectionResult(int requestId, string errorText)
{
    OnLevelSelectionResult(requestId, errorText);
}

static function BTClient_ClientReplication GetRep( PlayerController PC )
{
    local LinkedReplicationInfo LRI;

    for( LRI = PC.PlayerReplicationInfo.CustomReplicationInfo; LRI != none; LRI = LRI.NextReplicationInfo )
    {
        if( BTClient_ClientReplication(LRI) != none )
        {
            return BTClient_ClientReplication(LRI);
        }
    }
    return none;
}

// Discord profiles are replicated for connected players only.
static function string GetOnlineDiscordId(PlayerController viewer, int playerId)
{
    local PlayerReplicationInfo pri;
    local BTClient_ClientReplication client;
    local int i;

    if (viewer == none || viewer.GameReplicationInfo == none || playerId <= 0) {
        return "";
    }
    for (i = 0; i < viewer.GameReplicationInfo.PRIArray.Length; ++i) {
        pri = viewer.GameReplicationInfo.PRIArray[i];
        client = GetCRI(pri);
        if (client != none && client.PlayerId == playerId) {
            return client.DiscordProfile.UserId;
        }
    }
    return "";
}

event Tick( float deltaTime )
{
    local UseObjective objective;
    local Pawn playerPawn;

    if( PlayerController(Owner) == none )
    {
        Destroy();
        return;
    }

    playerPawn = PlayerController(Owner).Pawn;
    if (SpectatorFireTiming.SourcePawn != none) {
        if (playerPawn != SpectatorFireTiming.SourcePawn || playerPawn.Health <= 0 || playerPawn.Weapon != FireTimingWeapon) {
            RelaySpectatorFireTiming(SpectatorFireTiming.SourcePawn, 0, 0, 0);
            ClearSpectatorFireTiming();
        } else if (Level.TimeSeconds > SpectatorFireTiming.EventTime
            + FMax(1.0, GetFireTimingRemaining(SpectatorFireTiming.PackedCooldown)*0.01 + 0.35)) {
            ClearSpectatorFireTiming();
        }
    }

    if( bAutoPress && playerPawn != none )
    {
        foreach playerPawn.TouchingActors( class'UseObjective', objective )
        {
            if( objective.bDisabled )
                continue;

            PlayerController(Owner).ServerUse();
            if (PlayerController(Owner).Pawn == none) {
                break;
            }
        }
    }
}

simulated event Destroyed()
{
    local int i;

    ClearTimingReferences();
    if (CompletionNotice != none) {
        CompletionNotice.Destroy();
        CompletionNotice = none;
    }
    for (i = 0; i < PendingCompletionNotices.Length; ++i) {
        if (PendingCompletionNotices[i] != none) {
            PendingCompletionNotices[i].Destroy();
        }
    }
    PendingCompletionNotices.Length = 0;

    if (Role == ROLE_Authority && CPRI != none) {
        CPRI.Destroy();
        CPRI = none;
    }

    super.Destroyed();
    for( i = 0 ; i < arraycount(Rankings); ++ i )
    {
        if( Rankings[i] != none )
        {
            Rankings[i].Destroy();
        }
    }

    if( RecordsPRI != none )
    {
        RecordsPRI.Destroy();
    }
}

defaultproperties
{
    CheckpointLivesRemaining=1
    bNetNotify=true

    LastDropChanceTime=-60
    LastObjectiveCompletedTime=-10
    PlayerIndex=-1
    EventTeamIndex=-1
    PersonalTitleEffectColor=(R=255,G=255,B=255,A=255)
    bSkipActorPropertyReplication=false
}
