//=============================================================================
// Copyright 2005-2010 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
Class BTServer_ForceTeamRespawn Extends Triggers
    NotPlaceable;

Event Trigger( Actor Other, Pawn EventInstigator )
{
    local Controller    C;
    local Pawn          OldPawn;
    local BTCheckpointHandler checkpointHandler;
    local BTClient_ClientReplication client;

    if ( Role < Role_Authority || !Level.Game.IsA('ASGameInfo') )
        return;

    checkpointHandler = MutBestTimes(Owner).CheckPointHandler;

    for ( C = Level.ControllerList; C != None; C = C.NextController )
    {
        if (C.PlayerReplicationInfo != none && C.PlayerReplicationInfo.Team != none
            && !C.PlayerReplicationInfo.bOnlySpectator && BTGhostController(C) == none)
        {
            client = none;
            if (checkpointHandler != none) {
                client = checkpointHandler.BeginForcedCheckpointRespawn(C);
            }

            if( Vehicle(C.Pawn) != None )
                Vehicle(C.Pawn).KDriverLeave( true );

            if ( C.Pawn != None )
            {
                if( C.Pawn.Weapon == None )
                {
                    OldPawn = C.Pawn;
                    C.UnPossess();
                    OldPawn.Destroy();
                    C.Pawn = None;
                    Level.Game.RestartPlayer( C );
                }
                else
                {
                    // Restore pawn.
                    if( C.Pawn.Health < C.Pawn.HealthMax )
                        C.Pawn.Health = C.Pawn.HealthMax;
                }
            }
            ASGameInfo(Level.Game).RespawnPlayer( C, false );
            if (client != none) {
                client.bForcedCheckpointRespawn = false;
            }
        }
     }
}

DefaultProperties
{
    bStatic=False
    bNoDelete=False
    bCollideActors=False
}
