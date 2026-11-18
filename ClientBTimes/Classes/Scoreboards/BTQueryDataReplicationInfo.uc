// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTQueryDataReplicationInfo extends ReplicationInfo;

var() const class<BTGUI_QueryDataPanel> DataPanelClass;
var int RequestId;
var string ErrorText;

replication
{
    reliable if (bNetInitial && Role == ROLE_Authority)
        RequestId, ErrorText;

	reliable if( Role < ROLE_Authority )
		Abandon;
}

simulated event PostNetBeginPlay()
{
	super.PostNetBeginPlay();
    if (Level.NetMode != NM_DedicatedServer
        && (Role < ROLE_Authority || Owner == Level.GetLocalPlayerController()))
	{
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
	local BTGUI_RankingsMenu menu;
    local PlayerController localPC;

    localPC = Level.GetLocalPlayerController();
    if (localPC == none || (Role == ROLE_Authority && Owner != localPC)) {
        return;
    }

    menu = class'BTGUI_RankingsMenu'.static.GetMenu(localPC);
	if( menu == none)
	{
		Warn("Received query replication data, but no menu was found");
        Abandon();
        return;
	}

	// Log("RepReady" @ self, Name);
	menu.PassQueryReceived( self );
}

// When the client is certain that this actor is no longer needed, it may request the server to destroy it!
simulated function Abandon()
{
	Destroy();
}

defaultproperties
{
	bAlwaysRelevant=false
	bOnlyRelevantToOwner=true
	// bTearOff=true
	// bNetTemporary=true
	bReplicateMovement=false
	NetPriority=0.5
    LifeSpan=15.0
}
