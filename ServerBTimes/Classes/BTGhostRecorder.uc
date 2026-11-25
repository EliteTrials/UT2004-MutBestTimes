//==============================================================================
// Copyright (C) 2005-2026 Eliot van Uytfanghe. All Rights Reserved.
//==============================================================================
class BTGhostRecorder extends Info
    dependson(BTGhostData);

var private Controller Player;
var float RelativeStartTime;
var array<BTGhostData.sGhostMoveDataType> Frames;
var array<Vector> VelocityFrames, AccelerationFrames;
var array<Rotator> RotationFrames;
var BTGhostData.sGhostMoveDataType DeltaMove;
var bool bHasDeltaMove;
var float FramesPerSecond;
// FrameIndex is the next slot to write; FrameCount is the number of valid frames.
var int FrameIndex, FrameCount;
var int VelocityFrameCount, AccelerationFrameCount, RotationFrameCount;

const FrameBufferGrowth = 256;

event PreBeginPlay()
{
    Player = Controller(Owner);
}

final function StartGhostCapturing( float fps )
{
    // Cleanup any previously captured moves.
    FrameIndex = 0;
    FrameCount = 0;
    VelocityFrameCount = 0;
    AccelerationFrameCount = 0;
    RotationFrameCount = 0;
    bHasDeltaMove = false;
    FramesPerSecond = fps;
    SetTimer( 1.0f/FramesPerSecond, true );
    Timer();
}

final function StopGhostCapturing()
{
    SetTimer( 0.0, false );
    FrameCount = FrameIndex;
}

final function ResumeGhostCapturing(float fps)
{
    FramesPerSecond = fps;
    if (FramesPerSecond > 0.0) {
        SetTimer(1.0/FramesPerSecond, true);
    }
}

protected final function CaptureGhostFrame()
{
    local int writeIndex;
    local Pawn p;
    local BTGhostData.sGhostFrameDataType frame;

    p = Player.Pawn;
    writeIndex = FrameIndex;
    if (p == none && writeIndex == 0) {
        return;
    }

    EnsureFrameBufferCapacity(writeIndex + 1);

    if (p == none) {
        // No health, invisible ghost!
        frame.H = 0;
        frame.P = vect(0, 0, 0);
        frame.V = vect(0, 0, 0);
        frame.A = vect(0, 0, 0);
        frame.R.Yaw = 0;
        frame.R.Pitch = 0;
        frame.R.Roll = 0;
    } else {
        frame.H = p.Health;
        frame.P = p.Location;
        frame.V = p.Velocity;
        frame.A = p.Acceleration;
        frame.R = Player.Rotation;
    }

    class'BTGhostData'.static.AppendCompressedMove(
        Frames,
        VelocityFrames,
        AccelerationFrames,
        RotationFrames,
        writeIndex,
        VelocityFrameCount,
        AccelerationFrameCount,
        RotationFrameCount,
        frame
    );
    ++FrameIndex;
    FrameCount = FrameIndex;
}

final function bool CaptureDeltaMove()
{
    local int lastFrameIndex;

    if (Player == none || Player.Pawn == none || FrameCount <= 0) {
        return false;
    }

    lastFrameIndex = FrameCount;
    CaptureGhostFrame();
    DeltaMove = Frames[lastFrameIndex];
    FrameIndex = lastFrameIndex;
    FrameCount = lastFrameIndex;
    bHasDeltaMove = true;
    return true;
}

final function EnsureFrameBufferCapacity(int requiredFrameCount)
{
    local int bufferLength;

    if (requiredFrameCount <= 0) {
        return;
    }

    bufferLength = ((requiredFrameCount + FrameBufferGrowth - 1) / FrameBufferGrowth) * FrameBufferGrowth;
    if (Frames.Length < bufferLength) {
        Frames.Length = bufferLength;
    }
}

final function EnsureChannelBufferCapacity(int velocityCount, int accelerationCount, int rotationCount)
{
    local int bufferLength;

    bufferLength = ((velocityCount + FrameBufferGrowth - 1) / FrameBufferGrowth) * FrameBufferGrowth;
    if (VelocityFrames.Length < bufferLength) {
        VelocityFrames.Length = bufferLength;
    }
    bufferLength = ((accelerationCount + FrameBufferGrowth - 1) / FrameBufferGrowth) * FrameBufferGrowth;
    if (AccelerationFrames.Length < bufferLength) {
        AccelerationFrames.Length = bufferLength;
    }
    bufferLength = ((rotationCount + FrameBufferGrowth - 1) / FrameBufferGrowth) * FrameBufferGrowth;
    if (RotationFrames.Length < bufferLength) {
        RotationFrames.Length = bufferLength;
    }
}

// Save the current movement of ImitatedPlayer every Timer event
event Timer()
{
    // Clean ourself if the player is no longer valid
    if( Player == none )
    {
        Destroy();
        return;
    }
    CaptureGhostFrame();
}
