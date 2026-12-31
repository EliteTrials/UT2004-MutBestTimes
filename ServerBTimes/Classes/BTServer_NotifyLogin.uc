//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTServer_NotifyLogin extends Info;

var private int TimerEventCount;
var PlayerController Player;

event PreBeginPlay()
{
    SetTimer( 0.2, false );
}

event PostBeginPlay();

event Timer()
{
    local string playerHash;

    if (Player != none)
    {
        if (Player.PlayerReplicationInfo == none) {
            // keep waiting
            return;
        }

        playerHash = Player.GetPlayerIDHash();
        if (playerHash == "" && TimerEventCount < 30) // if more than 15 trys then drop this replication, Player probably lost connection or is really slow
        {
            ++ TimerEventCount;
            // Slow delay because we don't want to replicate CustomReplicationInfo too late i.e. after bNetInitial
            SetTimer( 0.1, false );
            return;
        }

        MutBestTimes(Owner).NotifyPostLogin(Player, playerHash);
    }

    Destroy();
    return;
}
