// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTLevelActivityTracker extends Info;

var private MutBestTimes BT;

event PostBeginPlay()
{
    BT = MutBestTimes(Owner);
}

// Can be none if the player left the level.
final function PlayerChangedLevel(BTClient_ClientReplication client, BTClient_LevelReplication newLevel)
{
    local BTClient_LevelReplication oldLevel;

    oldLevel = client.PlayingLevel;
    if (oldLevel == newLevel) {
        return;
    }

    if (oldLevel != none) {
        PlayerLeftLevel(oldLevel);
    }
    if (newLevel != none) {
        PlayerJoinedLevel(newLevel);
    }
}

final function FlushActive()
{
    local BTClient_LevelReplication levelRep;
    local float now;
    local bool bChanged;

    now = Level.TimeSeconds;
    for (levelRep = BT.MRI.BaseLevel; levelRep != none; levelRep = levelRep.NextLevel) {
        if (levelRep.ActivePlayerCount <= 0) {
            continue;
        }

        if (AddPlayHours(levelRep, levelRep.ActiveStartTime, now)) {
            bChanged = true;
        }
        levelRep.ActiveStartTime = now;
    }

    if (bChanged) {
        BT.RDatManager.MarkDirty();
    }
}

private function PlayerJoinedLevel(BTClient_LevelReplication levelRep)
{
    if (levelRep.ActivePlayerCount == 0) {
        levelRep.ActiveStartTime = Level.TimeSeconds;
    }
    ++levelRep.ActivePlayerCount;
}

private function PlayerLeftLevel(BTClient_LevelReplication levelRep)
{
    if (levelRep.ActivePlayerCount <= 0) {
        return;
    }

    --levelRep.ActivePlayerCount;
    if (levelRep.ActivePlayerCount > 0) {
        return;
    }

    if (AddPlayHours(levelRep, levelRep.ActiveStartTime, Level.TimeSeconds)) {
        BT.RDatManager.MarkDirty();
    }
    levelRep.ActiveStartTime = 0.0;
}

private function bool AddPlayHours(BTClient_LevelReplication levelRep, float startedAt, float stoppedAt)
{
    local float playHours;

    // Ignore single level maps; already counted independently along with RTR maps.
    if (BT.UsedSlot == levelRep.MapIndex) {
        return false;
    }

    if (stoppedAt <= startedAt) {
        return false;
    }

    playHours = (stoppedAt - startedAt) / 3600.0;
    if (playHours <= 0.0) {
        return false;
    }

    BT.RDat.Rec[levelRep.MapIndex].PlayHours += playHours;
    return true;
}

defaultproperties
{
    RemoteRole=ROLE_None
}
