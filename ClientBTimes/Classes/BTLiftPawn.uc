class BTLiftPawn extends ReplicationInfo;

var private xPawn PawnToLift;

replication
{
    reliable if (bNetInitial)
        PawnToLift;
}

event PreBeginPlay();

event PostBeginPlay()
{
    PawnToLift = xPawn(Owner);
}

simulated event PostNetBeginPlay()
{
    if (PawnToLift == none) {
        Destroy();
        return;
    }

    if (Level.NetMode != NM_DedicatedServer) {
        StartLifting();
    }
}

private simulated function StartLifting()
{
    local BodyEffect effect;

    effect = Spawn(class'BodyEffect', PawnToLift,, Location, Rotation);
    effect.DamageType = class'BTDamTypeLiftPawn';
    effect.LifeSpan = 1.5;

    PawnToLift.PlayVictoryAnimation();
    PawnToLift.Velocity = vect(0,0,64);
    PawnToLift.SetPhysics(PHYS_Flying);
    PawnToLift.bSkeletized = true; // Set true so that PlayDying will not trigger a death sound.
    PawnToLift.StartDeRes();
    PawnToLift.PlayDying(class'BTDamTypeLiftPawn', vect(0,0,0));
    PawnToLift.Velocity = vect(0,0,64); // Incase it was undone by any the triggered events above.

    Destroy();
}

defaultproperties
{
    LifeSpan=1.0
    bNetTemporary=true
}