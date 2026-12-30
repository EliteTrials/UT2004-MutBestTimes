// Copyright 2014-2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTStatsReplicator extends Info;

const RanksPerTick = 4;

var private BTGUI_PlayerRankingsReplicationInfo Client;

var private BTServer_PlayersData PlayersSource;
var private BTRanks Ranks;
var private BTMedals MedalManager;
var private BTClient_MutatorReplicationInfo MRI;

var private int CurrentIndex;
var private int NumItemsToSkip, NumItemsToReplicate;
var private int RequestedFirstRank, RequestedRowCount, PageRevision;
var private bool bLastPage, bPageStarted;

var private BTRanksList RanksList;

final function Initialize(BTClient_ClientReplication CRI, int firstRank, byte queriedRanksId, int rowCount)
{
    local MutBestTimes BT;

    BT = MutBestTimes(Owner);
    Ranks = BT.Ranks;
    MedalManager = BT.Medals;
    MRI = BT.MRI;
    PlayersSource = BT.PDat;
    Client = CRI.Rankings[queriedRanksId];
    RanksList = Ranks.GetList(queriedRanksId);
    RequestedFirstRank = firstRank;
    RequestedRowCount = Clamp(rowCount, 1, BT.MaxRankedPlayers);
    Client.bStreamingRanks = true;
}

private function BeginPage()
{
    local int numItems;

    // A reconciled snapshot replaces the three ranking lists together.
    RanksList = Ranks.GetList(Client.RanksId);
    PageRevision = MRI.PlayerRankingsRevision;
    if (RequestedFirstRank == 0 || Client.ServerPageRevision != PageRevision || bPageStarted) {
        RequestedFirstRank = 0;
        Client.ClientCleanPlayerRanks();
    }
    numItems = RanksList.Items.Length;
    Client.ServerPageRevision = PageRevision;
    Client.ClientSetPlayerRankTotal(numItems, PlayersSource.Player.Length, PageRevision);
    CurrentIndex = 0;
    NumItemsToSkip = Min(RequestedFirstRank, numItems);
    NumItemsToReplicate = Min(numItems - NumItemsToSkip, RequestedRowCount);
    bLastPage = NumItemsToSkip + NumItemsToReplicate >= numItems;
    bPageStarted = true;
}

event Tick( float deltaTime )
{
    local int endIndex;

    if (Client == none || Client.bDeleteMe)
    {
        Destroy();
        return;
    }
    if (Ranks.IsUpdating()) {
        return;
    }
    if (!bPageStarted || PageRevision != MRI.PlayerRankingsRevision) {
        BeginPage();
    }

    endIndex = Min(CurrentIndex + RanksPerTick, NumItemsToReplicate);
    while (CurrentIndex < endIndex) {
        SendPlayerRank(NumItemsToSkip + CurrentIndex);
        ++CurrentIndex;
    }
    if (CurrentIndex >= NumItemsToReplicate) {
        Client.bStreamingRanks = false;
        Client.ClientDonePlayerRanks(bLastPage);
        Destroy(); // We are done here
    }
}

final function SendPlayerRank( int rankIndex )
{
    local int playerIndex;
    local BTGUI_PlayerRankingsReplicationInfo.sPlayerRank playerRank;

    playerIndex = RanksList.Items[rankIndex];
    playerRank.PlayerId     = playerIndex + 1;
    playerRank.CountryCode  = PlayersSource.Player[playerIndex].IpCountry;
    playerRank.Name         = PlayersSource.Player[playerIndex].PLName;
    playerRank.Points       = PlayersSource.Player[playerIndex].PLPoints[RanksList.RanksTable];
    if (RanksList.RanksTable == 0) {
        playerRank.PointsChange = playerRank.Points - PlayersSource.Player[playerIndex].LastKnownPoints;
    }
    playerRank.Stars = PlayersSource.Player[playerIndex].PLTopRecords[RanksList.RanksTable];
    if (MedalManager != none) {
        MedalManager.GetFeaturedMedal(playerIndex, playerRank.MedalCount, playerRank.MedalMask);
    }

    Client.ClientAddPlayerRank( playerRank );
}
