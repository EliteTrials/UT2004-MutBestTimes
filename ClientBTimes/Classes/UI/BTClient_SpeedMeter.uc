// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_SpeedMeter extends Object;

const TileOverlapPadding = 1.15;
const TileSlideTime = 0.12;

const ActionSampleDelay = 0.065;
const DeltaHoldTime = 0.65;
const DeltaFadeTime = 0.40;
const MinimumSpeedDelta = 8.0;
const ActionIconCellSize = 64;
const DoubleJumpVelocityWindow = 100.0;
const LandingHoldTime = 1.25;
const JumpTimingHoldTime = 0.65;
const JumpTimingFadeTime = 0.35;

enum ESpeedAction
{
    SA_None,
    SA_Jump,
    SA_DoubleJump,
    SA_Dodge,
    SA_WallDodge,
    SA_Landing,
    SA_LandToJump
};

var private transient Pawn SamplePawn;
var private transient vector PreviousLocation, PreviousVelocity;
var private transient float PreviousSampleAt;
var private transient Actor.EPhysics PreviousPhysics;
var private transient Actor.EDoubleClickDir PreviousDodgeDirection;
var private transient int PreviousMultiJumps, ReplayCycle, ObservedDoubleJumps;
var private transient byte LastReplayJump, LastReplayDodge;
var private transient float LastSpectatorDodgeAt;
var private transient bool bSpectatedDodgeFlight;
var private transient bool bPreviousDodge, bVerticalOnly;

struct MovementMeasurement
{
    var ESpeedAction Action;
    var int Value;
    var float RecordedAt, AirTime;
};

struct MeasurementTile
{
    var string Text;
    var float Width, TextHeight, Opacity, SlideProgress;
};

var private transient ESpeedAction PendingAction;
var private transient float PendingSpeed, SampleAt;
var private transient array<MovementMeasurement> SpeedDeltas, LandingMetrics;

var private transient bool bTrackingFlight, bFlightHasJump;
var private transient float FlightTime, FlightDistance, DoubleJumpSplit, DoubleJumpAt;
var private transient float LandedAt, GroundedSince;
var private transient float PeakRiseSpeed, DoubleJumpProgress;

static final function Pawn GetMovementPawn(PlayerController player)
{
    local Pawn target;
    local Vehicle vehicle, vehicleBase;

    target = Pawn(player.ViewTarget);
    vehicle = Vehicle(player.Pawn);
    if (player.ViewTarget == none || player.ViewTarget == player
        || (vehicle != none && target == vehicle.Driver && target != none)) {
        target = player.Pawn;
    }

    if (Vehicle(target) != none) {
        vehicleBase = target.GetVehicleBase();
        if (vehicleBase != none) {
            return vehicleBase;
        }
    }

    return target;
}

final function Clear()
{
    SamplePawn = none;
    PendingAction = SA_None;
    SpeedDeltas.Length = 0;
    LandingMetrics.Length = 0;
    LandedAt = -1.0;
    ResetFlight();
}

final function Update(
    PlayerController player,
    float deltaTime,
    BTClient_Config config,
    BTClient_ClientReplication source)
{
    local Pawn pawn;
    local xPawn movementPawn;
    local BTClient_Ghost ghost;
    local SVehicle wheeledVehicle;
    local Actor.EPhysics currentPhysics;
    local byte jumpSerial, jumpKind, dodgeSerial, dodgeBit;
    local float spectatorDodgeAt;
    local vector velocity, displacement;
    local float now, tolerance, dilation, elapsedStep;
    local int multiJumps;
    local bool bDodging, bPerformedDodge, bTrackVertical, bTrackDeltas, bGrounded, bWasGrounded;
    local Actor.EDoubleClickDir dodgeDirection;
    local ESpeedAction action;
    local bool bLocal, bReplayReset;

    pawn = GetMovementPawn(player);
    bLocal = pawn != none && pawn == player.Pawn;
    ghost = BTClient_Ghost(pawn);
    DoubleJumpProgress = -1.0;
    if (pawn == none || pawn.Health <= 0 || (ghost != none && ghost.bHidden) || player.Level.Pauser != none) {
        SamplePawn = none;
        PendingAction = SA_None;
        SpeedDeltas.Length = 0;
        LandedAt = -1.0;
        LandingMetrics.Length = 0;
        GroundedSince = -1.0;
        ResetFlight();
        return;
    }

    now = player.Level.TimeSeconds;
    dilation = FMax(0.01, player.Level.TimeDilation);
    if (LandedAt >= 0.0 && now - LandedAt >= (LandingHoldTime + DeltaFadeTime)*dilation) {
        LandedAt = -1.0;
        if (!bTrackingFlight) {
            ResetFlight();
        }
    }

    elapsedStep = now - PreviousSampleAt;
    velocity = pawn.Velocity;
    displacement = pawn.Location - PreviousLocation;
    currentPhysics = pawn.Physics;
    // Wheeled vehicles stay in Karma physics both on the ground and in the air.
    wheeledVehicle = SVehicle(pawn);
    if (currentPhysics == PHYS_Karma && wheeledVehicle != none && wheeledVehicle.Wheels.Length > 0) {
        if (wheeledVehicle.bVehicleOnGround) {
            currentPhysics = PHYS_Walking;
        } else {
            currentPhysics = PHYS_Falling;
        }
    }
    if (ghost != none) {
        if (ghost.ReplayPhysics != PHYS_None) {
            currentPhysics = ghost.ReplayPhysics;
        }
        ghost.GetReplayMovement(jumpSerial, jumpKind, dodgeSerial, dodgeBit);
        bReplayReset = ReplayCycle != ghost.ReplayCycle;
        ReplayCycle = ghost.ReplayCycle;
    }
    bGrounded = currentPhysics == PHYS_Walking || currentPhysics == PHYS_Spider;
    bWasGrounded = PreviousPhysics == PHYS_Walking || PreviousPhysics == PHYS_Spider;
    bTrackVertical = !config.bDisplaySpeed && config.bDisplaySpeedZUnit;
    bTrackDeltas = config.bDisplaySpeedDeltas && (config.bDisplaySpeed || config.bDisplaySpeedZUnit);
    movementPawn = xPawn(pawn);
    if (bLocal && movementPawn != none) {
        bDodging = player.DoubleClickDir == DCLICK_Active;
    } else if (movementPawn != none && ghost == none && source != none && source.SpectatorDodgeTiming.SourcePawn == pawn
        && source.SpectatorDodgeTiming.EventDirection != 0 && source.SpectatorDodgeTiming.Delta >= 0.0) {
        spectatorDodgeAt = source.SpectatorDodgeTiming.EventAt;
        bPerformedDodge = spectatorDodgeAt != LastSpectatorDodgeAt && (now - spectatorDodgeAt)/dilation < 0.25;
    }
    if (movementPawn != none) {
        multiJumps = movementPawn.MultiJumpRemaining;
        dodgeDirection = movementPawn.CurrentDir;
        if (bLocal) {
            bPerformedDodge = bDodging && (!bPreviousDodge
                || dodgeDirection != PreviousDodgeDirection)
                && dodgeDirection > DCLICK_None && dodgeDirection < DCLICK_Active;
        }
    }
    if (ghost != none) {
        bPerformedDodge = dodgeSerial != LastReplayDodge;
    }

    // Respawns, teleports and camera changes cannot contribute a speed delta.
    tolerance = 96.0 + FMax(VSize(velocity), VSize(PreviousVelocity))*elapsedStep;
    if (pawn != SamplePawn || bReplayReset || deltaTime > 0.25 || elapsedStep < 0.0
        || VSize(displacement) > tolerance) {
        SamplePawn = pawn;
        ObservedDoubleJumps = 0;
        bSpectatedDodgeFlight = false;
        PendingAction = SA_None;
        SpeedDeltas.Length = 0;
        LandedAt = -1.0;
        LandingMetrics.Length = 0;
        GroundedSince = -1.0;
        ResetFlight();
    } else {
        if (!bTrackDeltas || bVerticalOnly != bTrackVertical) {
            PendingAction = SA_None;
            SpeedDeltas.Length = 0;
        } else if (PendingAction != SA_None && now >= SampleAt) {
            SetDelta(PendingAction, GetSpeed(velocity, bTrackVertical) - PendingSpeed, now);
            PendingAction = SA_None;
        }

        if (bPerformedDodge || (bDodging && !bPreviousDodge
            && PendingAction != SA_Dodge && PendingAction != SA_WallDodge)) {
            if (PreviousPhysics == PHYS_Falling) {
                action = SA_WallDodge;
            } else {
                action = SA_Dodge;
            }
        } else if (ghost != none && jumpSerial != LastReplayJump) {
            if (jumpKind == 2) {
                action = SA_DoubleJump;
            } else {
                action = SA_Jump;
            }
        } else if (currentPhysics == PHYS_Falling) {
            if (bWasGrounded && velocity.Z > 60.0) {
                action = SA_Jump;
            } else if (PreviousPhysics == PHYS_Falling && velocity.Z > PreviousVelocity.Z + 60.0) {
                if (bLocal && movementPawn != none && multiJumps < PreviousMultiJumps) {
                    action = SA_DoubleJump;
                } else if (ghost == none && movementPawn != none && !bLocal
                    && ObservedDoubleJumps < movementPawn.MaxMultiJump && Abs(PreviousVelocity.Z) < 160.0
                    && Abs(velocity.Z - (pawn.JumpZ + movementPawn.MultiJumpBoost)) < 100.0) {
                    // Remote pawns do not replicate the number of jumps remaining.
                    action = SA_DoubleJump;
                }
            }
        } else if (bGrounded && PreviousPhysics == PHYS_Falling) {
            action = SA_Landing;
        }

        if (action == SA_Landing) {
            GroundedSince = now;
        } else if (!bGrounded) {
            if (action == SA_Jump && bWasGrounded && GroundedSince >= 0.0 && config.bDisplayJumpTiming) {
                AppendMeasurement(LandingMetrics, SA_LandToJump, Round(1000.0*(now - GroundedSince)), now);
            }
            GroundedSince = -1.0;
        }

        if (bGrounded) {
            ObservedDoubleJumps = 0;
            bSpectatedDodgeFlight = false;
        } else if (action == SA_DoubleJump) {
            ++ObservedDoubleJumps;
        } else if (action == SA_Dodge || action == SA_WallDodge) {
            bSpectatedDodgeFlight = true;
        }

        if (bTrackDeltas) {
            if (action == SA_Jump || action == SA_DoubleJump) {
                FlushPendingDelta(PreviousVelocity, bTrackVertical, now);
                SetDelta(action, velocity.Z - PreviousVelocity.Z, now);
            } else if (action == SA_Landing) {
                FlushPendingDelta(PreviousVelocity, bTrackVertical, now);
                SetDelta(action, GetSpeed(velocity, bTrackVertical) - GetSpeed(PreviousVelocity, bTrackVertical), now);
            } else if (action != SA_None) {
                FlushPendingDelta(PreviousVelocity, bTrackVertical, now);
                PendingAction = action;
                PendingSpeed = GetSpeed(PreviousVelocity, bTrackVertical);
                SampleAt = now + ActionSampleDelay*dilation;
            }
        }

        if (config.bDisplayJumpTiming || config.bDisplayLandingDistance) {
            if (currentPhysics == PHYS_Falling || bTrackingFlight) {
                UpdateFlight(currentPhysics, displacement, action, bGrounded, bWasGrounded, now, elapsedStep, config.bDisplayLandingDistance);
            }
        } else if (bTrackingFlight || LandedAt >= 0.0) {
            LandedAt = -1.0;
            LandingMetrics.Length = 0;
            ResetFlight();
        }

        if (config.bShowDoubleJumpWindow && currentPhysics == PHYS_Falling) {
            if (PreviousPhysics != PHYS_Falling || action == SA_DoubleJump || action == SA_WallDodge) {
                PeakRiseSpeed = 0.0;
            }
            PeakRiseSpeed = FMax(PeakRiseSpeed, velocity.Z);
            if (movementPawn != none && !pawn.bIsCrouched && !pawn.bWantsToCrouch
                && ((bLocal && movementPawn.CanDoubleJump())
                    || (!bLocal && ObservedDoubleJumps < movementPawn.MaxMultiJump
                        && (!bSpectatedDodgeFlight || movementPawn.bCanDodgeDoubleJump)))) {
                DoubleJumpProgress = GetDoubleJumpProgress(velocity.Z, PeakRiseSpeed);
            }
        }
    }

    PreviousSampleAt = now;
    bVerticalOnly = bTrackVertical;
    PreviousLocation = pawn.Location;
    PreviousVelocity = velocity;
    PreviousPhysics = currentPhysics;
    LastReplayJump = jumpSerial;
    LastReplayDodge = dodgeSerial;
    LastSpectatorDodgeAt = spectatorDodgeAt;
    PreviousMultiJumps = multiJumps;
    bPreviousDodge = bDodging;
    PreviousDodgeDirection = dodgeDirection;
}

private static function float GetDoubleJumpProgress(float velocityZ, float peakRiseSpeed)
{
    // xPawn.DoJump requires Abs(Velocity.Z) < 100 in addition to CanDoubleJump.
    if (velocityZ <= -DoubleJumpVelocityWindow) {
        return -1.0;
    }
    if (velocityZ < DoubleJumpVelocityWindow) {
        return 1.0;
    }

    return FClamp(1.0 - (velocityZ - DoubleJumpVelocityWindow)
        /FMax(1.0, peakRiseSpeed - DoubleJumpVelocityWindow), 0.0, 0.99);
}

private function ResetFlight()
{
    bTrackingFlight = false;
    bFlightHasJump = false;
    FlightTime = 0.0;
    FlightDistance = 0.0;
    DoubleJumpSplit = -1.0;
    PeakRiseSpeed = 0.0;
}

private function UpdateFlight(
    Actor.EPhysics physics,
    vector displacement,
    ESpeedAction action,
    bool bGrounded,
    bool bWasGrounded,
    float now,
    float elapsedStep,
    bool bRecordDistance)
{
    if (physics == PHYS_Falling && bWasGrounded) {
        ResetFlight();
        bTrackingFlight = true;
    }
    if (!bTrackingFlight) {
        return;
    }
    if (physics != PHYS_Falling && !bGrounded) {
        ResetFlight();
        return;
    }

    FlightTime += elapsedStep;
    displacement.Z = 0.0;
    FlightDistance += VSize(displacement);

    if (action == SA_Jump || action == SA_DoubleJump) {
        bFlightHasJump = true;
        if (action == SA_DoubleJump) {
            DoubleJumpSplit = FlightTime;
            DoubleJumpAt = now;
        }
    }
    if (bGrounded) {
        bTrackingFlight = false;
        if (bRecordDistance) {
            AppendMeasurement(LandingMetrics, SA_Landing, Round(FlightDistance), now, FlightTime);
        }
        LandedAt = now;
    }
}

private function SetDelta(ESpeedAction action, float delta, float now)
{
    if (Abs(delta) < MinimumSpeedDelta) {
        return;
    }

    AppendMeasurement(SpeedDeltas, action, Round(delta), now);
}

private function FlushPendingDelta(vector velocity, bool bVertical, float now)
{
    if (PendingAction != SA_None) {
        SetDelta(PendingAction, GetSpeed(velocity, bVertical) - PendingSpeed, now);
        PendingAction = SA_None;
    }
}

private static function AppendMeasurement(
    out array<MovementMeasurement> measurements,
    ESpeedAction action,
    int value,
    float now,
    optional float airTime)
{
    local int index;

    if (measurements.Length == 4) {
        measurements.Remove(0, 1);
    }
    index = measurements.Length;
    measurements.Length = index + 1;
    measurements[index].Action = action;
    measurements[index].Value = value;
    measurements[index].RecordedAt = now;
    measurements[index].AirTime = airTime;
}

private static function float GetSpeed(vector velocity, bool bVertical)
{
    if (bVertical) {
        return Abs(velocity.Z);
    }

    velocity.Z = 0.0;
    return VSize(velocity);
}

final function bool GetJumpTiming(
    Pawn viewedPawn,
    BTClient_Config config,
    out float duration,
    out float opacity,
    out float readiness,
    out byte jumpCount,
    out float secondDuration,
    out float splitSlide)
{
    if (viewedPawn == none || viewedPawn != SamplePawn || viewedPawn.Health <= 0) {
        return false;
    }

    opacity = 0.0;
    jumpCount = 0;
    readiness = -1.0;
    if (config.bShowDoubleJumpWindow) {
        readiness = DoubleJumpProgress;
    }
    if (config.bDisplayJumpTiming && bFlightHasJump) {
        duration = FlightTime;
        opacity = 1.0;
        if (!bTrackingFlight) {
            opacity = GetJumpTimingOpacity();
        }
        jumpCount = 1;
        if (DoubleJumpSplit >= 0.0) {
            secondDuration = FMax(0.0, duration - DoubleJumpSplit);
            duration = DoubleJumpSplit;
            splitSlide = GetTileSlideProgress((viewedPawn.Level.TimeSeconds - DoubleJumpAt)
                /FMax(0.01, viewedPawn.Level.TimeDilation));
            jumpCount = 2;
        }
    }

    return opacity > 0.0 || readiness >= 0.0;
}

private static function Font GetMetricFont(Canvas C, float hudScale)
{
    local int fontIndex;

    fontIndex = Clamp(class'BTClient_Resources'.static.GetScreenFontIndex(C) + 1, 0, 7);
    return class'BTClient_Resources'.static.GetHUDTextFont(fontIndex, hudScale);
}

final function float GetLandingDistanceRowHeight(Canvas C, float hudScale, float minimumHeight)
{
    local Font oldFont;
    local float width, height;

    oldFont = C.Font;
    C.Font = GetMetricFont(C, hudScale);
    C.TextSize("0", width, height);
    C.Font = oldFont;

    return FMax(minimumHeight, height + 4.0*hudScale);
}

final function float Draw(
    Canvas C,
    Pawn viewedPawn,
    float y,
    float hudScale,
    BTClient_Config config)
{
    local Font oldFont;
    local Color oldColor;
    local float oldX, oldY, oldYL, scale, padding, gap, x, height, valueY, detailY;
    local float valueWidth, valueHeight, detailWidth, detailHeight, iconSize, contentWidth, deltaX;
    local MeasurementTile tiles[4];
    local byte oldStyle;
    local bool bOldCenter, bOldForceAlpha;
    local string valueText, detailText;
    local vector velocity;

    if (!config.bDisplaySpeed && !config.bDisplaySpeedZUnit) {
        return 0.0;
    }

    velocity = viewedPawn.Velocity;
    if (config.bDisplaySpeed) {
        valueText = class'BTClient_Interaction'.static.Decimal(int(GetSpeed(velocity, false)));
        if (config.bDisplaySpeedZUnit) {
            detailText = "| Z" @ class'BTClient_Interaction'.static.Decimal(int(GetSpeed(velocity, true)));
        }
    } else {
        valueText = "Z" @ class'BTClient_Interaction'.static.Decimal(int(GetSpeed(velocity, true)));
    }

    oldFont = C.Font;
    oldColor = C.DrawColor;
    oldStyle = C.Style;
    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    bOldCenter = C.bCenter;
    bOldForceAlpha = C.bForceAlpha;
    C.bCenter = false;
    C.bForceAlpha = false;
    C.Style = 5;

    scale = FClamp(C.ClipY/1080.0, 0.6, 2.0)*hudScale;
    gap = 7.0*scale;
    padding = 12.0*scale;
    C.Font = GetMetricFont(C, hudScale);
    C.TextSize(valueText, valueWidth, valueHeight);
    iconSize = FClamp(1.45*valueHeight, 27.0*scale, 36.0*scale);
    contentWidth = valueWidth + gap + iconSize;
    if (detailText != "") {
        C.TextSize(detailText, detailWidth, detailHeight);
        contentWidth += gap + detailWidth;
    }
    height = FMax(FMax(valueHeight, detailHeight), iconSize*0.85) + 6.0*scale;
    x = (C.ClipX - contentWidth)*0.5;
    deltaX = x + contentWidth + padding*0.65;
    if (config.bDisplaySpeedDeltas && SamplePawn == viewedPawn) {
        MeasureTiles(C, SpeedDeltas, tiles, C.ClipX - deltaX - 4.0, iconSize, gap, padding, DeltaHoldTime, true, config);
    }
    valueY = y + (height - valueHeight)*0.5;

    class'BTClient_Interaction'.static.DrawFadedWidgetLayer(C, x - padding, y, contentWidth + 2.0*padding, height, 1.0);
    C.DrawColor = C.MakeColor(240, 248, 251, 255);
    C.SetPos(Round(x), Round(valueY));
    C.DrawTextClipped(valueText);
    C.DrawColor = C.MakeColor(255, 255, 255, 255);
    C.SetPos(x + valueWidth + gap, y + (height - iconSize)*0.5);
    C.DrawTileClipped(Texture'SpeedRunnerIcon', iconSize, iconSize, 0, 0, 64, 64);

    if (detailText != "") {
        detailY = y + (height - detailHeight)*0.5;
        C.DrawColor = C.MakeColor(174, 197, 211, 255);
        C.SetPos(Round(x + valueWidth + iconSize + 2.0*gap), Round(detailY));
        C.DrawTextClipped(detailText);
    }
    DrawTiles(C, SpeedDeltas, tiles, deltaX, y, height, iconSize, gap, padding, true);

    C.Font = oldFont;
    C.DrawColor = oldColor;
    C.Style = oldStyle;
    C.bCenter = bOldCenter;
    C.bForceAlpha = bOldForceAlpha;
    C.CurX = oldX;
    C.CurY = oldY;
    C.CurYL = oldYL;
    return height;
}

private function float GetJumpTimingOpacity()
{
    local float elapsed;

    if (LandedAt < 0.0) {
        return 0.0;
    }

    elapsed = (SamplePawn.Level.TimeSeconds - LandedAt)/FMax(0.01, SamplePawn.Level.TimeDilation);

    return FClamp(1.0 - (elapsed - JumpTimingHoldTime)/JumpTimingFadeTime, 0.0, 1.0);
}

final function DrawLandingMetrics(
    Canvas C,
    Pawn viewedPawn,
    float y,
    float rowHeight,
    float hudScale,
    BTClient_Config config)
{
    local Font oldFont;
    local Color oldColor;
    local float oldX, oldY, oldYL, iconSize, gap, x;
    local byte oldStyle;
    local bool bOldCenter;
    local MeasurementTile tiles[4];

    if (viewedPawn == none || viewedPawn != SamplePawn || viewedPawn.Health <= 0 || LandingMetrics.Length == 0) {
        return;
    }
    if ((viewedPawn.Level.TimeSeconds - LandingMetrics[LandingMetrics.Length - 1].RecordedAt)
        /FMax(0.01, viewedPawn.Level.TimeDilation) >= LandingHoldTime + DeltaFadeTime) {
        return;
    }

    oldFont = C.Font;
    oldColor = C.DrawColor;
    oldStyle = C.Style;
    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    bOldCenter = C.bCenter;

    C.Style = 5;
    C.bCenter = false;
    C.Font = GetMetricFont(C, hudScale);
    iconSize = rowHeight*0.85;
    gap = rowHeight*0.20;
    x = C.ClipX*0.5 - 1.5*rowHeight;
    MeasureTiles(C, LandingMetrics, tiles, C.ClipX - x - 4.0, iconSize, gap, gap, LandingHoldTime, false, config);
    DrawTiles(C, LandingMetrics, tiles, x, y, rowHeight, iconSize, gap, gap, false);

    C.Font = oldFont;
    C.DrawColor = oldColor;
    C.Style = oldStyle;
    C.CurX = oldX;
    C.CurY = oldY;
    C.CurYL = oldYL;
    C.bCenter = bOldCenter;
}

private static function float GetTileSlideProgress(float elapsed)
{
    local float remaining;

    remaining = 1.0 - FClamp(elapsed/TileSlideTime, 0.0, 1.0);
    return 1.0 - remaining*remaining*remaining;
}

private function MeasureTiles(
    Canvas C,
    out array<MovementMeasurement> measurements,
    out MeasurementTile tiles[4],
    float availableWidth,
    float iconSize,
    float gap,
    float padding,
    float holdTime,
    bool bDelta,
    BTClient_Config config)
{
    local float now, dilation, elapsed, textWidth, width;
    local int i, value;

    if (SamplePawn == none || measurements.Length == 0) {
        return;
    }
    now = SamplePawn.Level.TimeSeconds;
    dilation = FMax(0.01, SamplePawn.Level.TimeDilation);
    // Each new tile opens its own space, so another arrival can start mid-slide.
    for (i = measurements.Length - 1; i >= 0; --i) {
        elapsed = (now - measurements[i].RecordedAt)/dilation;
        tiles[i].Opacity = FClamp(1.0 - (elapsed - holdTime)/DeltaFadeTime, 0.0, 1.0);
        if (tiles[i].Opacity <= 0.0) {
            break;
        }
        if (config != none && ((measurements[i].Action == SA_Landing && !config.bDisplayLandingDistance)
            || (measurements[i].Action == SA_LandToJump && !config.bDisplayJumpTiming))) {
            continue;
        }
        value = measurements[i].Value;
        tiles[i].Text = class'BTClient_Interaction'.static.Decimal(int(Abs(value)));
        if (bDelta) {
            tiles[i].Text = Eval(value > 0, "+", "-") $ tiles[i].Text;
            if (bVerticalOnly || measurements[i].Action == SA_Jump || measurements[i].Action == SA_DoubleJump) {
                tiles[i].Text = "Z" @ tiles[i].Text;
            }
        }
        if (measurements[i].Action == SA_LandToJump) {
            tiles[i].Text = class'BTClient_Interaction'.static.FormatTimeCompact(
                config.GetMetricTime(value*0.001, SamplePawn.Level), true, true) $ "s";
        } else if (!bDelta && measurements[i].Action == SA_Landing) {
            tiles[i].Text @= "|" @ class'BTClient_Interaction'.static.FormatTimeCompact(
                config.GetMetricTime(measurements[i].AirTime, SamplePawn.Level), true, true) $ "s";
        }
        C.TextSize(tiles[i].Text, textWidth, tiles[i].TextHeight);
        width = iconSize + gap + textWidth + 2.0*padding;
        if (width > availableWidth) {
            break;
        }
        tiles[i].SlideProgress = GetTileSlideProgress(elapsed);
        tiles[i].Opacity *= tiles[i].SlideProgress;
        tiles[i].Width = width;
        availableWidth -= (width - padding*TileOverlapPadding)*tiles[i].SlideProgress;
    }
}

private static function DrawTiles(
    Canvas C,
    out array<MovementMeasurement> measurements,
    out MeasurementTile tiles[4],
    float x,
    float y,
    float height,
    float iconSize,
    float gap,
    float padding,
    bool bDelta)
{
    local int i;
    local Color tint;
    local byte alpha;

    for (i = measurements.Length - 1; i >= 0; --i) {
        if (tiles[i].Width <= 0.0) {
            continue;
        }
        alpha = byte(255.0*tiles[i].Opacity);
        class'BTClient_Interaction'.static.DrawFadedWidgetLayer(C, x, y, tiles[i].Width, height, tiles[i].Opacity);
        C.DrawColor = C.MakeColor(255, 255, 255, alpha);
        DrawActionIcon(C, measurements[i].Action, x + padding, y + (height - iconSize)*0.5, iconSize);
        tint = C.MakeColor(198, 218, 231, alpha);
        if (bDelta) {
            if (measurements[i].Value > 0) {
                tint = C.MakeColor(244, 205, 107, 255);
            } else {
                tint = C.MakeColor(182, 183, 190, 255);
            }
            tint.A = alpha;
        }
        C.DrawColor = tint;
        C.SetPos(Round(x + padding + iconSize + gap), Round(y + (height - tiles[i].TextHeight)*0.5));
        C.DrawTextClipped(tiles[i].Text);
        x += (tiles[i].Width - padding*TileOverlapPadding)*tiles[i].SlideProgress;
    }
}

private static function DrawActionIcon(Canvas C, ESpeedAction action, float x, float y, float size)
{
    local int sourceX;

    // The atlas starts at SA_Jump and follows the enum order.
    if (action == SA_LandToJump) {
        action = SA_Jump;
    }
    sourceX = (int(action) - 1)*ActionIconCellSize;
    C.SetPos(x, y);
    C.DrawTileClipped(Texture'SpeedActionIcons', size, size,
        sourceX, 0, ActionIconCellSize, ActionIconCellSize);
}

defaultproperties
{
    DoubleJumpSplit=-1.0
    LandedAt=-1.0
    GroundedSince=-1.0
    DoubleJumpProgress=-1.0
}
