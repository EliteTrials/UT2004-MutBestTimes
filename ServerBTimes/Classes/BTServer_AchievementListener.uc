// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTServer_AchievementListener extends Info;

// Don't need to call CheckReplacement.
event PreBeginPlay();
event PostBeginPlay()
{
    Disable('Tick');
}

event Trigger(Actor other, Pawn eventInstigator)
{
	MutBestTimes(Owner).OnMapAchievementTrigger(Tag, eventInstigator);
}

defaultproperties
{

}