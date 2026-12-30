// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTFrameMonitor extends Info;

// Level's wall clock is sampled once per frame. Tags describe work in the
// interval, not timings of individual calls. Only format strings on a hitch.
var int ThresholdMs;
var private int LastMs, Count, FinishPlayer, FinishMap, FinishCount;
var private float FrameTime, FinishSeconds;
var private name Tags[24];
var private bool bStarted;

event PreBeginPlay();

event Tick(float deltaTime)
{
    if (!bStarted || FrameTime != Level.TimeSeconds) {
        Sample();
    }
}

private final function Sample()
{
    local int now, gap, i;
    local string detail;

    now = ((Level.Hour*60 + Level.Minute)*60 + Level.Second)*1000 + Level.Millisecond;
    gap = now - LastMs;
    if (gap < -86340000) {
        gap += 86400000;
    }
    // Ignore initialization and large system clock corrections.
    if (bStarted && gap >= ThresholdMs && gap < 60000) {
        if (FinishCount > 0) {
            detail = " finishes=" $ FinishCount $ " lastPlayerId=" $ FinishPlayer
                $ " mapIndex=" $ FinishMap $ " time=" $ FinishSeconds;
        }
        detail $= " work=";
        if (Count == 0) {
            detail $= "unmarked";
        }
        for (i = 0; i < Count; ++i) {
            if (i > 0) {
                detail $= ",";
            }
            detail $= Tags[i];
        }
        if (Count == ArrayCount(Tags)) {
            detail $= "...";
        }
        Log("Server frame gap=" $ gap $ "ms map=" $ Level.Outer.Name $ " at=" $ FrameTime $ detail, 'BTPerf');
    }

    LastMs = now;
    FrameTime = Level.TimeSeconds;
    bStarted = true;
    Count = 0;
    FinishCount = 0;
}

final function Mark(name operation, optional int playerId, optional int mapIndex, optional float playTime)
{
    // Actor tick order varies. Close the prior interval before the first
    // instrumented actor in a new frame appends its work.
    if (FrameTime != Level.TimeSeconds) {
        Sample();
    }
    if (operation == 'Submit') {
        ++FinishCount;
        FinishPlayer = playerId;
        FinishMap = mapIndex;
        FinishSeconds = playTime;
    }
    if (Count < ArrayCount(Tags) && (Count == 0 || Tags[Count - 1] != operation)) {
        Tags[Count] = operation;
        ++Count;
    }
}

defaultproperties
{
    RemoteRole=ROLE_None
    bGameRelevant=true
}
