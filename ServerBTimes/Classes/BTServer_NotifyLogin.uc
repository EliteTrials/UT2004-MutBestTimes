//=============================================================================
// Copyright 2005-2010 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTServer_NotifyLogin extends Info;

var private int Timers;
var PlayerController Player;
var private BTClient_ClientReplication BriefingClient;

event PreBeginPlay()
{
    SetTimer( 0.2, false );
}

event PostBeginPlay();

event Timer()
{
    local string playerHash;

    if (BriefingClient != none) {
        if (Player != none && Player.PlayerReplicationInfo != none && BriefingClient.bBriefingSpawnPending) {
            class'BTTrialBriefing'.static.HoldSpawn(Player);
            SetTimer(0.1, false);
            return;
        }
    }
    else if( Player != none )
    {
        playerHash = Player.GetPlayerIDHash();
        if( playerHash == "" && Timers < 30 ) // if more than 15 trys then drop this replication, Player probably lost connection or is really slow
        {
            ++ Timers;
            // Slow delay because we don't want to replicate CustomReplicationInfo too late i.e. after bNetInitial
            SetTimer( 0.1, false );
            return;
        }
        MutBestTimes(Owner).NotifyPostLogin( Player, playerHash );
        BriefingClient = class'BTClient_ClientReplication'.static.GetCRI(Player.PlayerReplicationInfo);
        if (BriefingClient != none && BriefingClient.bBriefingSpawnPending) {
            class'BTTrialBriefing'.static.HoldSpawn(Player);
            SetTimer(0.1, false);
            return;
        }
    }
    Destroy();
    return;
}
