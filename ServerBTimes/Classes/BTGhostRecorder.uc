//==============================================================================
// Copyright (C) 2005-2026 Eliot van Uytfanghe. All Rights Reserved.
//==============================================================================
class BTGhostRecorder extends Info
    dependson(BTGhostData);

var string GhostId;
var private Controller Player;
var float RelativeStartTime;
var array<BTGhostData.sMovesDataType> Frames;
var array<Actor.EPhysics> FramePhysics;
var float FramesPerSecond;
// FrameIndex is the next slot to write; FrameCount is the number of valid frames.
var int FrameIndex, FrameCount;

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

    p = Player.Pawn;
    writeIndex = FrameIndex;
    if (p == none && writeIndex == 0) {
        return;
    }

    EnsureFrameBufferCapacity(writeIndex + 1);

    if (p == none) {
        // No health, invisible ghost!
        Frames[writeIndex].H = 0;
        Frames[writeIndex].P = vect(0, 0, 0);
        Frames[writeIndex].V = vect(0, 0, 0);
        Frames[writeIndex].A = vect(0, 0, 0);
        Frames[writeIndex].R.Y = 0;
        Frames[writeIndex].R.P = 0;
        FramePhysics[writeIndex] = PHYS_None;
    } else {
        Frames[writeIndex].H = p.Health;
        Frames[writeIndex].P = p.Location;
        Frames[writeIndex].V = p.Velocity;
        Frames[writeIndex].A = p.Acceleration;
        Frames[writeIndex].R = MiniRot(Player.Rotation);
        FramePhysics[writeIndex] = p.Physics;
    }

    ++FrameIndex;
    FrameCount = FrameIndex;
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
    if (FramePhysics.Length < bufferLength) {
        FramePhysics.Length = bufferLength;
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

// Converts a rotator struct to a small compressed rotator struct
// Converted back to a normal rotator struct when ghost is being loaded
static final function BTGhostData.sTinyRot MiniRot( Rotator MR )
{
    local BTGhostData.sTinyRot TR;

    MR.Yaw /= 1024;
    MR.Pitch /= 1024;

    while( MR.Yaw > 64 )
        MR.Yaw -= 64;

    while( MR.Yaw < 0 )
        MR.Yaw += 64;

    while( MR.Pitch > 64 )
        MR.Pitch -= 64;

    while( MR.Pitch < 0 )
        MR.Pitch += 64;

    TR.Y = MR.Yaw;
    TR.P = MR.Pitch;
    return TR;
}
