// Test-only obstruction for a checkpoint in an isolated server.
class BTCheckpointTestBlocker extends Actor;

defaultproperties
{
    bGameRelevant=True
    bHidden=True
    bCollideActors=True
    bBlockActors=True
    bBlockPlayers=True
    bCollideWorld=False
    RemoteRole=ROLE_None
    CollisionRadius=32
    CollisionHeight=44
}
