//==============================================================================
// Copyright (C) 2005-2026 Eliot and .:..:. All Rights Reserved.
//==============================================================================
class BTClient_MutatorReplicationInfo extends ReplicationInfo;

var string
    PlayersBestTimes,
    EndMsg,
    PointsReward,
    Credits,
    RankingPage;

var float
    MapBestTime,
    ObjectiveTotalTime,
    MatchStartTime;

var bool
    bSoloMap,
    bKeyMap,
    bHasInitialized,                                                            // Client Only
    bCompetitiveMode,
    bCheckpointPlacementEnabled;

/* Server and Client */
var enum ERecordState
{
    RS_Active,
    RS_Succeed,
    RS_Failure,
    RS_QuickStart,
} RecordState;

/* Local, ClientReplication */
var BTClient_ClientReplication CR;                                              // Client Only

// Server side stats
var int RecordsCount;
var int MaxRecords;
var int PlayersCount, RankedPlayersCount;
var int MapRatingMinRecords, PlayerRatingMinRecords;

var float TeamTime[2];

// Maybe abit bandwith expensive, but no big deal.
var struct sTeam{
    var string Name;
    var float Points;
    var int Voters;
} Teams[3];

var BTClient_LevelReplication BaseLevel, MapLevel;

replication
{
    reliable if( Role == ROLE_Authority )
        MatchStartTime, ObjectiveTotalTime,
        RecordState, EndMsg,
        bCompetitiveMode, Teams;

    reliable if( bNetDirty && EndMsg != "" )
        PlayersBestTimes, MapBestTime,
        PointsReward;

    // Only replicated once
    reliable if( bNetInitial )
        Credits, RankingPage,
        bSoloMap, bKeyMap, bCheckpointPlacementEnabled,
        RecordsCount, MaxRecords,
        PlayersCount, RankedPlayersCount, MapRatingMinRecords, PlayerRatingMinRecords,
        BaseLevel, MapLevel;

    reliable if( bNetDirty && bCompetitiveMode )
        TeamTime;
}

/** Queries the server for the all time, quarterly or daily player ranks. */
delegate OnRequestPlayerRanks(PlayerController requester, BTClient_ClientReplication CRI, int firstRank, byte ranksId, int rowCount);
delegate OnRequestRecordRanks( PlayerController requester, BTClient_ClientReplication CRI, int pageIndex, string mapName );
delegate OnServerQuery(PlayerController requester, BTClient_ClientReplication CRI, string query, optional int requestId);
delegate bool OnPlayerChangeLevel( Controller other, BTClient_ClientReplication CRI, BTClient_LevelReplication myLevel );

delegate OnRequestLevelMenu(BTClient_ClientReplication CRI, int requestId);

delegate OnGetLocalMapStats(out BTClient_VRI.MapVoteItem mapEntry);
delegate OnGetLocalMapSublevels(BTClient_VRI.MapVoteItem hubEntry, out array<BTClient_VRI.MapVoteItem> sublevels);
delegate string OnPlayLocalRecentMap(string mapName)
{
    return "Local map selection is unavailable.";
}

delegate string OnSelectTrialLevel(
    BTClient_ClientReplication CRI,
    int mapIndex,
    bool bResumeCheckpoint,
    optional bool bRacePersonalBest,
    optional bool bReset)
{
    return "There are no selectable trials on this map.";
}

final function AddLevelReplication( BTClient_LevelReplication levelRep )
{
    local BTClient_LevelReplication other;

    if( BaseLevel == none )
    {
        BaseLevel = levelRep;
        return;
    }

    other = BaseLevel;
    BaseLevel = levelRep;
    levelRep.NextLevel = other;
}

simulated event PostNetBeginPlay()
{
    super.PostNetBeginPlay();
    if( Level.NetMode == NM_DedicatedServer )
    {
        return;
    }
    SetTimer( 0.5, true );
}

simulated event Timer()
{
    if( !bHasInitialized && Level.GetLocalPlayerController() != none )
    {
        InitializeClient();
    }
}

simulated function InitializeClient()
{
    local PlayerController PC;
    local BTClient_Interaction Inter;

    PC = Level.GetLocalPlayerController();
    if( PC != none && PC.Player != none && PC.PlayerReplicationInfo != none )
    {
        if( CR == none )
        {
            CR = Class'BTClient_ClientReplication'.static.GetCRI(PC.PlayerReplicationInfo);
            CR.MRI = self;
        }

        Inter = BTClient_Interaction(PC.Player.InteractionMaster.AddInteraction( string(Class'BTClient_Interaction'), PC.Player ));
        Inter.ClientInitialized( self );

        bHasInitialized = true;
        SetTimer( 0, false );
    }
}

function Reset()
{
    RecordState = RS_Active;
}

// Moved to here for the color operators
final simulated function Color GetFadingColor( Color FadingColor )
{
    local float pulse;

    pulse = 1.0 - (Level.TimeSeconds % 1.0);
    return FadingColor * (1.0 - pulse) + class'HUD'.default.WhiteColor * pulse;
}

defaultproperties
{
    RecordState=RS_Active
    NetUpdateFrequency=2
}
