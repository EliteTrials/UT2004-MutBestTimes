// Test-only source for a checkpoint whose associated location is invalid.
class BTCheckpointTestVolume extends Volume;

var int CheckPointUses;

event PreBeginPlay();
event PostBeginPlay();

defaultproperties
{
    bStatic=False
    bNoDelete=False
    bGameRelevant=True
    bCollideActors=False
    bCollideWorld=False
    RemoteRole=ROLE_None
}
