class BTGhostSaver extends Info
    dependson(BTGhostData);

struct sGhostInfo
{
    var BTGhostRecorder Recorder;
    var BTGhostData Data, StagedData;
    var int PlayerIndex, MapIndex;
    var string MapName, GhostId;
    var float RecordTime;
    var int SavedMovesCount, SaveAttempts;
    var float RetryAt;
    var bool bPrepared;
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
    out array<BTGhostData.sMovesDataType> frames,
    out array<Actor.EPhysics> framePhysics,
    float fps,
    optional int frameCount)
{
    local BTGhostRecorder recorder;

    recorder = FindPlayerRecorder(player);
    if (recorder == none) {
        recorder = Spawn(class'BTGhostRecorder', player);
        if (recorder == none) {
            return;
        }
        recorder.GhostId = player.GetPlayerIDHash();
        Recorders[Recorders.Length] = recorder;
    }
    recorder.Frames = frames;
    recorder.FramePhysics = framePhysics;
    if (frameCount > 0) {
        recorder.Frames.Length = Min(frameCount, recorder.Frames.Length);
    }
    recorder.FramePhysics.Length = Min(recorder.FramePhysics.Length, recorder.Frames.Length);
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
        recorder.Frames.Length = Clamp(frameCount, 0, recorder.Frames.Length);
        recorder.FramePhysics.Length = Min(recorder.FramePhysics.Length, recorder.Frames.Length);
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
    Recorders[j].GhostId = other.GetPlayerIdHash();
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

    ghostInfo.GhostId = BT.PDat.Player[playerIndex].PLID;
    ghostInfo.MapName = BT.RDat.Rec[mapIndex].TMN;
    if (ghostInfo.GhostId == "" || recorder.Frames.Length == 0 || recorder.FramesPerSecond <= 0.0) {
        Warn("No usable ghost recording for" @ ghostInfo.MapName);
        recorder.Destroy();
        return false;
    }

    data = Manager.GetGhostData(ghostInfo.MapName, ghostInfo.GhostId, true);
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
    if (frameIndex < recorder.Frames.Length) {
        staging = SaveQueue[0].StagedData;
        if (staging == none) {
            // Keep the package's current recording intact until the new frames are complete.
            staging = new(self) class'BTGhostData';
            staging.MO.Length = recorder.Frames.Length;
            staging.FramePhysics.Length = recorder.Frames.Length;
            SaveQueue[0].StagedData = staging;
        }

        staging.MO[frameIndex] = recorder.Frames[frameIndex];
        if (frameIndex < recorder.FramePhysics.Length) {
            staging.FramePhysics[frameIndex] = recorder.FramePhysics[frameIndex];
        }
        ++SaveQueue[0].SavedMovesCount;
        return;
    }
    if (SaveQueue[0].SavedMovesCount == recorder.Frames.Length) {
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
                data.MO = recorder.Frames;
                data.FramePhysics = recorder.FramePhysics;
                data.FramePhysics.Length = recorder.Frames.Length;
            } else {
                data.MO = staging.MO;
                data.FramePhysics = staging.FramePhysics;
            }
            data.UsedGhostFPS = recorder.FramesPerSecond;
            data.RelativeStartTime = recorder.RelativeStartTime;
            data.PLID = SaveQueue[0].GhostId;
            SaveQueue[0].bPrepared = true;
        }

        if (!Manager.SaveCompletedGhost(SaveQueue[0], mapIndex, recordIndex, bLeavingMap)
            && !bCopyAllFrames && ++SaveQueue[0].SaveAttempts < 3) {
            SaveQueue[0].RetryAt = Level.TimeSeconds + 1.0;
            return;
        }
    }

    if (staging != none) {
        staging.MO.Length = 0;
        staging.FramePhysics.Length = 0;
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
