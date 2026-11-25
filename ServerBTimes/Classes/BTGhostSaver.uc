//==============================================================================
// Copyright (C) 2005-2026 Eliot van Uytfanghe. All Rights Reserved.
//==============================================================================
class BTGhostSaver extends Info
    dependson(BTGhostData);

struct sGhostInfo
{
    var BTGhostRecorder Recorder;
    var BTGhostData Data, StagedData;
    var int PlayerIndex, MapIndex;
    var int RecordDate;
    var string MapName, PlayerGuid;
    var float RecordTime;
    var int SavedMovesCount, SavedVelocityCount, SavedAccelerationCount, SavedRotationCount;
    var int SaveAttempts;
    var float RetryAt;
    var bool bPrepared, bHasDeltaMove;
};

var private array<sGhostInfo> SaveQueue;

var private MutBestTimes BT;
var array<BTGhostRecorder> Recorders;
var BTGhostManager Manager;

event PreBeginPlay()
{
    BT = MutBestTimes(Owner);
    Disable( 'Tick' );
}

final function BTGhostRecorder FindPlayerRecorder(Controller player)
{
    local int i;

    if (player != none) {
        for (i = 0; i < Recorders.Length; ++i) {
            if (Recorders[i] != none && Recorders[i].Owner == player) {
                return Recorders[i];
            }
        }
    }

    return none;
}

final function BTGhostRecorder TakePlayerRecorder(Controller player)
{
    local int i;
    local BTGhostRecorder recorder;

    for (i = 0; i < Recorders.Length; ++i) {
        if (Recorders[i] != none && Recorders[i].Owner == player) {
            recorder = Recorders[i];
            Recorders.Remove(i, 1);
            recorder.StopGhostCapturing();
            return recorder;
        }
    }

    return none;
}

final function ResumePlayerRecording(
    PlayerController player,
    out array<BTGhostData.sGhostMoveDataType> frames,
    out array<Vector> velocityFrames,
    out array<Vector> accelerationFrames,
    out array<Rotator> rotationFrames,
    float fps,
    int frameCount)
{
    local BTGhostRecorder recorder;
    local int i, usedFrameCount, velocityCount, accelerationCount, rotationCount;

    recorder = FindPlayerRecorder(player);
    if (recorder == none) {
        recorder = Spawn(class'BTGhostRecorder', player);
        if (recorder == none) {
            return;
        }
        Recorders[Recorders.Length] = recorder;
    }
    usedFrameCount = Clamp(frameCount, 0, frames.Length);
    velocityCount = class'BTGhostData'.static.GetVelocityFrameCount(frames, usedFrameCount);
    accelerationCount = class'BTGhostData'.static.GetAccelerationFrameCount(frames, usedFrameCount);
    rotationCount = class'BTGhostData'.static.GetRotationFrameCount(frames, usedFrameCount);
    recorder.EnsureFrameBufferCapacity(usedFrameCount);
    recorder.EnsureChannelBufferCapacity(velocityCount, accelerationCount, rotationCount);
    for (i = 0; i < usedFrameCount; ++i) {
        recorder.Frames[i] = frames[i];
    }
    for (i = 0; i < velocityCount; ++i) {
        recorder.VelocityFrames[i] = velocityFrames[i];
    }
    for (i = 0; i < accelerationCount; ++i) {
        recorder.AccelerationFrames[i] = accelerationFrames[i];
    }
    for (i = 0; i < rotationCount; ++i) {
        recorder.RotationFrames[i] = rotationFrames[i];
    }
    recorder.FrameIndex = usedFrameCount;
    recorder.FrameCount = usedFrameCount;
    recorder.VelocityFrameCount = velocityCount;
    recorder.AccelerationFrameCount = accelerationCount;
    recorder.RotationFrameCount = rotationCount;
    if (fps <= 0.0) {
        fps = BT.GhostPlaybackFPS;
    }
    recorder.ResumeGhostCapturing(fps);
}

final function RewindPlayerRecording(PlayerController player, int frameCount)
{
    local BTGhostRecorder recorder;

    recorder = FindPlayerRecorder(player);
    if (recorder != none) {
        recorder.FrameCount = Clamp(frameCount, 0, recorder.FrameCount);
        recorder.FrameIndex = recorder.FrameCount;
        recorder.VelocityFrameCount = class'BTGhostData'.static.GetVelocityFrameCount(recorder.Frames, recorder.FrameCount);
        recorder.AccelerationFrameCount = class'BTGhostData'.static.GetAccelerationFrameCount(recorder.Frames, recorder.FrameCount);
        recorder.RotationFrameCount = class'BTGhostData'.static.GetRotationFrameCount(recorder.Frames, recorder.FrameCount);
    }
}

final function RecordPlayer( PlayerController other )
{
    local int i, j;

    // Leaving player?
    if( other.Player == none )
    	return;

    // Check if this player is being recorded already?
    j = Recorders.Length;
    for( i = 0; i < j; ++ i )
    {
    	if( Recorders[i] == none )
    	{
    		Recorders.Remove( i --, 1 );
    		-- j;
    		continue;
    	}
        if( Recorders[i].Owner == other && BT.bSoloMap )
        {
        	// Restart
            Recorders[i].StartGhostCapturing( BT.GhostPlaybackFPS );
            return;
        }
    }

    Recorders.Length = j + 1;
    Recorders[j] = Spawn( Class'BTGhostRecorder', other );
    if( !BT.bSoloMap )
    {
        Recorders[j].RelativeStartTime = Level.TimeSeconds - BT.MRI.MatchStartTime;
    }
    Recorders[j].StartGhostCapturing( BT.GhostPlaybackFPS );
}

final function EndRecording()
{
	local int i;

    for( i = 0; i < Recorders.Length; ++ i )
    {
        if( Recorders[i] != none )
            Recorders[i].Destroy();
    }
    Recorders.Length = 0;
}

final function bool QueueGhost(PlayerController player, int playerIndex, int mapIndex, float recordTime)
{
    local BTGhostRecorder recorder;
    local BTGhostData data;
    local sGhostInfo ghostInfo;
    local int index;

    recorder = TakePlayerRecorder(player);
    if (recorder == none) {
        Warn("Tried to save a player's ghost with no recorder!");
        return false;
    }
    ghostInfo.bHasDeltaMove = recorder.CaptureDeltaMove();

    ghostInfo.PlayerGuid = BT.PDat.Player[playerIndex].PLID;
    ghostInfo.MapName = BT.RDat.Rec[mapIndex].TMN;
    if (ghostInfo.PlayerGuid == "" || recorder.FrameCount == 0 || recorder.FramesPerSecond <= 0.0) {
        Warn("No usable ghost recording for" @ ghostInfo.MapName);
        recorder.Destroy();
        return false;
    }

    data = Manager.GetGhostData(ghostInfo.MapName, ghostInfo.PlayerGuid, true, playerIndex + 1, mapIndex + 1);
    if (data == none) {
        Warn("Could not create ghost data for" @ ghostInfo.MapName);
        recorder.Destroy();
        return false;
    }

    // A disconnect or a new run does not invalidate a finished recording in the queue.
    recorder.SetOwner(self);
    ghostInfo.Recorder = recorder;
    ghostInfo.Data = data;
    ghostInfo.PlayerIndex = playerIndex;
    ghostInfo.MapIndex = mapIndex;
    ghostInfo.RecordDate = class'MutBestTimes'.static.DateToUnixTimestamp(Level.Year, Level.Month, Level.Day);
    ghostInfo.RecordTime = recordTime;
    index = SaveQueue.Length;
    SaveQueue.Length = index + 1;
    SaveQueue[index] = ghostInfo;

    if (Level.Game.VotingHandler != none) {
        Level.Game.VotingHandler.SetTimer(0.0, false);
    }
    Enable('Tick');
    BT.FullLog("Started saving ghost for" @ ghostInfo.MapName);
    return true;
}

event Tick(float deltaTime)
{
    local BTGhostData staging;
    local BTGhostRecorder recorder;
    local int frameIndex;

    if (SaveQueue.Length == 0) {
        Disable('Tick');
        return;
    }
    if (SaveQueue[0].RetryAt > Level.TimeSeconds) {
        return;
    }

    recorder = SaveQueue[0].Recorder;
    frameIndex = SaveQueue[0].SavedMovesCount;
    if (frameIndex < recorder.FrameCount) {
        staging = SaveQueue[0].StagedData;
        if (staging == none) {
            // Keep the package's current recording intact until the new frames are complete.
            staging = new(self) class'BTGhostData';
            staging.Moves.Length = recorder.FrameCount;
            staging.VelocityFrames.Length = recorder.VelocityFrameCount;
            staging.AccelerationFrames.Length = recorder.AccelerationFrameCount;
            staging.RotationFrames.Length = recorder.RotationFrameCount;
            SaveQueue[0].StagedData = staging;
        }

        staging.Moves[frameIndex] = recorder.Frames[frameIndex];
        if (recorder.Frames[frameIndex].ChannelIndices.Pitch == SaveQueue[0].SavedVelocityCount) {
            staging.VelocityFrames[SaveQueue[0].SavedVelocityCount] = recorder.VelocityFrames[SaveQueue[0].SavedVelocityCount];
            ++SaveQueue[0].SavedVelocityCount;
        }
        if (recorder.Frames[frameIndex].ChannelIndices.Yaw == SaveQueue[0].SavedAccelerationCount) {
            staging.AccelerationFrames[SaveQueue[0].SavedAccelerationCount] = recorder.AccelerationFrames[SaveQueue[0].SavedAccelerationCount];
            ++SaveQueue[0].SavedAccelerationCount;
        }
        if (recorder.Frames[frameIndex].ChannelIndices.Roll == SaveQueue[0].SavedRotationCount) {
            staging.RotationFrames[SaveQueue[0].SavedRotationCount] = recorder.RotationFrames[SaveQueue[0].SavedRotationCount];
            ++SaveQueue[0].SavedRotationCount;
        }
        ++SaveQueue[0].SavedMovesCount;
        return;
    }
    if (SaveQueue[0].SavedMovesCount == recorder.FrameCount) {
        FinishNextGhost();
        FinishQueue(false);
    }
}

final function FlushSaveQueue(optional bool bLeavingMap)
{
    if (SaveQueue.Length == 0) {
        return;
    }

    while (SaveQueue.Length > 0) {
        FinishNextGhost(true, bLeavingMap);
    }
    FinishQueue(bLeavingMap);
}

private function FinishNextGhost(optional bool bCopyAllFrames, optional bool bLeavingMap)
{
    local BTGhostData data, staging;
    local BTGhostRecorder recorder;
    local int mapIndex, recordIndex;

    data = SaveQueue[0].Data;
    staging = SaveQueue[0].StagedData;
    recorder = SaveQueue[0].Recorder;

    recordIndex = Manager.FindCurrentGhostRecord(SaveQueue[0], mapIndex);
    if (recordIndex >= 0) {
        if (!SaveQueue[0].bPrepared) {
            // Use native array copies when there are no more ticks before travel.
            if (bCopyAllFrames) {
                data.Moves = recorder.Frames;
                data.Moves.Length = recorder.FrameCount;
                data.VelocityFrames = recorder.VelocityFrames;
                data.VelocityFrames.Length = recorder.VelocityFrameCount;
                data.AccelerationFrames = recorder.AccelerationFrames;
                data.AccelerationFrames.Length = recorder.AccelerationFrameCount;
                data.RotationFrames = recorder.RotationFrames;
                data.RotationFrames.Length = recorder.RotationFrameCount;
            } else {
                data.Moves = staging.Moves;
                if (SaveQueue[0].bHasDeltaMove) {
                    if (recorder.DeltaMove.ChannelIndices.Pitch == SaveQueue[0].SavedVelocityCount) {
                        staging.VelocityFrames[SaveQueue[0].SavedVelocityCount] = recorder.VelocityFrames[SaveQueue[0].SavedVelocityCount];
                        ++SaveQueue[0].SavedVelocityCount;
                    }
                    if (recorder.DeltaMove.ChannelIndices.Yaw == SaveQueue[0].SavedAccelerationCount) {
                        staging.AccelerationFrames[SaveQueue[0].SavedAccelerationCount] = recorder.AccelerationFrames[SaveQueue[0].SavedAccelerationCount];
                        ++SaveQueue[0].SavedAccelerationCount;
                    }
                    if (recorder.DeltaMove.ChannelIndices.Roll == SaveQueue[0].SavedRotationCount) {
                        staging.RotationFrames[SaveQueue[0].SavedRotationCount] = recorder.RotationFrames[SaveQueue[0].SavedRotationCount];
                        ++SaveQueue[0].SavedRotationCount;
                    }
                }
                data.VelocityFrames = staging.VelocityFrames;
                data.VelocityFrames.Length = SaveQueue[0].SavedVelocityCount;
                data.AccelerationFrames = staging.AccelerationFrames;
                data.AccelerationFrames.Length = SaveQueue[0].SavedAccelerationCount;
                data.RotationFrames = staging.RotationFrames;
                data.RotationFrames.Length = SaveQueue[0].SavedRotationCount;
            }
            data.MO.Length = 0;
            data.Init();
            data.UsedGhostFPS = recorder.FramesPerSecond;
            data.RelativeStartTime = recorder.RelativeStartTime;
            data.PlayerRecordTime = SaveQueue[0].RecordTime;
            data.PLID = SaveQueue[0].PlayerGuid;
            if (data.GhostId == "" || data.GhostId ~= SaveQueue[0].PlayerGuid) {
                data.GhostId = class'BTGhostData'.static.MakeCurrentGhostId(
                    SaveQueue[0].MapName,
                    SaveQueue[0].PlayerGuid
                );
            }
            data.PlayerId = SaveQueue[0].PlayerIndex + 1;
            data.MapId = mapIndex + 1;
            data.MapName = SaveQueue[0].MapName;
            data.RecordId = recordIndex + 1;
            data.RecordDate = SaveQueue[0].RecordDate;
            data.DeltaMove = recorder.DeltaMove;
            data.bHasDeltaMove = SaveQueue[0].bHasDeltaMove;
            SaveQueue[0].bPrepared = true;
        }

        if (!Manager.SaveCompletedGhost(SaveQueue[0], mapIndex, recordIndex, bLeavingMap)
            && !bCopyAllFrames && ++SaveQueue[0].SaveAttempts < 3) {
            SaveQueue[0].RetryAt = Level.TimeSeconds + 1.0;
            return;
        }
    }

    if (staging != none) {
        staging.Moves.Length = 0;
        staging.VelocityFrames.Length = 0;
        staging.AccelerationFrames.Length = 0;
        staging.RotationFrames.Length = 0;
    }
    recorder.Destroy();
    SaveQueue.Remove(0, 1);
}

private function FinishQueue(bool bLeavingMap)
{
    if (SaveQueue.Length > 0) {
        return;
    }

    Disable('Tick');
    if (!bLeavingMap && xVotingHandler(Level.Game.VotingHandler) != none
        && xVotingHandler(Level.Game.VotingHandler).ScoreBoardTime > 0) {
        Level.Game.VotingHandler.SetTimer(1.0, true);
    }
}
