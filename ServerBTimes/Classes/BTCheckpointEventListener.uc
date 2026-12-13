// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTCheckpointEventListener extends Info;

// Don't need to call CheckReplacement.
event PreBeginPlay();
event PostBeginPlay()
{
    Disable('Tick');
}

event Trigger(Actor other, Pawn eventInstigator)
{
    if (eventInstigator == none || other == none) {
        return;
    }

    BTCheckpointHandler(Owner).PlayerMapCheckpointTrigger(other, eventInstigator);
}

defaultproperties
{
}