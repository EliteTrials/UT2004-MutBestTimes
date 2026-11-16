class BTClient_Resources extends Engine.Resource;

#exec texture import name=SpeedIcon file="Resources/SpeedIcon.tga" mips=off DXT=5 LODSet=5
#exec texture import name=SpeedRunnerIcon file="Resources/SpeedRunnerIcon.tga" mips=off DXT=5 LODSet=5
#exec texture import name=CheckpointDiscIcon file="Resources/CheckpointDiscIcon.tga" mips=off DXT=5 LODSet=5
#exec texture import name=PersonalRecordIcon file="Resources/PersonalRecordIcon.tga" mips=off DXT=5 LODSet=5

// Styling

var const Color CheckpointDiscColor;

defaultproperties
{
    CheckpointDiscColor=(R=203,G=48,B=79,A=255)
}
