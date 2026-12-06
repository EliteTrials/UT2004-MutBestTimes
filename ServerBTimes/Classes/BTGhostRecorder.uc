//==============================================================================
// Copyright (C) 2005-2026 Eliot van Uytfanghe. All Rights Reserved.
//==============================================================================
class BTGhostRecorder extends Info
    dependson(BTGhostData);

var private PlayerController Player;
var BTGhostData Timeline;
var float RelativeStartTime;
var array<BTGhostData.sGhostMoveDataType> Frames;
var array<Vector> VelocityFrames, AccelerationFrames;
var array<Rotator> RotationFrames;
var float FramesPerSecond;
// FrameIndex is the next slot to write; FrameCount is the number of valid frames.
var int FrameIndex, FrameCount;
var int VelocityFrameCount, AccelerationFrameCount, RotationFrameCount;

var private Pawn PreviousBody, PreviousDriver;
var private Vehicle PreviousVehicle;
var private Weapon PreviousWeapon;
var private WeaponAttachment PreviousAttachment;
var private float PreviousFireDeadline[2];
var private float RecordingStartedAt, LastMoveAt;
var private float PreviousShield, PreviousVerticalVelocity;
var private float GroundedAt, FlightAt, DodgeReadyAt;
var private int PreviousHealth, PreviousPhysicsState, PreviousMultiJumps;
var private byte PreviousFlashCount;
var private Actor.EPhysics PreviousPhysics;
var private Actor.EDoubleClickDir PreviousDodgeDirection, PreviousInputDodge;
var private bool bTrackingPawn, bTrackingVehicle, bPreviousBehindView, bFlightHasLaunch, bDodgeInFlight;

const FrameBufferGrowth = 256;
const MinimumJumpImpulse = 60.0;

event PreBeginPlay()
{
    Player = PlayerController(Owner);
    Timeline = new(self) class'BTGhostData';
    Timeline.Init();
    Disable('Tick');
}

final function StartGhostCapturing(float fps, optional float startedAt)
{
    // Cleanup any previously captured moves.
    FrameIndex = 0;
    FrameCount = 0;
    VelocityFrameCount = 0;
    AccelerationFrameCount = 0;
    RotationFrameCount = 0;
    Timeline.ResetTimeline();
    ResetSampling(0.0);
    if (startedAt > 0.0) {
        RecordingStartedAt = startedAt;
    }
    ResumeGhostCapturing(fps);
    if (FramesPerSecond > 0.0) {
        Timer();
    }
}

final function StopGhostCapturing()
{
    SetTimer( 0.0, false );
    Disable('Tick');
    FrameCount = FrameIndex;
}

final function ResumeGhostCapturing(float fps)
{
    FramesPerSecond = fps;
    if (FramesPerSecond > 0.0) {
        SetTimer(1.0/FramesPerSecond, true);
        Enable('Tick');
    }
}

final function ResumeTimeline(out BTGhostData.sGhostTimelineData source, int frameCount, optional float elapsedTime)
{
    Timeline.RestoreTimeline(source, frameCount, FramesPerSecond);
    ResetSampling(FMax(elapsedTime, Timeline.GetLastEventTime()));
}

final function RewindTimeline(int frameCount, optional float elapsedTime)
{
    Timeline.TrimTimeline(frameCount);
    ResetSampling(FMax(elapsedTime, Timeline.GetLastEventTime()));
}

private function ResetSampling(float elapsedTime)
{
    RecordingStartedAt = Level.TimeSeconds - elapsedTime;
    LastMoveAt = -1.0;
    bTrackingPawn = false;
    bTrackingVehicle = false;
    PreviousBody = none;
    PreviousDriver = none;
    PreviousVehicle = none;
    PreviousWeapon = none;
    PreviousAttachment = none;
}

private function CaptureAt(float timeStamp, bool bSampleMove, optional bool bFinal)
{
    local Pawn body, driver;
    local Vehicle drivenVehicle;
    local int physicsState;
    local bool bSpawn, bVehicleChanged, bNewBody;

    if (Player == none) {
        Destroy();
        return;
    }
    timeStamp = FMax(0.0, timeStamp);
    body = Player.Pawn;
    if (body == none || body.Health <= 0) {
        if (bTrackingPawn) {
            if (bTrackingVehicle) {
                Timeline.AppendEvent(timeStamp, FT_ExitVehicle);
            }
            Timeline.AppendEvent(timeStamp, FT_Died);
            bTrackingPawn = false;
            bTrackingVehicle = false;
            PreviousVehicle = none;
        }
        return;
    }

    driver = body;
    drivenVehicle = Vehicle(body);
    if (drivenVehicle != none) {
        if (drivenVehicle.Driver != none) {
            driver = drivenVehicle.Driver;
        } else if (bTrackingPawn && PreviousDriver != none) {
            driver = PreviousDriver;
        }
    }
    bSpawn = !bTrackingPawn || driver != PreviousDriver;
    bVehicleChanged = drivenVehicle != PreviousVehicle || (drivenVehicle != none) != bTrackingVehicle;
    bNewBody = bSpawn || body != PreviousBody;
    if (bSpawn) {
        Timeline.AppendEvent(timeStamp, FT_Spawn, FrameIndex);
    }
    if (bSpawn || bVehicleChanged) {
        if (drivenVehicle != none) {
            Timeline.AppendVehicle(timeStamp, string(drivenVehicle.Class));
        } else {
            Timeline.AppendEvent(timeStamp, FT_ExitVehicle);
        }
    }

    physicsState = int(body.Physics) | (int(body.bIsCrouched) << 8);
    if (bNewBody || body.Health != PreviousHealth || body.ShieldStrength != PreviousShield) {
        Timeline.AppendHealth(timeStamp, body.Health, body.ShieldStrength);
        PreviousHealth = body.Health;
        PreviousShield = body.ShieldStrength;
    }
    if (bNewBody || physicsState != PreviousPhysicsState) {
        Timeline.AppendEvent(timeStamp, FT_PhysicsChange, physicsState);
        PreviousPhysicsState = physicsState;
    }
    if (bNewBody || Player.bBehindView != bPreviousBehindView) {
        Timeline.AppendEvent(timeStamp, FT_BehindView, int(Player.bBehindView));
        bPreviousBehindView = Player.bBehindView;
    }
    ObserveWeapon(timeStamp, body.Weapon, bNewBody);
    if (drivenVehicle == none) {
        ObserveMovementActions(timeStamp, body, bNewBody);
    }

    if (bSpawn || bVehicleChanged || bFinal || (bSampleMove && timeStamp > LastMoveAt)) {
        CaptureMove(timeStamp, body);
    }
    PreviousBody = body;
    PreviousDriver = driver;
    PreviousVehicle = drivenVehicle;
    bTrackingPawn = true;
    bTrackingVehicle = drivenVehicle != none;
}

private function CaptureMove(float timeStamp, Pawn body)
{
    local BTGhostData.sGhostFrameDataType frame;

    frame.Health = body.Health;
    frame.Location = body.Location;
    frame.Velocity = body.Velocity;
    frame.Acceleration = body.Acceleration;
    frame.Rotation = Player.Rotation;
    if (!Timeline.AppendEvent(timeStamp, FT_Move, FrameIndex)) {
        return;
    }
    class'BTGhostData'.static.AppendCompressedMove(
        Frames,
        VelocityFrames,
        AccelerationFrames,
        RotationFrames,
        FrameIndex,
        VelocityFrameCount,
        AccelerationFrameCount,
        RotationFrameCount,
        frame);
    ++FrameIndex;
    FrameCount = FrameIndex;
    LastMoveAt = timeStamp;
}

final function CaptureFinalFrame(float recordTime)
{
    if (Player != none && Player.Pawn != none && Player.Pawn.Health > 0) {
        CaptureAt(FMax(recordTime - RelativeStartTime, Timeline.GetLastEventTime()), true, true);
    }
}

private function ObserveWeapon(float timeStamp, Weapon weapon, bool bNewBody)
{
    local WeaponAttachment attachment;
    local WeaponFire fireMode;
    local int i;
    local bool bNewWeapon;
    local string weaponPath;

    bNewWeapon = bNewBody || weapon != PreviousWeapon;
    if (bNewWeapon) {
        PreviousWeapon = weapon;
        if (weapon != none) {
            weaponPath = string(weapon.Class);
        }
        Timeline.AppendWeapon(timeStamp, weaponPath);
    }
    if (weapon == none) {
        PreviousAttachment = none;
        return;
    }

    attachment = WeaponAttachment(weapon.ThirdPersonActor);
    if (attachment != none) {
        if (!bNewWeapon && attachment == PreviousAttachment && attachment.FlashCount != 0
            && attachment.FlashCount != PreviousFlashCount) {
            Timeline.AppendEvent(timeStamp, FT_Fire, attachment.FiringMode);
        }
        PreviousFlashCount = attachment.FlashCount;
        PreviousAttachment = attachment;
        return;
    }
    bNewWeapon = bNewWeapon || PreviousAttachment != none;
    PreviousAttachment = none;

    // A modded weapon without an attachment can still advance its server-side fire deadline.
    for (i = 0; i < ArrayCount(PreviousFireDeadline); ++i) {
        fireMode = weapon.GetFireMode(i);
        if (fireMode == none || (i == 1 && fireMode == weapon.GetFireMode(0))) {
            continue;
        }
        if (!bNewWeapon && attachment == none && fireMode.NextFireTime > PreviousFireDeadline[i]
            && fireMode.NextFireTime > Level.TimeSeconds + FMax(fireMode.PreFireTime, 0.01)) {
            Timeline.AppendEvent(timeStamp, FT_Fire, i);
        }
        PreviousFireDeadline[i] = fireMode.NextFireTime;
    }
}

private function ObserveMovementActions(float timeStamp, Pawn body, bool bNewBody)
{
    local xPawn movementPawn;
    local Actor.EDoubleClickDir direction;
    local int multiJumps;
    local float dodgeTiming;
    local bool bGrounded, bWasGrounded, bDodge;

    bGrounded = IsGrounded(body.Physics);
    bWasGrounded = IsGrounded(PreviousPhysics);
    movementPawn = xPawn(body);
    if (movementPawn != none) {
        direction = movementPawn.CurrentDir;
        multiJumps = movementPawn.MultiJumpRemaining;
    }
    if (bNewBody || (bGrounded && !bWasGrounded)) {
        GroundedAt = timeStamp;
        DodgeReadyAt = timeStamp;
        if (!bNewBody && bDodgeInFlight) {
            DodgeReadyAt += Level.TimeDilation*class'BTClient_DodgeTiming'.default.DodgeLockout
                /class'BTClient_DodgeTiming'.default.DodgeInputRate;
        }
        FlightAt = timeStamp;
        bFlightHasLaunch = false;
        bDodgeInFlight = false;
    } else if (body.Physics == PHYS_Falling) {
        if (PreviousPhysics != PHYS_Falling) {
            FlightAt = timeStamp;
            bFlightHasLaunch = false;
        }
        bDodge = direction > DCLICK_None && direction < DCLICK_Active
            && (direction != PreviousDodgeDirection
                || (Player.DoubleClickDir == DCLICK_Active && PreviousInputDodge != DCLICK_Active)
                || (bWasGrounded && body.Velocity.Z >= 0.5*body.DodgeSpeedZ
                    && Abs(body.Velocity.Z - body.DodgeSpeedZ) < Abs(body.Velocity.Z - body.JumpZ)
                    && (body.Velocity.X*body.Velocity.X + body.Velocity.Y*body.Velocity.Y) > Square(body.GroundSpeed)));
        if (bDodge) {
            if (bWasGrounded) {
                dodgeTiming = FMax(0.0, timeStamp - DodgeReadyAt);
            }
            Timeline.AppendDodge(timeStamp, int(direction), dodgeTiming);
            bFlightHasLaunch = true;
            bDodgeInFlight = true;
        } else if (bWasGrounded && body.Velocity.Z > MinimumJumpImpulse) {
            Timeline.AppendJump(timeStamp, timeStamp - GroundedAt);
            bFlightHasLaunch = true;
        } else if (PreviousPhysics == PHYS_Falling && multiJumps < PreviousMultiJumps
            && body.Velocity.Z > PreviousVerticalVelocity + MinimumJumpImpulse) {
            Timeline.AppendJump(timeStamp, timeStamp - FlightAt, true, !bFlightHasLaunch);
            bFlightHasLaunch = true;
        }
    }
    PreviousPhysics = body.Physics;
    PreviousVerticalVelocity = body.Velocity.Z;
    PreviousDodgeDirection = direction;
    PreviousInputDodge = Player.DoubleClickDir;
    PreviousMultiJumps = multiJumps;
}

private static function bool IsGrounded(Actor.EPhysics physics)
{
    return physics == PHYS_Walking || physics == PHYS_Ladder || physics == PHYS_Spider;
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

event Timer()
{
    CaptureAt(Level.TimeSeconds - RecordingStartedAt, true);
}

event Tick(float deltaTime)
{
    CaptureAt(Level.TimeSeconds - RecordingStartedAt, false);
}
