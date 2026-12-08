class BTLiftPawn extends ReplicationInfo;

var private xPawn PawnToLift;
var private bool bLiftStarted;
var private float LiftElapsed;
var private float DistanceLifted;

var() float LiftDuration;
var() float LiftDistance;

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
        PawnToLift = xPawn(Owner);
    }

    if (PawnToLift == none) {
        Destroy();
        return;
    }

    if (Level.NetMode != NM_DedicatedServer) {
        BeginLift();
    }
}

simulated function BeginLift()
{
    local BodyEffect effect;

    if (bLiftStarted || PawnToLift == none) {
        return;
    }

    bLiftStarted = true;
    PawnToLift.bSkeletized = true;

    if (Level.NetMode != NM_DedicatedServer) {
        PawnToLift.PlayVictoryAnimation();

        effect = Spawn(class'BodyEffect', PawnToLift,, PawnToLift.Location, PawnToLift.Rotation);
        if (effect != none) {
            effect.DamageType = class'BTDamTypeLiftPawn';
            effect.LifeSpan = 1.5;
        }

        PawnToLift.StartDeRes();
    }

    // Keep the existing death-lift animation without entering Karma ragdoll.
    PawnToLift.AmbientSound = none;
    PawnToLift.bCanTeleport = false;
    PawnToLift.bReplicateMovement = false;
    PawnToLift.bTearOff = true;
    PawnToLift.bPlayedDeath = true;
    PawnToLift.HitDamageType = class'BTDamTypeLiftPawn';
    PawnToLift.TakeHitLocation = PawnToLift.Location;
    PawnToLift.FireState = FS_None;
    PawnToLift.AnimBlendParams(1, 0.0);
    PawnToLift.GotoState('Dying');
    PawnToLift.LifeSpan = LiftDuration + 1.0;

    FreezePawn();
    LifeSpan = LiftDuration + 0.1;
}

simulated event Tick(float DeltaTime)
{
    local float moveDistance;
    local vector moveDelta;

    if (!bLiftStarted) {
        return;
    }

    if (PawnToLift == none) {
        Destroy();
        return;
    }

    FreezePawn();

    if (LiftDuration > 0.0 && DeltaTime > 0.0 && LiftElapsed < LiftDuration && DistanceLifted < LiftDistance) {
        moveDistance = LiftDistance * DeltaTime / LiftDuration;
        if (moveDistance > LiftDistance - DistanceLifted) {
            moveDistance = LiftDistance - DistanceLifted;
        }

        moveDelta = vect(0,0,0);
        moveDelta.Z = moveDistance;
        if (moveDistance > 0.0 && PawnToLift.Move(moveDelta)) {
            DistanceLifted += moveDistance;
        }

        LiftElapsed += DeltaTime;
    }

    if (LiftElapsed >= LiftDuration) {
        Destroy();
    }
}

private simulated function FreezePawn()
{
    if (PawnToLift.Physics != PHYS_None) {
        PawnToLift.SetPhysics(PHYS_None);
    }

    PawnToLift.Velocity = vect(0,0,0);
    PawnToLift.Acceleration = vect(0,0,0);
    PawnToLift.SetCollision(true, false, false);
    PawnToLift.bCollideWorld = true;
    PawnToLift.bProjTarget = false;
}

defaultproperties
{
    LiftDuration=1.6
    LiftDistance=32.0
    LifeSpan=2.0
    bNetTemporary=true
}
