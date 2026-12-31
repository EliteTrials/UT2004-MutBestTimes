class BTAchievement_SirDicky extends Triggers;

// Don't need to call CheckReplacement.
event PreBeginPlay();
event PostBeginPlay()
{
    Disable('Tick');
}

event Touch( Actor A )
{
    super.Touch( A );

    if( xPawn(A) == none )
        return;

    MutBestTimes(Owner).ProcessSirDickyAchievement( Pawn(A) );
}

defaultproperties
{
    CollisionHeight=64
    CollisionRadius=64
}
