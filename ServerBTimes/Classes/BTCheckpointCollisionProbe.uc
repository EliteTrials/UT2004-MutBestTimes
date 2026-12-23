// World-only query actor. It never touches gameplay actors or replicates.
class BTCheckpointCollisionProbe extends Actor;

event PhysicsVolumeChange(PhysicsVolume NewVolume);

defaultproperties
{
    bHidden=True
    bGameRelevant=True
    DrawType=DT_None
    bCollideActors=False
    bBlockActors=False
    bBlockPlayers=False
    bCollideWorld=False
    RemoteRole=ROLE_None
    CollisionRadius=0
    CollisionHeight=0
    Physics=PHYS_None
}
