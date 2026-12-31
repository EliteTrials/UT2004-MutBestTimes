class BTEndRoundHandler extends Info;

// Don't need to call CheckReplacement.
event PreBeginPlay();
event PostBeginPlay()
{
    super.PostBeginPlay();

    Tag = 'EndRound';
    Disable('Tick');
}

event Trigger(Actor other, Pawn eventInstigator)
{
    MutBestTimes(Owner).NotifyGameEnd(other, eventInstigator);
}
