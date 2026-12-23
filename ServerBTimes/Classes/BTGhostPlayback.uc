// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGhostPlayback extends Info
    dependson(BTGhostData);

var const class<BTClient_GhostMarker> GhostMarkerClass;
var const class<BTGhostController> GhostControllerClass;

/** The active player that controls this ghost's playback (GhostFollow). */
var PlayerController    CustomController;
var BTGhostController   Controller;
var string              GhostName;
var string              GhostChar;
var int                 GhostPlayerId;
var int                 GhostPlayerIndex;
var BTGhostData         GhostData;
var bool                GhostDisabled;
var bool                bPersonalBest, bWatchReplay, bControlsWatchView, bLoopWatch;
var string              GhostPackageName, GhostMapName;
var int                 GhostMapIndex;

var private MutBestTimes BT;
var private BTClient_LevelReplication MyLevel;
var private int NextFrameIndex, NextEventIndex;
var private float TimelineStartTime, TimelineSeekTime;
var private vector SpawnOffset;
var private bool bOwnsMarkers, bSkipStartDelay;
var private bool bTimelineStarted, bRestoreTimeline;
var private bool bTimelineHasPhysics;

delegate OnGhostEndPlay( BTGhostPlayback playback );

event PreBeginPlay()
{
	BT = MutBestTimes(Owner);
}

final function InstallMarkers( optional bool replaceOld )
{
    local BTGhostPlayback playback;
    local BTClient_GhostMarker marker;
    local float elapsed;

    if( !BT.bAddGhostTimerPaths || !BT.bSoloMap )
        return;

    if( replaceOld )
    {
        // Cleanup any marker of this ghost's level, even if they belong to another ghost.
        foreach DynamicActors( class'BTClient_GhostMarker', marker )
        {
            playback = BTGhostPlayback(marker.Owner);
            if (playback != none && playback.GhostMapIndex == GhostMapIndex)
            {
                marker.Destroy();
            }
        }
    }

    Clock(elapsed);
    AddMarkers();
    UnClock(elapsed);
    BT.ReportSlowWork("ghost marker installation", elapsed);
}

const MinimumRequiredGhostFrames = 10;
const MaximumMarkerSamples = 4000;
const MinimumFrameDistance = 512;

private function AddMarkers()
{
    local int i, step, moveCount;
    local float recordDuration;
    local bool bHasTimeline;
    local BTClient_GhostMarker marker;
    local BTGhostData.sGhostFrameDataType firstMove, move;

    // Log( "Adding frame markers for ghost" @ GhostName @ GhostMapName );
    moveCount = GhostData.GetMoveCount();
    if (moveCount > MinimumRequiredGhostFrames)
    {
        ResolveSpawnOffset();
        bHasTimeline = GhostData.GetEventCount() > 0;
        if (bHasTimeline) {
            recordDuration = GetTimelineDuration();
        } else if (GhostData.PlayerRecordTime > 0.0) {
            recordDuration = GhostData.PlayerRecordTime;
        } else if (MyLevel != none) {
            recordDuration = MyLevel.TopTime;
        }
        if (recordDuration <= 0.0) {
            return;
        }

        GhostData.GetMoveData(0, firstMove);
        // Spread the same sampling budget across longer recordings.
        step = 1 + (moveCount - 1)/MaximumMarkerSamples;
        for (i = 0; i < moveCount; i += step)
        {
            GhostData.GetMoveData(i, move);
            if ((marker == none && VSize(firstMove.Location - move.Location) >= MinimumFrameDistance)
                || (marker != none && VSize(marker.Location - SpawnOffset - move.Location) >= MinimumFrameDistance)) {
                marker = Spawn(GhostMarkerClass, self,, move.Location + SpawnOffset, move.Rotation);
                if (marker != none) {
                    marker.MoveIndex = i;
                    marker.MarkerRecordTime = FClamp(GhostData.GetMoveTime(i), 0.0, recordDuration);
                    if (bHasTimeline) {
                        marker.MarkerRecordTime += GhostData.RelativeStartTime;
                    }
                }
            }
        }

        if (bHasTimeline && (marker == none || marker.MoveIndex != moveCount - 1)) {
            GhostData.GetMoveData(moveCount - 2, firstMove);
            GhostData.GetMoveData(moveCount - 1, move);
            if (VSize(firstMove.Location - move.Location) > 1.0) {
                marker = Spawn(GhostMarkerClass, self,, move.Location + SpawnOffset, move.Rotation);
                if (marker != none) {
                    marker.MoveIndex = moveCount - 1;
                    marker.MarkerRecordTime = GhostData.RelativeStartTime
                        + FClamp(GhostData.GetMoveTime(moveCount - 1), 0.0, recordDuration);
                }
            }
        } else if (GhostData.bHasDeltaMove && GhostData.GetDeltaMoveData(move)) {
            GhostData.GetMoveData(moveCount - 1, firstMove);
            if (VSize(firstMove.Location - move.Location) > 1.0) {
                marker = Spawn(GhostMarkerClass, self,, move.Location + SpawnOffset, move.Rotation);
                if (marker != none) {
                    marker.MoveIndex = moveCount - 1;
                    marker.MarkerRecordTime = recordDuration;
                }
            }
        }
    }
    bOwnsMarkers = true;
}

private function ClearMarkers()
{
    local BTClient_GhostMarker marker;

    if( !bOwnsMarkers )
    {
        return;
    }

    foreach DynamicActors( class'BTClient_GhostMarker', marker )
    {
        if( marker.Owner != self )
            continue;

        marker.Destroy();
    }
    bOwnsMarkers = false;
}

private function CreateGhostController()
{
    local PlayerReplicationInfo PRI;
    local float elapsed;

    Clock(elapsed);
    Controller = Spawn( GhostControllerClass );
    UnClock(elapsed);
    BT.ReportSlowWork("ghost controller spawn", elapsed);
    if (Controller == none || Controller.PlayerReplicationInfo == none) {
        return;
    }

    PRI = Controller.PlayerReplicationInfo;
    PRI.PlayerName = GhostName;
    if (CustomController != none) {
        // TeamGame counts bot PRIs by team when a spectator joins the match.
        PRI.bNoTeam = true;
    } else if (ASGameInfo(Level.Game) != none) {
        PRI.Team = TeamGame(Level.Game).Teams[ASGameInfo(Level.Game).CurrentAttackingTeam];
    } else if (TeamGame(Level.Game) != none) {
        PRI.Team = TeamGame(Level.Game).Teams[0];
    }
    PRI.CharacterName = GhostChar;

    ResolveSpawnOffset();
}

private function ResolveSpawnOffset()
{
    if (MyLevel == none) {
        MyLevel = BT.GetObjectiveLevelByFullName(GhostMapName);
    }
    SpawnOffset = vect(0,0,0);
    if (MyLevel != none && BT.MRI.MapLevel == none && MyLevel.HasPlayerStart()) {
        SpawnOffset = MyLevel.GetSpawnLocation() - GhostData.GetStartLocation();
    }
}

final function int FindClosestMarkerFrame(vector location, out float distance)
{
    local BTClient_GhostMarker marker;
    local int i, nearestFrame, lastFrame, step, low, high, moveCount;
    local float candidateDistance;
    local vector delta;

    distance = float(MaxInt);
    nearestFrame = -1;

    if (GhostData == none || GhostData.GetMoveCount() == 0) {
        return nearestFrame;
    }
    moveCount = GhostData.GetMoveCount();

    ResolveSpawnOffset();

    if (bOwnsMarkers) {
        foreach DynamicActors(class'BTClient_GhostMarker', marker) {
            if( marker.Owner != self )
                continue;

            i = marker.MoveIndex;
            if (marker.bDeleteMe || i < 0 || i >= moveCount) {
                continue;
            }
            delta = marker.Location - location;
            candidateDistance = delta Dot delta;
            if ((nearestFrame < 0 || candidateDistance < distance) && GhostData.GetFrameHealth(i) > 0) {
                nearestFrame = i;
                distance = candidateDistance;
            }
        }

        if (nearestFrame >= 0) {
            return nearestFrame;
        }
    }

    // Custom ghosts and recordings with hidden paths can seek on their saved frames.
    // Sample very long recordings first, then refine around the closest sample.
    lastFrame = moveCount - 1;
    step = Max(1, lastFrame/4096);
    for (i = 0; i <= lastFrame; i = Min(i + step, lastFrame)) {
        ConsiderFrame(i, location, nearestFrame, distance);
        if (i == lastFrame) {
            break;
        }
    }

    if (step > 1 && nearestFrame >= 0) {
        low = Max(0, nearestFrame - step);
        high = Min(lastFrame, nearestFrame + step);
        for (i = low; i <= high; ++i) {
            ConsiderFrame(i, location, nearestFrame, distance);
        }
    }

    return nearestFrame;
}

private function ConsiderFrame(int i, vector location, out int nearestFrame, out float distance)
{
    local vector delta;
    local float candidateDistance;
    local BTGhostData.sGhostFrameDataType move;

    GhostData.GetMoveData(i, move);
    delta = move.Location + SpawnOffset - location;
    candidateDistance = delta Dot delta;
    if ((nearestFrame < 0 || candidateDistance < distance) && GhostData.GetFrameHealth(i) > 0) {
        nearestFrame = i;
        distance = candidateDistance;
    }
}

// Get a frame with the relative spawn offset.
final function GetRelativeFrame(int frameIndex, out vector location, out rotator viewRotation)
{
    GhostData.GetFrame(frameIndex, location, viewRotation, SpawnOffset);
}

final function EPhysics GetFramePhysics(int frameIndex)
{
    local BTGhostData.sGhostFrameDataType move;
    local BTGhostData.EMoveDeltaFrameType eventType;
    local int stateIndex, stateValue;
    local float eventTime;

    stateIndex = FindTimelineIndex(GhostData.GetMoveTime(frameIndex), true);
    while (stateIndex-- > 0) {
        if (!GhostData.GetEvent(GhostData.GetStateEventIndex(stateIndex), eventTime, eventType, stateValue)) {
            break;
        }
        if (eventType == FT_PhysicsChange && IsValidTimelinePayload(eventType, stateValue)) {
            return EPhysics(stateValue & 255);
        }
        if (eventType == FT_Spawn || eventType == FT_Died) {
            break;
        }
    }

    GhostData.GetMoveData(frameIndex, move);
    if (Abs(move.Velocity.Z) > 1.0 || Abs(move.Acceleration.Z) > 1.0) {
        return PHYS_Falling;
    }

    return PHYS_Walking;
}

private function float PlayFPS()
{
    return 1f/GhostData.UsedGhostFPS;
}

private function UpdateReplayRecord(BTClient_Ghost ghost)
{
    local int recordIndex, playerIndex;
    local float recordTime;
    local BTClient_GhostReplication replay;

    if (ghost == none || GhostPlayerId <= 0 || GhostPlayerId > BT.PDat.Player.Length) {
        return;
    }

    playerIndex = GhostPlayerId - 1;
    ghost.ReplayPlayerName = BT.PDat.Player[playerIndex].PLName;
    ghost.ReplayCountryCode = BT.PDat.Player[playerIndex].IpCountry;
    ghost.ReplayMapIndex = GhostMapIndex;
    ghost.ReplayPlayerId = GhostPlayerId;

    // Search again as the index may have shifted.
    recordIndex = BT.RDat.FindRecordSlot(GhostMapIndex, GhostPlayerId);
    if (recordIndex != -1) {
        recordTime = BT.RDat.Rec[GhostMapIndex].PSRL[recordIndex].SRT;
        ghost.ReplayMedal = class'BTMedals'.static.GetHighestMedal(
            class'BTServer_RecordsData'.static.GetEarnedMedalMask(BT.RDat.Rec[GhostMapIndex].PSRL[recordIndex].Flags));
        ghost.ReplayRank = recordIndex + 1;
        ghost.ReplayRecordTime = recordTime;
    } else {
        ghost.ReplayRank = 0;
        ghost.ReplayRecordTime = 0.0;
        ghost.ReplayMedal = 0;
    }
    replay = Controller.GhostReplication;
    if (replay != none) {
        replay.PlayerId = GhostPlayerId;
        replay.CountryCode = ghost.ReplayCountryCode;
        replay.SoloRank = ghost.ReplayRank;
        replay.Rank = BT.GetOverallPlayerRank(playerIndex);
        BT.ApplyPersonalTitle(replay, playerIndex);
        replay.bIsPremiumMember = BT.PDat.Player[playerIndex].bHasPremium;
        replay.BTLevel = BT.PDat.GetLevel(playerIndex, replay.BTExperience);
        replay.PersonalTime = ghost.ReplayRecordTime;
        replay.PlayingLevel = MyLevel;
        replay.NetUpdateTime = Level.TimeSeconds - 1.0;
    }
    ghost.NetUpdateTime = Level.TimeSeconds - 1.0;
}

final function RefreshSpectatorRecord(optional BTGhostData newRecording)
{
    local BTClient_ClientReplication CRI;
    local int recordIndex, playerIndex;
    local float elapsed;

    if (newRecording != none) {
        if (bTimelineStarted) {
            elapsed = Level.TimeSeconds - TimelineStartTime;
        } else {
            elapsed = GhostData.GetMoveTime(NextFrameIndex);
        }
        if (Controller != none && Controller.GhostReplication != none) {
            Controller.GhostReplication.StopRunTimer();
        }
        GhostData = newRecording;
        ResolveSpawnOffset();
        bTimelineStarted = false;
        NextEventIndex = 0;
        ClearTimelineState();
        if (GhostData.GetEventCount() > 0) {
            TimelineSeekTime = FClamp(elapsed, 0.0, GetTimelineDuration());
            NextFrameIndex = GhostData.FindMoveAtTime(TimelineSeekTime);
            bRestoreTimeline = true;
        }
        if (!GhostDisabled) {
            SetTimer(PlayFPS(), true);
        }
    }
    if (Controller != none) {
        UpdateReplayRecord(BTClient_Ghost(Controller.Pawn));
    }
    if (CustomController == none || GhostPlayerId <= 0 || GhostPlayerId > BT.PDat.Player.Length) {
        return;
    }

    CRI = BT.GetRep(CustomController);
    recordIndex = BT.RDat.FindRecordSlot(GhostMapIndex, GhostPlayerId);
    if (CRI == none || recordIndex < 0) {
        return;
    }

    playerIndex = GhostPlayerId - 1;
    CRI.ClientSetGhostSpectatorRecord(
        GhostMapIndex,
        GhostPlayerId,
        recordIndex + 1,
        BT.PDat.Player[playerIndex].PLName,
        BT.RDat.Rec[GhostMapIndex].PSRL[recordIndex].SRT,
        BT.PDat.Player[playerIndex].IpCountry,
        bPersonalBest
    );
}

final function StartPlay()
{
    if (GhostData == none || GhostData.GetMoveCount() == 0 || GhostData.UsedGhostFPS <= 0) {
        return;
    }

    if (Controller == none) {
        CreateGhostController();
    } else if (Controller.Pawn != none) {
        UpdateReplayRecord(BTClient_Ghost(Controller.Pawn));
    }

    SetTimer( PlayFPS(), true );
    Timer();
}

final function PausePlay()
{
    SetTimer( 0f, false );
    if (Controller != none && Controller.GhostReplication != none) {
        Controller.GhostReplication.StopRunTimer();
    }
}

final function ClearControllerForQuickStart()
{
    PausePlay();
    if (Controller != none && !Controller.bDeleteMe) {
        Controller.Destroy();
    }
    Controller = none;
}

final function RestartPlay(optional int frameIndex, optional bool bSeek)
{
    if (GhostData == none || GhostData.GetMoveCount() == 0) {
        return;
    }

    NextFrameIndex = Clamp(frameIndex, 0, GhostData.GetMoveCount() - 1);
    NextEventIndex = 0;
    bTimelineStarted = false;
    bRestoreTimeline = bSeek;
    TimelineSeekTime = 0.0;
    if (bSeek || NextFrameIndex > 0) {
        TimelineSeekTime = GhostData.GetMoveTime(NextFrameIndex);
    }
    ClearTimelineState();
    if (Controller != none && BTClient_Ghost(Controller.Pawn) != none) {
        BTClient_Ghost(Controller.Pawn).ResetReplayState();
        if (Controller.GhostReplication != none) {
            Controller.GhostReplication.StopRunTimer();
        }
    }
    bSkipStartDelay = bSeek;
    GhostDisabled = false;
    StartPlay();
}

private function bool IsDisabled()
{
    return GhostData == none || GhostDisabled || (BT.RDat.Rec[BT.UsedSlot].TMGhostDisabled);
}

private function PlayNextFrame()
{
    local BTClient_Ghost p;
    local int eventCount;
    local float elapsed, remaining, spawnElapsed;

    if (bControlsWatchView && Controller != none && Controller.Pawn != none && CustomController != none
        && (CustomController.ViewTarget != Controller.Pawn || IsDisabled())) {
        FinishPlayback();
        return;
    }
    if (IsDisabled()) {
        return;
    }

    // Don't play until we have elapsed the same time as when the ghost' began recording.
    if (!bSkipStartDelay && Level.TimeSeconds - BT.MRI.MatchStartTime < GhostData.RelativeStartTime)
    	return;

    if (Controller == none) {
        return;
    }

    eventCount = GhostData.GetEventCount();
    if (eventCount > 0) {
        if (!bTimelineStarted) {
            bTimelineStarted = true;
            TimelineStartTime = Level.TimeSeconds - TimelineSeekTime;
        }
        elapsed = FMax(TimelineSeekTime, Level.TimeSeconds - TimelineStartTime);
        if (NextEventIndex >= eventCount) {
            remaining = GetTimelineDuration() - elapsed;
            if (remaining > 0.0) {
                SetTimer(FMax(0.001, remaining), false);
            } else {
                FinishPlayback();
            }
            return;
        }
        remaining = GhostData.GetMoveTime(0) - elapsed;
        if (remaining > 0.0) {
            SetTimer(FMax(0.001, remaining), false);
            return;
        }
    } else if (NextFrameIndex >= GhostData.GetMoveCount()) {
        FinishPlayback();
        return;
    }

    p = BTClient_Ghost(Controller.Pawn);
    if (p == none || !Controller.HasGhostPawn()) {
        Clock(spawnElapsed);
        p = BTClient_Ghost(Controller.CreateGhostPawn(GhostData, NextFrameIndex, SpawnOffset));
        UnClock(spawnElapsed);
        BT.ReportSlowWork("ghost pawn creation", spawnElapsed);
        if (p == none) {
            // Retry on a subsequent sample if the current position cannot spawn a ghost.
            if (++NextFrameIndex >= GhostData.GetMoveCount()) {
                FinishPlayback();
            } else if (eventCount > 0) {
                SetTimer(PlayFPS(), false);
            }
            return;
        }

        UpdateReplayRecord(p);

        // Summoned ghost?
        if (CustomController != none) {
            p.ReplayRequester = CustomController.PlayerReplicationInfo;
            p.bPersonalBest = bPersonalBest;
            p.bWatchReplay = bWatchReplay;

            // p.bOnlyRelevantToOwner = true;
            // p.SetOwner( CustomController );
            // Blocks the ghost from being spectated.
            Controller.PlayerReplicationInfo.bOnlySpectator = true;
        }
    }

    if (Controller.GhostReplication != none && (!Controller.GhostReplication.RunTimer.bStarted
        || Controller.GhostReplication.RunTimer.bStopped)) {
        if (eventCount == 0) {
            elapsed = NextFrameIndex*PlayFPS();
        }
        Controller.GhostReplication.SetRunTimerStart(Level.TimeSeconds - elapsed);
    }

    // Undo any external collision enables.
    if( p.bCollideActors )
    {
        p.SetCollision( false, false, false );
    }

    if (eventCount > 0) {
        if (PlayTimeline(p, eventCount, elapsed)) {
            SetTimer(FMax(0.001, GhostData.GetEventTime(NextEventIndex) - elapsed), false);
            return;
        }
        remaining = GetTimelineDuration() - elapsed;
    } else if (PerformNextMove(NextFrameIndex, p, SpawnOffset)) {
        return;
    }

    p.Velocity = vect(0,0,0);
    p.Acceleration = vect(0,0,0);
    // Give the final watched frame one interval before returning the camera.
    if (eventCount > 0 && (bWatchReplay || remaining > 0.0)) {
        SetTimer(FMax(PlayFPS(), remaining), false);
    } else if (bLoopWatch && eventCount == 0) {
        // Let the final legacy frame display before the next tick restarts the watch.
        SetTimer(PlayFPS(), false);
    } else if (!bWatchReplay) {
        FinishPlayback();
    }
}

/**
 * Plays the next movement for Ghost.
 * Returns true if more moves are available.
 */
final function bool PerformNextMove(out int nextMove, BTClient_Ghost p, vector spawnOffset)
{
    if (nextMove >= GhostData.GetMoveCount()) {
        return false;
    }

    ApplyMove(nextMove, p, spawnOffset, true);
    return ++nextMove < GhostData.GetMoveCount();
}

private function ApplyMove(int frameIndex, BTClient_Ghost p, vector spawnOffset, bool bLegacy)
{
    local BTGhostData.sGhostFrameDataType move;
    local Rotator rot;
    local Vector loc;

    GhostData.GetMoveData(frameIndex, move);
    if (bLegacy) {
        p.ReplayPhysics = PHYS_None;
        p.Health = GhostData.GetFrameHealth(frameIndex);
        p.bHidden = p.Health <= 0;
    }

    rot = move.Rotation;
    rot.Pitch = 0; // Pawns don't use pitch!
    loc = move.Location + spawnOffset;
    if (p.ReplayVehicleClass == "") {
        // Move() causes some issues with non vehicles :(
        // It had better interpolation but on ocassional it gets stuck for 5 seconds against a wall, especially after teleporting.
        p.SetLocation(loc);
    } else {
        if (!p.Move(loc - p.Location)) {
            p.SetLocation(loc);
        }
    }
    p.SetRotation(rot);
    p.SetViewRotation(move.Rotation);
    p.Velocity = move.Velocity;
    if ((bLegacy || !bTimelineHasPhysics) && p.Velocity.Z > 0 && p.Physics == PHYS_Walking) {
        p.SetPhysics(PHYS_Falling);
    }
    p.Acceleration = move.Acceleration;
    p.NetUpdateTime = p.Level.TimeSeconds - 1.0;
}

private function float GetTimelineDuration()
{
    return FMax(GhostData.GetLastEventTime(), GhostData.PlayerRecordTime - GhostData.RelativeStartTime);
}

private function bool PlayTimeline(BTClient_Ghost p, int eventCount, float elapsed)
{
    local float eventTime;
    local BTGhostData.EMoveDeltaFrameType eventType;
    local int stateValue;

    if (bRestoreTimeline) {
        RestoreTimelineState(p, TimelineSeekTime);
        bRestoreTimeline = false;
    }
    while (NextEventIndex < eventCount) {
        if (!GhostData.GetEvent(NextEventIndex, eventTime, eventType, stateValue)) {
            NextEventIndex = eventCount;
            return false;
        }
        if (eventTime > elapsed) {
            break;
        }
        if (IsValidTimelinePayload(eventType, stateValue)) {
            ApplyTimelineEvent(p, eventType, stateValue, eventTime);
        }
        ++NextEventIndex;
    }
    return NextEventIndex < eventCount;
}

// First event (or state event) after the requested time.
private function int FindTimelineIndex(float timeStamp, optional bool bStateOnly)
{
    local int low, middle, high, eventIndex;

    if (bStateOnly) {
        high = GhostData.GetStateEventCount();
    } else {
        high = GhostData.GetEventCount();
    }
    while (low < high) {
        middle = low + (high - low)/2;
        eventIndex = middle;
        if (bStateOnly) {
            eventIndex = GhostData.GetStateEventIndex(middle);
        }
        if (GhostData.GetEventTime(eventIndex) <= timeStamp) {
            low = middle + 1;
        } else {
            high = middle;
        }
    }
    return low;
}

private function RestoreTimelineState(BTClient_Ghost p, float timeStamp)
{
    local int stateIndex, stateValue;
    local float eventTime;
    local BTGhostData.EMoveDeltaFrameType eventType;
    local bool bHasPresence, bHasPhysics, bHasHealth, bHasWeapon, bHasVehicle, bHasCamera;

    p.ResetReplayState();
    ClearTimelineState();
    NextFrameIndex = GhostData.FindMoveAtTime(timeStamp);
    NextEventIndex = FindTimelineIndex(timeStamp);

    stateIndex = FindTimelineIndex(timeStamp, true);
    while (stateIndex-- > 0) {
        if (!GhostData.GetEvent(GhostData.GetStateEventIndex(stateIndex), eventTime, eventType, stateValue)) {
            break;
        }
        if (!IsValidTimelinePayload(eventType, stateValue)) {
            continue;
        }
        switch (eventType) {
            case FT_Spawn:
            case FT_Died:
                if (!bHasPresence) {
                    p.bHidden = eventType == FT_Died;
                    bHasPresence = true;
                }
                break;

            case FT_HealthChange:
                if (!bHasHealth) {
                    p.SetReplayHealth(GhostData.Timeline.HealthFrames[stateValue].Health,
                        GhostData.Timeline.HealthFrames[stateValue].Shield, false);
                    bHasHealth = true;
                }
                break;

            case FT_PhysicsChange:
                if (!bHasPhysics) {
                    ApplyTimelineEvent(p, eventType, stateValue);
                    bHasPhysics = true;
                }
                break;

            case FT_SwitchWeapon:
                if (!bHasWeapon) {
                    ApplyTimelineEvent(p, eventType, stateValue);
                    bHasWeapon = true;
                }
                break;

            case FT_EnterVehicle:
            case FT_ExitVehicle:
                if (!bHasVehicle) {
                    ApplyTimelineEvent(p, eventType, stateValue);
                    bHasVehicle = true;
                }
                break;

            case FT_BehindView:
                if (!bHasCamera) {
                    ApplyTimelineEvent(p, eventType, stateValue);
                    bHasCamera = true;
                }
                break;
        }

        // Spawn starts a fresh snapshot of every state channel.
        if (eventType == FT_Spawn || (bHasPresence && bHasPhysics && bHasHealth && bHasWeapon && bHasVehicle && bHasCamera)) {
            break;
        }
    }
    // Applying a crouch transition can move the pawn's collision cylinder.
    bTimelineHasPhysics = bHasPhysics;
    ApplyMove(NextFrameIndex, p, SpawnOffset, false);
    if (p.bHidden) {
        p.Velocity = vect(0,0,0);
        p.SetPhysics(PHYS_None);
    }
}

private function ClearTimelineState()
{
    bTimelineHasPhysics = false;
}

private function bool IsValidTimelinePayload(BTGhostData.EMoveDeltaFrameType eventType, int stateValue)
{
    local int direction;

    switch (eventType) {
        case FT_Spawn:
        case FT_Move:
            return stateValue < GhostData.GetMoveCount();

        case FT_HealthChange:
            return stateValue < GhostData.Timeline.HealthFrames.Length;

        case FT_PhysicsChange:
            return stateValue < 512 && EPhysics(stateValue & 255) <= PHYS_KarmaRagDoll;

        case FT_EnterVehicle:
            return stateValue < GhostData.Timeline.VehicleClasses.Length;

        case FT_SwitchWeapon:
            return stateValue <= GhostData.Timeline.WeaponClasses.Length;

        case FT_Jump:
        case FT_DoubleJump:
            return stateValue < GhostData.Timeline.JumpFrames.Length;

        case FT_Dodge:
            if (stateValue >= GhostData.Timeline.DodgeFrames.Length) {
                return false;
            }
            direction = GhostData.Timeline.DodgeFrames[stateValue].Direction;
            return direction >= 0 && direction <= 255 && EDoubleClickDir(direction) >= DCLICK_Left
                && EDoubleClickDir(direction) <= DCLICK_Back;

        case FT_BehindView:
        case FT_Fire:
            return stateValue <= 1;

        case FT_ExitVehicle:
        case FT_Died:
            return true;
    }
    return false;
}

private function ApplyTimelineEvent(
    BTClient_Ghost p, BTGhostData.EMoveDeltaFrameType eventType, int stateValue, optional float eventTime)
{
    local BTGhostData.EMoveDeltaFrameType nextType;
    local float nextTime;
    local int nextValue;

    switch (eventType) {
        case FT_Spawn:
            p.ResetReplayState();
            ClearTimelineState();
            NextFrameIndex = stateValue;
            // The vehicle snapshot follows a spawn at the same timestamp.
            if (GhostData.GetEvent(NextEventIndex, nextTime, nextType, nextValue)
                && nextTime == GhostData.GetEventTime(NextEventIndex - 1)
                && nextType == FT_EnterVehicle && IsValidTimelinePayload(nextType, nextValue)) {
                p.SetReplayVehicleClass(GhostData.Timeline.VehicleClasses[nextValue]);
            }
            ApplyMove(NextFrameIndex, p, SpawnOffset, false);
            break;

        case FT_Move:
            NextFrameIndex = stateValue;
            ApplyMove(NextFrameIndex, p, SpawnOffset, false);
            break;

        case FT_Died:
            p.bHidden = true;
            p.Health = 0;
            p.SetReplayPose(PHYS_None, false);
            p.Velocity = vect(0,0,0);
            p.SetPhysics(PHYS_None);
            break;

        case FT_HealthChange:
            p.SetReplayHealth(GhostData.Timeline.HealthFrames[stateValue].Health,
                GhostData.Timeline.HealthFrames[stateValue].Shield, true);
            break;

        case FT_PhysicsChange:
            p.SetReplayPose(EPhysics(stateValue & 255), (stateValue & 256) != 0);
            bTimelineHasPhysics = true;
            break;

        case FT_EnterVehicle:
            p.SetReplayVehicleClass(GhostData.Timeline.VehicleClasses[stateValue]);
            break;

        case FT_ExitVehicle:
            p.SetReplayVehicleClass("");
            break;

        case FT_SwitchWeapon:
            if (stateValue == 0) {
                p.ReplayWeaponClass = "";
            } else {
                p.ReplayWeaponClass = GhostData.Timeline.WeaponClasses[stateValue - 1];
            }
            break;

        case FT_BehindView:
            p.bReplayBehindView = stateValue != 0;
            break;

        case FT_Jump:
        case FT_DoubleJump:
            p.SetReplayJump(eventType == FT_DoubleJump, GhostData.Timeline.JumpFrames[stateValue].bEdgeJump);
            break;

        case FT_Dodge:
            p.SetReplayDodge(EDoubleClickDir(GhostData.Timeline.DodgeFrames[stateValue].Direction),
                GhostData.Timeline.DodgeFrames[stateValue].Timing, eventTime);
            break;

        case FT_Fire:
            p.SetReplayFire(byte(stateValue));
            break;
    }
    p.NetUpdateTime = Level.TimeSeconds - 1.0;
}

private function FinishPlayback()
{
    GhostDisabled = true;
    PausePlay();
    OnGhostEndPlay(self);
}

event Timer()
{
	PlayNextFrame();
}

event Destroyed()
{
	super.Destroyed();
    if( Controller != none )
    {
        Controller.Destroy();
    }
    ClearMarkers();
    OnGhostEndPlay = none;

    PausePlay();
}

defaultproperties
{
    GhostControllerClass=class'BTGhostController'
    GhostMarkerClass=class'BTClient_GhostMarker'
}
