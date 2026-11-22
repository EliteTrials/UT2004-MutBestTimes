//=============================================================================
// Copyright 2005-2010 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTServer_ClientSpawnInfo extends Info;

var MutBestTimes BT;

// Don't notify mutators, no need and happens too much because players die so often
event PreBeginPlay();

event Tick( float dt )
{
    local GameObjective Obj;
    local Triggers T;
    local int i, j;

    if (xPawn(Owner) == none || BT == none) {
        Destroy();
        return;
    }

    j = BT.Objectives.Length;
    for( i = 0; i < j; ++ i )
    {
        if( xPawn(Owner) == None )  // Secure
        {
            Destroy();
            return;
        }

        Obj = BT.Objectives[i];
        if( Obj != None && Obj.bActive )
        {
            if( VSize( Owner.Location - Obj.Location ) <= (Obj.CollisionRadius + Owner.CollisionRadius)*1.2
            && Obj.Location.Z - Owner.Location.Z <= (Obj.CollisionHeight + Owner.CollisionHeight)*1.2 )
            {
                xPawn(Owner).ClientMessage( "You were killed by this Objective. Clear your checkpoint to continue" );
                xPawn(Owner).Suicide();
                return;
            }
        }
    }

    if( BT.bTriggersKillClientSpawnPlayers || BT.bAlwaysKillClientSpawnPlayersNearTriggers )
    {
        j = BT.Triggers.Length;
        for( i = 0; i < j; ++ i )
        {
            if( xPawn(Owner) == None )  // Secure
            {
                Destroy();
                return;
            }

            T = BT.Triggers[i];
            if( T != None && T.bBlockNonZeroExtentTraces )
            {
                if( VSize( Owner.Location - T.Location ) <= (T.CollisionRadius + Owner.CollisionRadius)*1.2
                && T.Location.Z - Owner.Location.Z <= (T.CollisionHeight + Owner.CollisionHeight)*1.2 )
                {
                    xPawn(Owner).ClientMessage( "You were killed by this Trigger. Clear your checkpoint to continue" );
                    xPawn(Owner).Suicide();
                    break;
                }
            }
        }
    }
}
