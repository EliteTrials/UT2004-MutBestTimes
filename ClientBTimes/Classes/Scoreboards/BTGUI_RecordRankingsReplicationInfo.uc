class BTGUI_RecordRankingsReplicationInfo extends BTGUI_ScoreboardReplicationInfo;

struct sRecordRank
{
	// sPlayerItem; extending sPlayerItem causes crashes on runtime :(
    var int PlayerId;
    var string CountryCode;
    var transient Texture CountryFlag;
    var string Name;
    var float Points;

    var int RankId; // Rank starting at 1, 0 if not set
    var float Time;
    var int Other1;
    var int Date;
    var int Flags;
    var byte MedalMask;
};

var() array<sRecordRank> RecordRanks;

var private editconst int CurrentPageIndex;
var transient bool bPagePending, bAllRanksReceived;
var transient int TotalRecords;
var transient string EmptyReason, RatingStatus;

// Client only.
var editconst string RecordsSource;

// Set by server. Holds an id of either a map or record, depending on @RecordsSource.
var editconst int RecordsSourceId;

// Set by client and server.
var editconst string RecordsQuery;

replication
{
	reliable if( Role == ROLE_Authority )
		RecordsSource, RecordsQuery, RecordsSourceId,
		ClientClearRecordRanks, ClientRemoveRecordRank,
		ClientDoneRecordRanks,
        ClientSetRecordQueryInfo,
		ClientAddRecordRank,
		ClientUpdateRecordRank;
}

simulated event PostNetBeginPlay()
{
	if( CRI != none && (bNetOwner || Role == ROLE_Authority) )
	{
		CRI.RecordsPRI = self;
	}
	super.PostNetBeginPlay();
}

// UI hooks
delegate OnRecordRankReceived( int index, BTGUI_RecordRankingsReplicationInfo source );
delegate OnRecordRankUpdated( int index, BTGUI_RecordRankingsReplicationInfo source, optional bool bRemoved );
delegate OnRecordRanksDone( BTGUI_RecordRankingsReplicationInfo source, bool bAll );
delegate OnRecordRanksCleared( BTGUI_RecordRankingsReplicationInfo source );

simulated function QueryRecordRanks( int pageIndex, optional string querySource )
{
	if( querySource != "" )
		RecordsSource = querySource;

	CRI.ServerRequestRecordRanks( pageIndex, RecordsSource$":"$RecordsQuery );
}

simulated function QueryNextRecordRanks( optional bool bReset )
{
    if (bPagePending || (bAllRanksReceived && !bReset)) {
        return;
    }
    if (bReset) {
        CurrentPageIndex = -1;
        bAllRanksReceived = false;
        TotalRecords = -1;
        EmptyReason = "";
        RatingStatus = "";
    }

    bPagePending = true;
    QueryRecordRanks(++CurrentPageIndex);
}

simulated function ClientAddRecordRank( sRecordRank RecordRank )
{
    RecordRanks[RecordRanks.Length] = RecordRank;
    OnRecordRankReceived( RecordRanks.Length - 1, self );
}

simulated function ClientUpdateRecordRank( sRecordRank RecordRank, int index )
{
	// We didn't receive this record yet, no need to perform any updates.
	if( index >= RecordRanks.Length )
	{
		return;
	}

    RecordRanks[index] = RecordRank;
    OnRecordRankUpdated( index, self );
}

simulated function ClientRemoveRecordRank(int index)
{
    if (index < 0) {
        return;
    }

    if (index < RecordRanks.Length) {
        RecordRanks.Remove(index, 1);
    }
    if (TotalRecords > 0) {
        --TotalRecords;
    }
    OnRecordRankUpdated(index, self, true);
}

simulated function ClientSetRecordQueryInfo(int total, string emptyText, string ratingText)
{
    TotalRecords = total;
    EmptyReason = emptyText;
    RatingStatus = ratingText;
}

simulated function ClientDoneRecordRanks( optional bool bAll )
{
    bPagePending = false;
    bAllRanksReceived = bAll;
    OnRecordRanksDone(self, bAll);
}

simulated function ClientClearRecordRanks()
{
    RecordRanks.Length = 0;
    bAllRanksReceived = false;
    if (!bPagePending) {
        CurrentPageIndex = -1;
    }
    OnRecordRanksCleared(self);
}

defaultproperties
{
	RecordsSource="Map"
	CurrentPageIndex=-1
    TotalRecords=-1
}
