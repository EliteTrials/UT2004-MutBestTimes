// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_SpeedMeter extends Object;

const ActionSampleDelay = 0.065;
const DeltaHoldTime = 0.65;
const DeltaFadeTime = 0.40;
const MinimumSpeedDelta = 8.0;
const ActionIconCellSize = 64;
const DoubleJumpVelocityWindow = 100.0;
const LandingHoldTime = 1.25;

enum ESpeedAction
{
    SA_None,
    SA_Jump,
    SA_DoubleJump,
    SA_Dodge,
    SA_WallDodge,
    SA_Landing
};

var private transient Pawn SamplePawn;
var private transient vector PreviousLocation, PreviousVelocity;
var private transient float PreviousSampleAt;
var private transient Actor.EPhysics PreviousPhysics;
var private transient Actor.EDoubleClickDir PreviousDodgeDirection;
var private transient int PreviousMultiJumps;
var private transient bool bPreviousDodge, bVerticalOnly;

var private transient ESpeedAction PendingAction, DisplayedAction;
var private transient float PendingSpeed, SampleAt, DeltaAt;
var private transient int SpeedDelta;

var private transient bool bTrackingFlight, bFlightHasJump;
var private transient float FlightTime, FlightDistance, DoubleJumpSplit;
var private transient float LandedAt, LastLandingDistance;
var private transient float PeakRiseSpeed, DoubleJumpProgress;

final function Update(PlayerController player, float deltaTime, BTClient_Config config)
{
    local Pawn pawn;
    local xPawn movementPawn;
    local vector velocity, displacement;
    local float now, tolerance, dilation, elapsedStep;
    local int multiJumps;
    local bool bDodging, bPerformedDodge, bTrackVertical, bTrackDeltas, bGrounded, bWasGrounded;
    local Actor.EDoubleClickDir dodgeDirection;
    local ESpeedAction action;

    pawn = player.Pawn;
    DoubleJumpProgress = -1.0;
    if (pawn == none || pawn.Health <= 0 || player.ViewTarget != pawn || player.Level.Pauser != none) {
        SamplePawn = none;
        PendingAction = SA_None;
        DisplayedAction = SA_None;
        LandedAt = -1.0;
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
    bGrounded = pawn.Physics == PHYS_Walking || pawn.Physics == PHYS_Spider;
    bWasGrounded = PreviousPhysics == PHYS_Walking || PreviousPhysics == PHYS_Spider;
    bTrackVertical = !config.bDisplaySpeed && config.bDisplaySpeedZUnit;
    bTrackDeltas = config.bDisplaySpeedDeltas && (config.bDisplaySpeed || config.bDisplaySpeedZUnit);
    bDodging = player.DoubleClickDir == DCLICK_Active;
    movementPawn = xPawn(pawn);
    if (movementPawn != none) {
        multiJumps = movementPawn.MultiJumpRemaining;
        dodgeDirection = movementPawn.CurrentDir;
        bPerformedDodge = dodgeDirection != PreviousDodgeDirection
            && dodgeDirection > DCLICK_None && dodgeDirection < DCLICK_Active;
    }

    // Respawns, teleports and camera changes cannot contribute a speed delta.
    tolerance = 96.0 + FMax(VSize(velocity), VSize(PreviousVelocity))*elapsedStep;
    if (pawn != SamplePawn || deltaTime > 0.25 || elapsedStep < 0.0
        || VSize(displacement) > tolerance) {
        SamplePawn = pawn;
        PendingAction = SA_None;
        DisplayedAction = SA_None;
        LandedAt = -1.0;
        ResetFlight();
    } else {
        if (!bTrackDeltas || bVerticalOnly != bTrackVertical) {
            PendingAction = SA_None;
            DisplayedAction = SA_None;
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
        } else if (pawn.Physics == PHYS_Falling) {
            if (bWasGrounded && velocity.Z > 60.0) {
                action = SA_Jump;
            } else if (PreviousPhysics == PHYS_Falling && multiJumps < PreviousMultiJumps
                && velocity.Z > PreviousVelocity.Z + 60.0) {
                action = SA_DoubleJump;
            }
        } else if (bGrounded && PreviousPhysics == PHYS_Falling) {
            action = SA_Landing;
        }

        if (bTrackDeltas) {
            if (action == SA_Jump || action == SA_DoubleJump) {
                SetDelta(action, velocity.Z - PreviousVelocity.Z, now);
                PendingAction = SA_None;
            } else if (action != SA_None) {
                PendingAction = action;
                PendingSpeed = GetSpeed(PreviousVelocity, bTrackVertical);
                SampleAt = now + ActionSampleDelay*dilation;
            }
        }

        if (config.bDisplayJumpTiming || config.bDisplayLandingDistance) {
            if (pawn.Physics == PHYS_Falling || bTrackingFlight) {
                UpdateFlight(pawn.Physics, displacement, action, bGrounded, bWasGrounded, now, elapsedStep/dilation);
            }
        } else if (bTrackingFlight || LandedAt >= 0.0) {
            LandedAt = -1.0;
            ResetFlight();
        }

        if (config.bShowDoubleJumpWindow && pawn.Physics == PHYS_Falling) {
            if (PreviousPhysics != PHYS_Falling || action == SA_DoubleJump || action == SA_WallDodge) {
                PeakRiseSpeed = 0.0;
            }
            PeakRiseSpeed = FMax(PeakRiseSpeed, velocity.Z);
            if (movementPawn != none && !pawn.bIsCrouched && !pawn.bWantsToCrouch
                && movementPawn.CanDoubleJump()) {
                DoubleJumpProgress = GetDoubleJumpProgress(velocity.Z, PeakRiseSpeed);
            }
        }
    }

    PreviousSampleAt = now;
    bVerticalOnly = bTrackVertical;
    PreviousLocation = pawn.Location;
    PreviousVelocity = velocity;
    PreviousPhysics = pawn.Physics;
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
    float elapsedStep)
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
        }
    }
    if (bGrounded) {
        bTrackingFlight = false;
        LastLandingDistance = FlightDistance;
        LandedAt = now;
    }
}

private function SetDelta(ESpeedAction action, float delta, float now)
{
    if (Abs(delta) < MinimumSpeedDelta) {
        return;
    }

    SpeedDelta = Round(delta);
    DeltaAt = now;
    DisplayedAction = action;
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
    out byte jumpCount)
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
            opacity = GetLandingOpacity();
        } else if (DoubleJumpSplit >= 0.0) {
            duration = DoubleJumpSplit;
            jumpCount = 2;
        } else {
            jumpCount = 1;
        }
    }

    return opacity > 0.0 || readiness >= 0.0;
}

private static function int GetSpeedFontIndex(Canvas C)
{
    return Clamp(class'BTClient_Resources'.static.GetScreenFontIndex(C), 0, 7);
}

final function float GetLandingDistanceRowHeight(Canvas C, float hudScale, float minimumHeight)
{
    local Font oldFont;
    local float width, height;

    oldFont = C.Font;
    C.Font = class'BTClient_Resources'.static.GetHUDTextFont(GetSpeedFontIndex(C), hudScale);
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
    local Font oldFont, valueFont, detailFont;
    local Color oldColor, deltaColor;
    local float oldX, oldY, oldYL, scale, padding, gap, x, height, valueY, detailY;
    local float valueWidth, valueHeight, detailWidth, detailHeight, iconSize, contentWidth, rowWidth;
    local float opacity, elapsed, deltaWidth, deltaTextWidth, deltaTextHeight, deltaX;
    local int fontIndex;
    local byte oldStyle;
    local bool bOldCenter, bOldForceAlpha;
    local string valueText, detailText, deltaText;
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
    fontIndex = GetSpeedFontIndex(C);
    valueFont = class'BTClient_Resources'.static.GetHUDTextFont(fontIndex, hudScale);
    detailFont = class'BTClient_Resources'.static.GetHUDTextFont(Min(fontIndex + 1, 7), hudScale);
    C.Font = valueFont;
    C.TextSize(valueText, valueWidth, valueHeight);
    iconSize = FClamp(1.45*valueHeight, 27.0*scale, 36.0*scale);
    contentWidth = valueWidth + gap + iconSize;
    if (detailText != "") {
        C.Font = detailFont;
        C.TextSize(detailText, detailWidth, detailHeight);
        contentWidth += gap + detailWidth;
    }
    height = FMax(FMax(valueHeight, detailHeight), iconSize*0.85) + 6.0*scale;
    rowWidth = contentWidth + 2.0*padding;
    if (config.bDisplaySpeedDeltas && SamplePawn == viewedPawn && DisplayedAction != SA_None) {
        elapsed = (viewedPawn.Level.TimeSeconds - DeltaAt)/FMax(0.01, viewedPawn.Level.TimeDilation);
        opacity = FClamp(1.0 - (elapsed - DeltaHoldTime)/DeltaFadeTime, 0.0, 1.0);
        if (opacity <= 0.0) {
            DisplayedAction = SA_None;
        } else {
            if (SpeedDelta > 0) {
                deltaText = "+" $ class'BTClient_Interaction'.static.Decimal(SpeedDelta);
                deltaColor = class'BTClient_Interaction'.default.TimePositiveColor;
            } else {
                deltaText = "-" $ class'BTClient_Interaction'.static.Decimal(-SpeedDelta);
                deltaColor = class'BTClient_Interaction'.default.TimeNegativeColor;
            }
            if (bVerticalOnly || DisplayedAction == SA_Jump || DisplayedAction == SA_DoubleJump) {
                deltaText = "Z" @ deltaText;
            }

            C.Font = detailFont;
            C.TextSize(deltaText, deltaTextWidth, deltaTextHeight);
            deltaWidth = iconSize + gap + deltaTextWidth + 2.0*padding;
            if (rowWidth + gap + deltaWidth <= C.ClipX - 8.0) {
                rowWidth += gap + deltaWidth;
            } else {
                deltaWidth = 0.0;
            }
        }
    }

    x = (C.ClipX - rowWidth)*0.5 + padding;
    valueY = y + (height - valueHeight)*0.5;

    DrawBackdrop(C, x - padding, y, contentWidth + 2.0*padding, height, 145);
    C.Font = valueFont;
    C.DrawColor = C.MakeColor(240, 248, 251, 255);
    C.SetPos(Round(x), Round(valueY));
    C.DrawTextClipped(valueText);
    C.DrawColor = C.MakeColor(255, 255, 255, 255);
    C.SetPos(x + valueWidth + gap, y + (height - iconSize)*0.5);
    C.DrawTileClipped(Texture'SpeedRunnerIcon', iconSize, iconSize, 0, 0, 64, 64);

    C.Font = detailFont;
    if (detailText != "") {
        detailY = y + (height - detailHeight)*0.5;
        C.DrawColor = C.MakeColor(174, 197, 211, 255);
        C.SetPos(Round(x + valueWidth + iconSize + 2.0*gap), Round(detailY));
        C.DrawTextClipped(detailText);
    }
    if (deltaWidth > 0.0) {
        deltaX = x + contentWidth + padding + gap;
        DrawBackdrop(C, deltaX, y, deltaWidth, height, byte(116.0*opacity));
        deltaX += padding;
        deltaColor.A = byte(255.0*opacity);
        C.DrawColor = C.MakeColor(255, 255, 255, deltaColor.A);
        DrawActionIcon(C, DisplayedAction, deltaX, y + (height - iconSize)*0.5, iconSize);
        C.DrawColor = deltaColor;
        C.SetPos(Round(deltaX + iconSize + gap), Round(y + (height - deltaTextHeight)*0.5));
        C.DrawTextClipped(deltaText);
    }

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

private function float GetLandingOpacity()
{
    local float elapsed;

    if (LandedAt < 0.0) {
        return 0.0;
    }

    elapsed = (SamplePawn.Level.TimeSeconds - LandedAt)/FMax(0.01, SamplePawn.Level.TimeDilation);

    return FClamp(1.0 - (elapsed - LandingHoldTime)/DeltaFadeTime, 0.0, 1.0);
}

final function float GetLandingDistanceOpacity(Pawn viewedPawn)
{
    if (viewedPawn == none || viewedPawn != SamplePawn || viewedPawn.Health <= 0) {
        return 0.0;
    }

    return GetLandingOpacity();
}

final function DrawLandingDistance(Canvas C, float y, float rowHeight, float opacity, float hudScale)
{
    local Font oldFont;
    local Color oldColor;
    local string distanceText;
    local float oldX, oldY, oldYL;
    local float iconSize, gap, textWidth, textHeight, width, x;
    local byte oldStyle, alpha;
    local bool bOldCenter;

    oldFont = C.Font;
    oldColor = C.DrawColor;
    oldStyle = C.Style;
    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    bOldCenter = C.bCenter;

    C.Style = 5;
    C.bCenter = false;
    C.Font = class'BTClient_Resources'.static.GetHUDTextFont(GetSpeedFontIndex(C), hudScale);
    iconSize = rowHeight*0.85;
    gap = rowHeight*0.20;
    distanceText = class'BTClient_Interaction'.static.Decimal(Round(LastLandingDistance));
    C.TextSize(distanceText, textWidth, textHeight);
    width = iconSize + gap + textWidth;
    x = (C.ClipX - width)*0.5;

    alpha = byte(255.0*opacity);
    DrawBackdrop(C, x - gap, y, width + 2.0*gap, rowHeight, byte(116.0*opacity));
    C.DrawColor = C.MakeColor(255, 255, 255, alpha);
    DrawActionIcon(C, SA_Landing, x, y + (rowHeight - iconSize)*0.5, iconSize);
    C.DrawColor = C.MakeColor(198, 218, 231, alpha);
    C.SetPos(Round(x + iconSize + gap), Round(y + (rowHeight - textHeight)*0.5));
    C.DrawTextClipped(distanceText);

    C.Font = oldFont;
    C.DrawColor = oldColor;
    C.Style = oldStyle;
    C.CurX = oldX;
    C.CurY = oldY;
    C.CurYL = oldYL;
    C.bCenter = bOldCenter;
}

private static function DrawActionIcon(Canvas C, ESpeedAction action, float x, float y, float size)
{
    local int sourceX;

    // The atlas starts at SA_Jump and follows the enum order.
    sourceX = (int(action) - 1)*ActionIconCellSize;
    C.SetPos(x, y);
    C.DrawTileClipped(Texture'SpeedActionIcons', size, size,
        sourceX, 0, ActionIconCellSize, ActionIconCellSize);
}

private static function DrawBackdrop(Canvas C, float x, float y, float width, float height, byte opacity)
{
    C.DrawColor = C.MakeColor(8, 19, 30, opacity);
    C.SetPos(x, y);
    C.DrawTileClipped(Texture'HudContent.Generic.HUD', width, height, 168, 211, 166, 44);
}

defaultproperties
{
    DoubleJumpSplit=-1.0
    LandedAt=-1.0
    DoubleJumpProgress=-1.0
}
