class BTStatsReplicator extends Info;

const RanksPerTick = 4;

var private BTGUI_PlayerRankingsReplicationInfo Client;

var private BTServer_RecordsData RecordsSource;
var private BTServer_PlayersData PlayersSource;

var private int CurrentIndex;
var private int NumItemsToSkip, NumItemsToReplicate;
var private bool bLastPage;

var private BTRanksList RanksList;

final function Initialize(BTClient_ClientReplication CRI, int firstRank, byte queriedRanksId, int rowCount)
{
    local MutBestTimes BT;
    local int numItems;

    BT = MutBestTimes(Owner);
    RecordsSource = BT.RDat;
    PlayersSource = BT.PDat;
    Client = CRI.Rankings[queriedRanksId];

    switch( queriedRanksId )
    {
        case 0:
            RanksList = BT.Ranks.OverallTopList;
            break;

        case 1:
            RanksList = BT.Ranks.QuarterlyTopList;
            break;

        case 2:
            RanksList = BT.Ranks.DailyTopList;
            break;
    }

    numItems = RanksList.Items.Length;
    Client.ClientSetPlayerRankTotal(numItems, PlayersSource.Player.Length);
    NumItemsToSkip = Min(firstRank, numItems);
    NumItemsToReplicate = Min(numItems - NumItemsToSkip, Clamp(rowCount, 1, BT.MaxRankedPlayers));
    bLastPage = NumItemsToSkip + NumItemsToReplicate >= numItems;
}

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
        SendPlayerRank(NumItemsToSkip + CurrentIndex);
        ++CurrentIndex;
    }
    if (CurrentIndex >= NumItemsToReplicate) {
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
    playerRank.AP           = PlayersSource.Player[playerIndex].PLAchiev;
    playerRank.Hijacks      = PlayersSource.Player[playerIndex].PLRankedRecords[RanksList.RanksTable] << 16 | PlayersSource.Player[playerIndex].PLTopRecords[RanksList.RanksTable];

    Client.ClientAddPlayerRank( playerRank );
}
