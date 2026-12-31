class BTGUI_PlayerRankingsReplicationInfo extends BTGUI_ScoreboardReplicationInfo;

struct sPlayerRank
{
	// sPlayerItem; extending sPlayerItem causes crashes on runtime :(
    var int PlayerId;
    var string CountryCode;
    var transient Texture CountryFlag;
    var string Name;
    var float Points;
	var float PointsChange;

    var int Stars, MedalCount;
    var byte MedalMask;
};

var() array<sPlayerRank> PlayerRanks;

var() const byte RanksId;
var transient bool bPagePending, bAllRanksReceived;
var transient int TotalRankedPlayers, TotalPlayers;
var transient int SnapshotRevision, ServerPageRevision;
var transient bool bStreamingRanks;

replication
{
	reliable if( Role == ROLE_Authority )
		ClientCleanPlayerRanks,
		ClientDonePlayerRanks,
        ClientSetPlayerRankTotal,
		ClientAddPlayerRank,
		ClientUpdatePlayerRank;
}

simulated event PostNetBeginPlay()
{
	if( CRI != none && (bNetOwner || Role == ROLE_Authority) )
	{
		CRI.Rankings[RanksId] = self;
	}
	super.PostNetBeginPlay();
}

// UI hooks
delegate OnPlayerRankReceived( int index, BTGUI_PlayerRankingsReplicationInfo source );
delegate OnPlayerRankUpdated( int index, BTGUI_PlayerRankingsReplicationInfo source );
delegate OnPlayerRanksDone( BTGUI_PlayerRankingsReplicationInfo source, bool bAll );
delegate OnPlayerRanksCleared(BTGUI_PlayerRankingsReplicationInfo source);

// A score averages integer hundredths over at most ten slots. Resolve half
// cents before converting to display text, leaving the ordering score intact.
static final function float DisplayRating(float score)
{
    return float(int((Round(score * 1000.0) + 5) / 10.0)) / 100.0;
}

simulated function QueryNextPlayerRanks(int rowCount)
{
    bPagePending = true;
    CRI.ServerRequestPlayerRanks(PlayerRanks.Length, RanksId, rowCount);
}

simulated function ClientCleanPlayerRanks()
{
    PlayerRanks.Length = 0;
    bAllRanksReceived = false;
    OnPlayerRanksCleared(self);
}

simulated function ClientSetPlayerRankTotal(int rankedTotal, int playerTotal, int revision)
{
    TotalRankedPlayers = rankedTotal;
    TotalPlayers = playerTotal;
    SnapshotRevision = revision;
}

simulated function ClientDonePlayerRanks( optional bool bAll )
{
    bPagePending = false;
    bAllRanksReceived = bAll;
    OnPlayerRanksDone(self, bAll);
}

simulated function ClientAddPlayerRank( sPlayerRank playerRank )
{
    PlayerRanks[PlayerRanks.Length] = playerRank;
    OnPlayerRankReceived( PlayerRanks.Length - 1, self );
}

simulated function ClientUpdatePlayerRank( sPlayerRank playerRank, byte index )
{
    PlayerRanks[index] = playerRank;
    OnPlayerRankUpdated( index, self );
}

defaultproperties
{
	RanksId=0
    TotalRankedPlayers=-1
}
