class BTGUI_ScoreboardReplicationInfo extends Info;

var BTClient_ClientReplication CRI;

simulated event PostBeginPlay()
{
    local PlayerController player;

    super.PostBeginPlay();
    if (Level.NetMode == NM_Client) {
        player = Level.GetLocalPlayerController();
    } else {
        player = PlayerController(Owner);
    }

    if (player != none && player.PlayerReplicationInfo != none) {
        CRI = class'BTClient_ClientReplication'.static.GetRep(player);
    }
}

simulated event PostNetBeginPlay()
{
	super.PostNetBeginPlay();
	if( CRI != none && Level.NetMode != NM_DedicatedServer )
	{
		if( !bNetOwner && Level.NetMode == NM_Client )
		{
			Log("Destroying duplicated rep socket"@self);
			Destroy();
			return;
		}
		// Need a minor delay so that we can initialize after specific variables have been set(offline only).
		SetTimer( 0.05, false );
	}
}

simulated event Timer()
{
	RepReady();
}

simulated function RepReady()
{
    if (CRI != none && CRI.RankingsView != none) {
        CRI.RankingsView.ReplicationReady(self);
    }
}

defaultproperties
{
	bAlwaysRelevant=false
	bOnlyRelevantToOwner=true
	RemoteRole=ROLE_SimulatedProxy
    bStatic=false
    bNoDelete=false
}
