// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_GhostReplication extends BTClient_ClientReplication;

var private transient BTClient_Ghost SampleGhost;
var private transient int SampleCycle;
var private transient byte LastDodgeSerial, LastFireSerial, LastFireMode;
var private transient Actor.EPhysics LastPhysics;
var private transient string LastWeaponClass;
var private transient class<Weapon> FireWeaponClass;
var private transient float NextWallSample, LastSampleAt, WallReadySince[4];
var private transient float DodgeCooldownStartedAt;
var private transient bool bHasDodgeCooldownStart;

event Tick(float deltaTime);

simulated final function UpdateReplayMetrics(BTClient_Ghost ghost, bool bTrackWalls)
{
    local byte jumpSerial, jumpKind, dodgeSerial, dodgeDirection, fireSerial, fireMode;
    local Actor.EPhysics replayPose;
    local float now, dilation;
    local int i, directionIndex;
    local byte oldWalls;
    local BTClient_DodgeTiming.sDodgeTiming emptyDodge;
    local sSpectatorFireTiming emptyFire;

    ghost.GetReplayMovement(jumpSerial, jumpKind, dodgeSerial, dodgeDirection);
    ghost.GetReplayFire(fireSerial, fireMode);
    replayPose = ghost.ReplayPhysics;
    if (replayPose == PHYS_None) {
        replayPose = ghost.Physics;
    }
    now = Level.TimeSeconds;
    dilation = FMax(0.01, Level.TimeDilation);
    if (SampleGhost != ghost || SampleCycle != ghost.ReplayCycle || ghost.bHidden || RunTimer.bStopped
        || now - LastSampleAt > 0.25*dilation) {
        LastSampleAt = now;
        SampleGhost = ghost;
        SampleCycle = ghost.ReplayCycle;
        LastDodgeSerial = dodgeSerial;
        LastFireSerial = fireSerial;
        LastPhysics = replayPose;
        NextWallSample = 0.0;
        bHasDodgeCooldownStart = false;
        SpectatorDodgeTiming = emptyDodge;
        SpectatorFireTiming = emptyFire;
        return;
    }

    LastSampleAt = now;
    SpectatorDodgeTiming.SourcePawn = ghost;
    if (dodgeSerial != LastDodgeSerial) {
        SpectatorDodgeTiming.bDodgeInProgress = true;
        SpectatorDodgeTiming.ReadyAt = 0.0;
        SpectatorDodgeTiming.EventAt = now;
        SpectatorDodgeTiming.EventDirection = dodgeDirection;
        SpectatorDodgeTiming.Delta = ghost.ReplayDodgeDelta;
        SpectatorDodgeTiming.Interval = 0.0;
        if (bHasDodgeCooldownStart) {
            SpectatorDodgeTiming.Interval = FMax(0.0, now - DodgeCooldownStartedAt);
        }
        bHasDodgeCooldownStart = false;
        directionIndex = int(dodgeDirection) - 1;
        if (LastPhysics == PHYS_Falling && ghost.ReplayDodgeDelta == 0.0) {
            // Older replays only store measured delay for ground dodges.
            if (directionIndex >= 0 && directionIndex < ArrayCount(WallReadySince)
                && (SpectatorDodgeTiming.WallDirections & (1 << directionIndex)) != 0) {
                SpectatorDodgeTiming.Delta = now - WallReadySince[directionIndex];
            } else {
                SpectatorDodgeTiming.EventDirection = 0;
            }
        }
        SpectatorDodgeTiming.WallDirections = 0;
    } else if (LastPhysics == PHYS_Falling && replayPose != PHYS_Falling && SpectatorDodgeTiming.bDodgeInProgress) {
        SpectatorDodgeTiming.bDodgeInProgress = false;
        DodgeCooldownStartedAt = now;
        bHasDodgeCooldownStart = true;
        SpectatorDodgeTiming.ReadyAt = now + dilation*class'BTClient_DodgeTiming'.default.DodgeLockout
            /class'BTClient_DodgeTiming'.default.DodgeInputRate;
    }
    if (now >= NextWallSample) {
        NextWallSample = now + 0.05;
        oldWalls = SpectatorDodgeTiming.WallDirections;
        SpectatorDodgeTiming.WallDirections = 0;
        if (bTrackWalls && replayPose == PHYS_Falling && !SpectatorDodgeTiming.bDodgeInProgress) {
            SpectatorDodgeTiming.WallDirections = class'BTClient_DodgeTiming'.static.GetWallDodgeDirections(ghost);
            for (i = 0; i < ArrayCount(WallReadySince); ++i) {
                if ((SpectatorDodgeTiming.WallDirections & ~oldWalls & (1 << i)) != 0) {
                    WallReadySince[i] = now;
                }
            }
        }
    }
    SpectatorDodgeTiming.StatusExpiresAt = now + 0.12;
    LastPhysics = replayPose;
    LastDodgeSerial = dodgeSerial;

    if (LastWeaponClass != ghost.ReplayWeaponClass) {
        LastWeaponClass = ghost.ReplayWeaponClass;
        FireWeaponClass = none;
        SpectatorFireTiming = emptyFire;
    }
    if (fireSerial != LastFireSerial) {
        SimulateFire(ghost, fireMode, now);
        LastFireSerial = fireSerial;
    }
}

private simulated function SimulateFire(BTClient_Ghost ghost, byte mode, float now)
{
    local class<WeaponFire> fireClass;
    local int cooldown;
    local float previousReadyAt;

    if (mode > 1 || LastWeaponClass == "") {
        return;
    }
    if (FireWeaponClass == none) {
        FireWeaponClass = class<Weapon>(DynamicLoadObject(LastWeaponClass, class'Class', true));
        if (FireWeaponClass == none) {
            return;
        }
    }
    fireClass = FireWeaponClass.default.FireModeClass[mode];
    if (fireClass == none || fireClass.default.FireRate <= 0.0) {
        return;
    }

    cooldown = Clamp(Round(fireClass.default.FireRate*100), 1, 32767);
    if (SpectatorFireTiming.SourcePawn == ghost && LastFireMode == mode) {
        previousReadyAt = SpectatorFireTiming.EventTime + GetFireTimingRemaining(SpectatorFireTiming.PackedCooldown)*0.01;
    }
    LastFireMode = mode;
    SpectatorFireTiming.SourcePawn = ghost;
    SpectatorFireTiming.EventTime = now;
    SpectatorFireTiming.PackedCooldown = (cooldown << 16) | cooldown;
    SpectatorFireTiming.DeltaMilliseconds = 0;
    if (previousReadyAt > 0.0) {
        SpectatorFireTiming.DeltaMilliseconds = Round(FMax(0.0, now - previousReadyAt)*1000);
    }
}
