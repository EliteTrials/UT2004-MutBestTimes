// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGhostPlayback extends Info;

var const class<BTClient_GhostMarker> GhostMarkerClass;
var const class<BTGhostController> GhostControllerClass;

/** The active player that controls this ghost's playback (GhostFollow). */
var PlayerController    CustomController;
var BTGhostController   Controller;
var string              GhostName;
var string              GhostChar;
var int                 GhostPlayerId;
var BTGhostData         GhostData;
var bool                GhostDisabled;
var bool                bPersonalBest, bWatchReplay, bControlsWatchView;
var string              GhostPackageName, GhostMapName;
var int                 GhostMapIndex;

var private MutBestTimes BT;
var private BTClient_LevelReplication MyLevel;
var private int NextFrameIndex;
var private vector SpawnOffset;
var private bool bOwnsMarkers, bSkipStartDelay;

delegate OnGhostEndPlay( BTGhostPlayback playback );

event PreBeginPlay()
{
	BT = MutBestTimes(Owner);
}

final function InstallMarkers( optional bool replaceOld )
{
    local BTGhostPlayback playback;
    local BTClient_LevelReplication ghostLevel;
    local BTClient_GhostMarker marker;
    local float fps;

    if( !BT.bAddGhostTimerPaths || !BT.bSoloMap )
        return;

    ghostLevel = BT.GetObjectiveLevelByFullName( GhostMapName );
    if( ghostLevel != none )
    {
        fps = PlayFPS();
        ghostLevel.PrimaryGhostNumMoves = float(GhostData.MO.Length) + (ghostLevel.TopTime - fps*float(GhostData.MO.Length))/fps;
    }

    if( replaceOld )
    {
        // Cleanup any marker of this ghost's level, even if they belong to another ghost.
        foreach DynamicActors( class'BTClient_GhostMarker', marker )
        {
            playback = BTGhostPlayback(marker.Owner);
            if( playback.GhostMapName == GhostMapName )
            {
                marker.Destroy();
            }
        }
    }
    AddMarkers();
}

const MinimumRequiredGhostFrames = 10;
const MaximumGhostFrames = 4000;
const MinimumFrameDistance = 512;

private function AddMarkers()
{
    local int i;
    local BTClient_GhostMarker marker;

    // Log( "Adding frame markers for ghost" @ GhostName @ GhostMapName );
    if( GhostData.MO.Length > MinimumRequiredGhostFrames &&
        GhostData.MO.Length <= MaximumGhostFrames )
    {
        ResolveSpawnOffset();
        for( i = 0; i < GhostData.MO.Length; ++ i )
        {
            if( (marker == none && VSize( GhostData.MO[0].P - GhostData.MO[i].P ) >= MinimumFrameDistance)
                || (marker != none && VSize( marker.Location - SpawnOffset - GhostData.MO[i].P ) >= MinimumFrameDistance) )
            {
                marker = Spawn( GhostMarkerClass, self,, GhostData.MO[i].P + SpawnOffset, GhostData.TinyRotToRot(GhostData.MO[i].R) );
                marker.MoveIndex = i;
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

    if( MyLevel != none )
    {
        MyLevel.PrimaryGhostNumMoves = 0;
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

    Controller = Spawn( GhostControllerClass );
    if (Controller.PlayerReplicationInfo == none) {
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
    local int i, nearestFrame, lastFrame, step, low, high;
    local float candidateDistance;
    local vector delta;

    distance = float(MaxInt);
    nearestFrame = -1;

    if (GhostData == none || GhostData.MO.Length == 0) {
        return nearestFrame;
    }

    ResolveSpawnOffset();

    if (bOwnsMarkers) {
        foreach DynamicActors(class'BTClient_GhostMarker', marker) {
            if( marker.Owner != self )
                continue;

            i = marker.MoveIndex;
            if (marker.bDeleteMe || i < 0 || i >= GhostData.MO.Length || GhostData.MO[i].H <= 0) {
                continue;
            }

            delta = marker.Location - location;
            candidateDistance = delta Dot delta;
            if (nearestFrame < 0 || candidateDistance < distance) {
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
    lastFrame = GhostData.MO.Length - 1;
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

    if (GhostData.MO[i].H <= 0) {
        return;
    }

    delta = GhostData.MO[i].P + SpawnOffset - location;
    candidateDistance = delta Dot delta;
    if (nearestFrame < 0 || candidateDistance < distance) {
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
    if (frameIndex < GhostData.FramePhysics.Length) {
        switch (GhostData.FramePhysics[frameIndex]) {
            case PHYS_Walking: return PHYS_Walking;
            case PHYS_Falling: return PHYS_Falling;
            case PHYS_Swimming: return PHYS_Swimming;
            case PHYS_Flying: return PHYS_Flying;
            case PHYS_Spider: return PHYS_Spider;
            case PHYS_Ladder: return PHYS_Ladder;
        }
    }

    if (Abs(GhostData.MO[frameIndex].V.Z) > 1.0 || Abs(GhostData.MO[frameIndex].A.Z) > 1.0) {
        return PHYS_Falling;
    }

    return PHYS_Walking;
}

/* FIXME:
    initializing replication for: Swaghettis
    BTGhostPlayback RTR-Trials-Of-Korriban-V2E.BTGhostPlayback (Function ServerBTimes.BTGhostPlayback.PlayFPS:0000) Infinite script recursion (250 calls) detected
    Executing UObject::StaticShutdownAfterError
    BTGhostPlayback RTR-Trials-Of-Korriban-V2E.BTGhostPlayback (Function ServerBTimes.BTGhostPlayback.PlayFPS:0000) Infinite script recursion (250 calls) detected
*/
private function float PlayFPS()
{
    return 1f/GhostData.UsedGhostFPS;
}

private function UpdateReplayRecord(BTClient_Ghost ghost)
{
    local int recordIndex;
    local float recordTime, averageTime;

    if (ghost == none || GhostPlayerId <= 0 || GhostPlayerId > BT.PDat.Player.Length) {
        return;
    }

    ghost.ReplayPlayerName = BT.PDat.Player[GhostPlayerId - 1].PLName;
    ghost.ReplayCountryCode = BT.PDat.Player[GhostPlayerId - 1].IpCountry;
    ghost.ReplayMapIndex = GhostMapIndex;
    ghost.ReplayPlayerId = GhostPlayerId;

    // Search again as the index may have shifted.
    recordIndex = BT.RDat.FindRecordSlot(GhostMapIndex, GhostPlayerId);
    if (recordIndex != -1) {
        recordTime = BT.RDat.Rec[GhostMapIndex].PSRL[recordIndex].SRT;
        if (ghost.ReplayRank != recordIndex + 1 || ghost.ReplayRecordTime != recordTime) {
            if (recordIndex >= 5) {
                averageTime = BT.GetAverageRecordTime(GhostMapIndex);
            }
            ghost.ReplayMedal = class'BTMedals'.static.GetRecordMedal(recordIndex + 1, recordTime, averageTime);
        }
        ghost.ReplayRank = recordIndex + 1;
        ghost.ReplayRecordTime = recordTime;
    } else {
        ghost.ReplayRank = 0;
        ghost.ReplayRecordTime = 0.0;
        ghost.ReplayMedal = 0;
    }
    ghost.NetUpdateTime = Level.TimeSeconds - 1.0;
}

final function RefreshSpectatorRecord(optional BTGhostData newRecording)
{
    local BTClient_ClientReplication CRI;
    local int recordIndex, playerIndex;

    if (newRecording != none) {
        GhostData = newRecording;
        ResolveSpawnOffset();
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
    if (GhostData == none || GhostData.MO.Length == 0 || GhostData.UsedGhostFPS <= 0) {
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
}

final function RestartPlay(optional int frameIndex, optional bool bSeek)
{
    if (GhostData == none || GhostData.MO.Length == 0) {
        return;
    }

    NextFrameIndex = Clamp(frameIndex, 0, GhostData.MO.Length - 1);
    bSkipStartDelay = bSeek;
    GhostDisabled = false;
    StartPlay();
}

private function bool IsDisabled()
{
    return GhostData == none || GhostDisabled || (BT.RDat != none && BT.RDat.Rec[BT.UsedSlot].TMGhostDisabled);
}

private function PlayNextFrame()
{
    local Pawn p;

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

    if (NextFrameIndex >= GhostData.MO.Length) {
        FinishPlayback();
        return;
    }

    if (Controller == none) {
        return;
    }

    p = Controller.Pawn;
    if( p == none )
    {
        if( Controller == none )
        {
            Warn( "Creating unexpectedly new ghost controller!!" );
            CreateGhostController();
            if( Controller.bDeleteMe )
                return;
        }

        p = Controller.CreateGhostPawn(GhostData, NextFrameIndex, SpawnOffset);
        if( p == none )
        {
            // Perhaps we tried to spawn the ghost in an invalid location.
            ++ NextFrameIndex;
            return;
        }

        UpdateReplayRecord(BTClient_Ghost(p));

        // Summoned ghost?
        if (CustomController != none) {
            BTClient_Ghost(p).ReplayRequester = CustomController.PlayerReplicationInfo;
            BTClient_Ghost(p).bPersonalBest = bPersonalBest;
            BTClient_Ghost(p).bWatchReplay = bWatchReplay;

            // p.bOnlyRelevantToOwner = true;
            // p.SetOwner( CustomController );
            // Blocks the ghost from being spectated.
            Controller.PlayerReplicationInfo.bOnlySpectator = true;
        }
    }

    // Undo any external collision enables.
    if( p.bCollideActors )
    {
        p.SetCollision( false, false, false );
    }

    if( !GhostData.PerformNextMove(NextFrameIndex, BTClient_Ghost(p), SpawnOffset) )
    {
        p.Velocity = vect( 0, 0, 0 );
        // Give the final watched frame one interval before returning the camera.
        if (!bWatchReplay) {
            FinishPlayback();
        }
    }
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
