// Copyright 2014-2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTRecordsReplicator extends Info;

const RFLAG_HAS_PERSONAL_TIME = 0x10;
const RanksPerTick = 4;

var private BTGUI_RecordRankingsReplicationInfo Client;

var private BTServer_RecordsData RecordsSource;
var private BTServer_PlayersData PlayersSource;
var private BTRanks Ranks;

var private int CurrentIndex;
var private int NumItemsToSkip, NumItemsToReplicate, MaxItemsToReplicate;
var private bool bLastPage;

// Index to a map or player.
var private int SourceIndex;
var private float HighestAcquiredPoints;

final function Initialize( BTGUI_RecordRankingsReplicationInfo recordsPRI, int queriedPageIndex, string query )
{
	local MutBestTimes BT;
    local string sourceQuery;
    local int colonIndex;
    local BTClient_LevelReplication myLevel;

    BT = MutBestTimes(Owner);
    RecordsSource = BT.RDat;
    PlayersSource = BT.PDat;
    Ranks = BT.Ranks;
    Client = recordsPRI;

    colonIndex = InStr( query, ":" );
    if( colonIndex != -1 )
    {
        sourceQuery = Left( query, colonIndex );
        query = Mid( query, colonIndex + 1 );
    }
    else
    {
        // Default to map, assume that query is the map's name.
        sourceQuery = "map";
    }

    // Continuation pages belong to the source resolved for page zero.
    if (queriedPageIndex > 0) {
        // Map queries may resolve to a listing of the map's levels.
        if ((sourceQuery ~= "map" || sourceQuery ~= "levels")
            && (Client.RecordsSource ~= "Map" || Client.RecordsSource ~= "Levels")) {
            sourceQuery = Locs(Client.RecordsSource);
        }
        if (!(sourceQuery ~= Client.RecordsSource) || Client.RecordsSourceId <= 0) {
            Warn("Cannot continue a records query without its resolved source");
            Done(true);
            return;
        }
        SourceIndex = Client.RecordsSourceId - 1;
    }

    if (queriedPageIndex == 0) {
        Client.RecordsSourceId = 0;
        Client.RecordsQuery = query;
        Client.RecordsSource = Eval(sourceQuery == "player", "Player", "Map");
    }

    switch( sourceQuery )
    {
        case "levels":
        case "map":
            if (queriedPageIndex == 0) {
                myLevel = BT.GetObjectiveLevelByName(query, true);
                if (myLevel != none) {
                    query = myLevel.GetFullName(BT.CurrentMapName);
                }
                SourceIndex = BT.QueryMapIndex(query);
            } else if (SourceIndex >= RecordsSource.Rec.Length) {
                SourceIndex = -1;
            }
            if (SourceIndex < 0) {
                Client.ClientSetRecordQueryInfo(0, "Map not found. Select a map or enter its full name.", "");
                Done(true);
                return;
            }
            if( RecordsSource.Rec[SourceIndex].SubLevels.Length == 0 )
            {
                GotoState( 'SendMapRecords');
            }
            else
            {
                GotoState( 'SendMapLevels' );
            }
            break;

        case "player":
            if (queriedPageIndex == 0) {
                SourceIndex = BT.QueryPlayerIndex(query);
            } else if (SourceIndex >= PlayersSource.Player.Length) {
                SourceIndex = -1;
            }
            if (SourceIndex < 0) {
                Client.ClientSetRecordQueryInfo(0, "Player not found. Try a player name or ID.", "");
                Done(true);
                return;
            }
            GotoState( 'SendPlayerRecords');
            break;

        default:
            Client.ClientSetRecordQueryInfo(0, "Choose Map or Player to search for records.", "");
            Warn("Received unknown query source" @ sourceQuery$":"$query);
            Done( true );
            return;
    }

    MaxItemsToReplicate = BT.MaxRankedPlayers;
    NumItemsToSkip = queriedPageIndex*MaxItemsToReplicate;
    if( !InitializeSource() )
    {
        Warn("Bad query" @ query);
        Done( true );
        return;
    }
    Client.NetUpdateTime = Level.TimeSeconds - 1;
}

private function Done( bool hasReceivedAll )
{
    Client.ClientDoneRecordRanks( hasReceivedAll );
    Destroy();
}

private function SetPageSize(int totalItems)
{
    NumItemsToReplicate = Clamp(totalItems - NumItemsToSkip, 0, MaxItemsToReplicate);
    bLastPage = NumItemsToSkip + NumItemsToReplicate >= totalItems;
}

event Tick( float deltaTime );
protected function bool InitializeSource();
protected function SendRecordRank( int rankIndex );

state SendRecords
{
    event Tick( float deltaTime )
    {
        local int endIndex;

        if (Client == none || Client.bDeleteMe)
        {
            Destroy();
            return;
        }

        endIndex = Min(CurrentIndex + RanksPerTick, NumItemsToReplicate);
        while (CurrentIndex < endIndex) {
            SendRecordRank(NumItemsToSkip + CurrentIndex);
            ++CurrentIndex;
        }
        if (CurrentIndex >= NumItemsToReplicate) {
            Done(bLastPage);
        }
    }
}

private function string GetMapRatingStatus(int recordCount)
{
    local int required;

    if (RecordsSource.bUseGroupRankings) {
        if (RecordsSource.IsRankedMap(SourceIndex)) {
            return "";
        }
        if (RecordsSource.Rec[SourceIndex].GroupRatingSample == "") {
            return "Waiting for group ratings.";
        }
        return "Unranked in this server group.";
    }
    if (RecordsSource.IgnoreStats(SourceIndex)) {
        return "Ranking is disabled for this map.";
    }
    if (!RecordsSource.Rec[SourceIndex].bMapIsActive) {
        return "This map is outside the ranked rotation.";
    }

    required = class'BTServer_RecordsData'.static.GetMinMapRecords();
    if (recordCount < required) {
        return "Rating and medals unlock at" @ required @ "records.";
    }
    if (GetMapRecordPoints(SourceIndex, 0) == 0.0) {
        return "Rating is pending recalculation.";
    }
    return "";
}

private function float GetMapRecordPoints(int mapIndex, int recordIndex)
{
    if (RecordsSource.HasRoster()) {
        return float(RecordsSource.Rec[mapIndex].GroupRuns[recordIndex].Hundredths) / 100.0;
    }
    if (Ranks != none) {
        return Ranks.GetPointsForTime(mapIndex, RecordsSource.Rec[mapIndex].PSRL[recordIndex].SRT);
    }

    return RecordsSource.Rec[mapIndex].PSRL[recordIndex].Points;
}

state SendMapRecords extends SendRecords
{
    protected function bool InitializeSource()
    {
        local int numItems;

        if( SourceIndex == -1 )
        {
            return false;
        }

        Client.RecordsQuery = RecordsSource.Rec[SourceIndex].TMN;
        Client.RecordsSourceId = SourceIndex + 1;
        Client.RecordsSource = "Map";

        numItems = RecordsSource.BoardCount(SourceIndex);
        Client.ClientSetRecordQueryInfo(numItems, "No times yet. Finish this map to set its first record.",
            GetMapRatingStatus(numItems));
        SetPageSize(numItems);
        if (numItems > 0 && RecordsSource.IsRankedMap(SourceIndex)) {
            HighestAcquiredPoints = GetMapRecordPoints(SourceIndex, 0);
        }
        return true;
    }

    // TODO set SoloRank+1
    protected function SendRecordRank( int rankIndex )
    {
        local int playerIndex;
        local BTGUI_RecordRankingsReplicationInfo.sRecordRank recordRank;
        local BTServer_RecordsData.sSoloRecord run;

        run = RecordsSource.BoardRun(SourceIndex, rankIndex);
        playerIndex = run.PLs - 1;

        recordRank.PlayerId     = playerIndex + 1;
        recordRank.CountryCode  = PlayersSource.Player[playerIndex].IpCountry;
        recordRank.Name         = PlayersSource.Player[playerIndex].PLName;

        if (!RecordsSource.IsRankedMap(SourceIndex) || (!RecordsSource.HasRoster() && HighestAcquiredPoints == 0)) recordRank.Points = -MaxInt;
        else recordRank.Points = GetMapRecordPoints(SourceIndex, rankIndex);

        recordRank.Time         = run.SRT;
        recordRank.Date         = run.RecordedAt;
        recordRank.Flags        = class'BTServer_RecordsData'.static.GetPublicRecordFlags(run.Flags);
        recordRank.MedalMask = byte(class'BTServer_RecordsData'.static.GetEarnedMedalMask(run.Flags));
        if( Client.CRI != none && recordRank.PlayerId == Client.CRI.PlayerId )
        {
            recordRank.Flags = recordRank.Flags | RFLAG_HAS_PERSONAL_TIME;
        }
        if (class'BTMedals'.static.IsLeadingTime(RecordsSource, SourceIndex, recordRank.Time))
        {
            recordRank.Flags = recordRank.Flags | 0x04/**RFLAG_STAR*/;
        }
        Client.ClientAddRecordRank( recordRank );
    }
}

state SendPlayerRecords extends SendRecords
{
    protected function bool InitializeSource()
    {
        local int numItems;

        if( SourceIndex == -1 )
        {
            return false;
        }

        Client.RecordsQuery = PlayersSource.Player[SourceIndex].PLName;
        Client.RecordsSourceId = SourceIndex + 1;
        Client.RecordsSource = "Player";

        numItems = PlayersSource.Player[SourceIndex].RankedRecords.Length;
        Client.ClientSetRecordQueryInfo(numItems, "This player has no personal bests on ranked maps.", "");
        SetPageSize(numItems);
        HighestAcquiredPoints = PlayersSource.Player[SourceIndex].PLPoints[0]; // All time ELO
        return true;
    }

    // TODO set SoloRank+1
    protected function SendRecordRank( int index )
    {
        local int playerIndex, mapIndex, recordIndex;
        local BTServer_RecordsData.sSoloRecord run;
        local BTGUI_RecordRankingsReplicationInfo.sRecordRank recordRank;

        if (Ranks == none || !Ranks.ResolveRankedRecord(SourceIndex, index, mapIndex, recordIndex)
            || !RecordsSource.IsRankedMap(mapIndex)) {
            return;
        }
        run = RecordsSource.BoardRun(mapIndex, recordIndex);
        playerIndex = SourceIndex;

        // HACK: Use PlayerId as RankId
        recordRank.PlayerId     = playerIndex + 1;
        recordRank.RankId       = recordIndex + 1;
        if (RecordsSource.HasRoster()) {
            while (recordRank.RankId > 1 && RecordsSource.Rec[mapIndex].GroupRuns[recordRank.RankId - 2].Millis
                == RecordsSource.Rec[mapIndex].GroupRuns[recordIndex].Millis) {
                --recordRank.RankId;
            }
        }
        recordRank.Name         = RecordsSource.Rec[mapIndex].TMN;
        recordRank.Points       = GetMapRecordPoints(mapIndex, recordIndex);
        recordRank.Time         = run.SRT;
        recordRank.Date         = run.RecordedAt;
        recordRank.Flags        = class'BTServer_RecordsData'.static.GetPublicRecordFlags(run.Flags);
        recordRank.MedalMask = byte(class'BTServer_RecordsData'.static.GetEarnedMedalMask(run.Flags));
        if( RecordsSource.FindRecordSlot( mapIndex, Client.CRI.PlayerId ) != -1 )
        {
            recordRank.Flags = recordRank.Flags | RFLAG_HAS_PERSONAL_TIME;
        }
        if( RecordsSource.IgnoreStats(mapIndex) )
        {
            recordRank.Flags = recordRank.Flags | 0x02/**RFLAG_UNRANKED*/;
        }
        if (class'BTMedals'.static.IsLeadingTime(RecordsSource, mapIndex, recordRank.Time))
        {
            recordRank.Flags = recordRank.Flags | 0x04/**RFLAG_STAR*/;
        }
        Client.ClientAddRecordRank( recordRank );
    }
}

state SendMapLevels extends SendRecords
{
    protected function bool InitializeSource()
    {
        local int numItems;

        if( SourceIndex == -1 )
        {
            return false;
        }

        Client.RecordsQuery = RecordsSource.Rec[SourceIndex].TMN;
        Client.RecordsSourceId = SourceIndex + 1;
        Client.RecordsSource = "Levels";

        numItems = RecordsSource.Rec[SourceIndex].SubLevels.Length;
        Client.ClientSetRecordQueryInfo(numItems, "This map has no listed trial levels.", "");
        SetPageSize(numItems);
        return true;
    }

    protected function SendRecordRank( int index )
    {
        local int mapIndex;
        local BTGUI_RecordRankingsReplicationInfo.sRecordRank recordRank;
        local int numRecords;

        mapIndex = RecordsSource.Rec[SourceIndex].SubLevels[index];

        // HACK: Use PlayerId as RankId
        recordRank.PlayerId     = 0;
        recordRank.RankId       = mapIndex + 1;
        recordRank.Name         = RecordsSource.Rec[mapIndex].TMN;

        numRecords = RecordsSource.Rec[mapIndex].PSRL.Length;
        RecordRank.Other1 = numRecords;
        recordRank.Points = -MaxInt;

        if( RecordsSource.FindRecordSlot( mapIndex, Client.CRI.PlayerId ) != -1 )
        {
            recordRank.Flags = recordRank.Flags | RFLAG_HAS_PERSONAL_TIME;
        }

        if( numRecords > 0 )
        {
            // Points is realized as ELO-map rating
            if (RecordsSource.IsRankedMap(mapIndex) && RecordsSource.Rec[mapIndex].Rating > 0.0) {
                recordRank.Points = RecordsSource.Rec[mapIndex].Rating;
            }
            // Time is realized as the average time it takes for the top players to complete this level.
            recordRank.Time     = RecordsSource.Rec[mapIndex].AverageRecordTime;
            // Date is realized as the registration date as oppossed to the last record date.
            recordRank.Date     = RecordsSource.Rec[mapIndex].RegisteredAt;
        }
        if( RecordsSource.IgnoreStats(mapIndex) )
        {
            recordRank.Flags = recordRank.Flags | 0x02/**RFLAG_UNRANKED*/;
        }
        Client.ClientAddRecordRank( recordRank );
    }
}
