// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTRoundStartListener extends Info;

// Don't need to call CheckReplacement.
event PreBeginPlay();
event PostBeginPlay()
{
    Disable('Tick');
}

event Trigger(Actor other, Pawn eventInstigator)
{
    // Only accept the legitimate event origin (see ASGameInfo.BeginRound)
    if (!other.IsA('ASGameInfo') || eventInstigator != none) {
        return;
    }

    MutBestTimes(Owner).StartRoundSession();
}

defaultproperties
{
}
