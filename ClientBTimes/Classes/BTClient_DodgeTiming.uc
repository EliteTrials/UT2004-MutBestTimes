class BTClient_DodgeTiming extends Object;

const StatusLifetime = 0.40;

var const float DodgeLockout, DodgeInputRate, RecoveryFade, TimingFade, DenialHoldTime, DenialFadeTime;

struct sDodgeTiming
{
    var Pawn SourcePawn;
    var float ReadyAt, EventAt, Delta, StatusExpiresAt;
    var byte WallDirections, EventDirection;
    var bool bDodgeInProgress;
};

var transient sDodgeTiming Timing;
var private transient PlayerInput MovementInput;
var private transient float ReadySince[4], LastTapAt, NextInputLookupAt;
var private transient byte ReadyDirections, LastMovementDirections;
var private transient Actor.EDoubleClickDir LastTapDirection;
var private transient Actor.EDoubleClickDir PreviousDirection;
var private transient bool bWasFalling;
var private transient float PendingSuccessDelta;
var private transient byte PendingSuccessDirection;
var private transient float NextSendAt, NextRefreshAt, LastSentEventAt;
var private transient byte LastSentWalls, LastSentDirection;
var private transient bool bSentRecovery, bSentDodgeInProgress;

final function Clear()
{
    local sDodgeTiming emptyTiming;

    Timing.SourcePawn = none;
    Timing = emptyTiming;
    MovementInput = none;
    PreviousDirection = DCLICK_None;
    LastTapDirection = DCLICK_None;
    LastMovementDirections = 0;
    PendingSuccessDirection = 0;
    bWasFalling = false;
    ReadyDirections = 0;
    LastSentWalls = 0;
    LastSentDirection = 0;
    LastSentEventAt = 0;
    bSentRecovery = false;
    bSentDodgeInProgress = false;
    NextSendAt = 0;
    NextRefreshAt = 0;
}

final function Update(PlayerController player)
{
    local xPawn pawn;
    local PlayerInput input;
    local Actor.EDoubleClickDir direction, performedDirection, movementPress;
    local float now, dilation, previousReadyAt, successDelta, tapWindow;
    local byte availableDirections;
    local int i, performedBit;
    local bool bCanDodge, bDoubleTap, bNewPawn;

    pawn = xPawn(player.Pawn);
    if (pawn == none || pawn.Health <= 0 || !player.IsInState('PlayerWalking') || !player.DodgingIsEnabled()) {
        if (Timing.SourcePawn != none) {
            Clear();
        }
        return;
    }

    now = player.Level.TimeSeconds;
    dilation = FMax(0.01, player.Level.TimeDilation);
    bNewPawn = Timing.SourcePawn != pawn;
    if (bNewPawn) {
        Clear();
        Timing.SourcePawn = pawn;
    }
    input = FindMovementInput(player, now);
    movementPress = ReadMovementPress(input);
    if (player.Level.Pauser != none) {
        LastTapDirection = DCLICK_None;
        return;
    }

    direction = player.DoubleClickDir;
    previousReadyAt = Timing.ReadyAt;
    Timing.bDodgeInProgress = direction == DCLICK_Active;
    Timing.StatusExpiresAt = now + StatusLifetime*dilation;
    // PlayerInput counts down at 1.1 times the undilated frame time in PlayerWalking.
    if (direction == DCLICK_Done && input != none) {
        Timing.ReadyAt = now + FMax(0.0, DodgeLockout + input.DoubleClickTimer)*dilation/DodgeInputRate;
    } else if (direction != PreviousDirection) {
        if (direction == DCLICK_Done) {
            Timing.ReadyAt = now + DodgeLockout/DodgeInputRate*dilation;
        } else if (Timing.bDodgeInProgress) {
            Timing.ReadyAt = 0.0;
        } else if (PreviousDirection == DCLICK_Done) {
            Timing.ReadyAt = now;
        }
    }

    if (input != none) {
        tapWindow = input.DoubleClickTime;
    } else {
        tapWindow = class'PlayerInput'.default.DoubleClickTime;
    }
    bCanDodge = !pawn.bIsCrouched && !pawn.bWantsToCrouch && tapWindow > 0.0;
    if (!bNewPawn && movementPress != DCLICK_None) {
        bDoubleTap = movementPress == LastTapDirection && now - LastTapAt <= tapWindow*dilation/DodgeInputRate;
        LastTapDirection = movementPress;
        LastTapAt = now;
    }
    Timing.WallDirections = 0;
    if (direction < DCLICK_Active && bCanDodge) {
        if (pawn.Physics == PHYS_Walking) {
            availableDirections = 15;
        } else if (pawn.Physics == PHYS_Falling && pawn.bCanWallDodge) {
            availableDirections = GetWallDodgeDirections(pawn);
            Timing.WallDirections = availableDirections;
        }
    }
    for (i = 0; i < ArrayCount(ReadySince); ++i) {
        if ((availableDirections & ~ReadyDirections & (1 << i)) != 0) {
            ReadySince[i] = now;
        }
    }

    performedDirection = pawn.CurrentDir;
    if (performedDirection > DCLICK_None && performedDirection < DCLICK_Active) {
        pawn.CurrentDir = DCLICK_None;
        performedBit = int(performedDirection) - 1;
        if ((ReadyDirections & (1 << performedBit)) != 0) {
            successDelta = FMax(0.0, (now - ReadySince[performedBit])/dilation);
        }
        if (Timing.Delta < 0.0 && now - Timing.EventAt < DenialHoldTime*dilation) {
            PendingSuccessDirection = performedDirection;
            PendingSuccessDelta = successDelta;
        } else {
            SetFeedback(now, performedDirection, successDelta);
        }
        if (direction != DCLICK_Done) {
            Timing.ReadyAt = 0;
        }
        LastTapDirection = DCLICK_None;
    } else if (!bNewPawn && movementPress != DCLICK_None && bCanDodge) {
        ObserveDenial(now, dilation, movementPress, direction, previousReadyAt, bDoubleTap);
    }
    if (PendingSuccessDirection != 0 && now - Timing.EventAt >= DenialHoldTime*dilation) {
        SetFeedback(now, PendingSuccessDirection, PendingSuccessDelta);
    }
    PreviousDirection = direction;
    ReadyDirections = availableDirections;
    bWasFalling = pawn.Physics == PHYS_Falling;
}

private function PlayerInput FindMovementInput(PlayerController player, float now)
{
    local PlayerInput input;

    if (MovementInput != none && MovementInput.Outer == player) {
        return MovementInput;
    }
    if (now >= NextInputLookupAt) {
        NextInputLookupAt = now + 0.5;
        // PlayerController keeps its PlayerInput reference private.
        foreach AllObjects(class'PlayerInput', input) {
            if (input.Outer == player) {
                MovementInput = input;
                return input;
            }
        }
    }
    return none;
}

private function Actor.EDoubleClickDir ReadMovementPress(PlayerInput input)
{
    local byte held, pressed;

    if (input == none) {
        return DCLICK_None;
    }
    if (input.bWasLeft) {
        held = held | 1;
    }
    if (input.bWasRight) {
        held = held | 2;
    }
    if (input.bWasForward) {
        held = held | 4;
    }
    if (input.bWasBack) {
        held = held | 8;
    }
    pressed = held & ~LastMovementDirections;
    LastMovementDirections = held;

    // Match PlayerInput's priority when two movement axes change on the same frame.
    if ((pressed & 4) != 0) {
        return DCLICK_Forward;
    }
    if ((pressed & 8) != 0) {
        return DCLICK_Back;
    }
    if ((pressed & 1) != 0) {
        return DCLICK_Left;
    }
    if ((pressed & 2) != 0) {
        return DCLICK_Right;
    }
    return DCLICK_None;
}

private function ObserveDenial(
    float now,
    float dilation,
    Actor.EDoubleClickDir movementPress,
    Actor.EDoubleClickDir direction,
    float previousReadyAt,
    bool bDoubleTap)
{
    // The input pass that unlocks the dodge still rejects movement presses.
    if (bDoubleTap && (direction == DCLICK_Done || PreviousDirection == DCLICK_Done)) {
        if (direction == DCLICK_Done) {
            previousReadyAt = Timing.ReadyAt;
        }
        SetFeedback(now, movementPress, FMin(-0.001, (now - previousReadyAt)/dilation));
    } else if ((bDoubleTap && direction == DCLICK_Active) || (bWasFalling && PreviousDirection == movementPress)) {
        // A dodge is still active or the engine tried a wall dodge without producing one.
        SetFeedback(now, movementPress, -0.001);
    }
}

private function SetFeedback(float now, byte direction, float delta)
{
    Timing.EventAt = now;
    Timing.EventDirection = direction;
    Timing.Delta = delta;
    PendingSuccessDirection = 0;
}

static final function byte GetWallDodgeDirections(Pawn pawn)
{
    local rotator yaw;
    local vector forward, right, up;
    local byte directions;

    yaw.Yaw = pawn.Rotation.Yaw;
    GetAxes(yaw, forward, right, up);
    // xPawn.Dodge traces toward the wall, opposite the direction the player taps.
    if (HasDodgeWall(pawn, right)) {
        directions = directions | 1;
    }
    if (HasDodgeWall(pawn, -right)) {
        directions = directions | 2;
    }
    if (HasDodgeWall(pawn, -forward)) {
        directions = directions | 4;
    }
    if (HasDodgeWall(pawn, forward)) {
        directions = directions | 8;
    }
    return directions;
}

private static function bool HasDodgeWall(Pawn pawn, vector wallDirection)
{
    local vector start, hitLocation, hitNormal;
    local Actor hit;

    start = pawn.Location - pawn.CollisionHeight*vect(0,0,1) + wallDirection*pawn.CollisionRadius;
    hit = pawn.Trace(hitLocation, hitNormal, start + wallDirection*32.0, start, false, vect(1,1,1));
    return hit != none && (hit.bWorldGeometry || Mover(hit) != none);
}

final function bool BuildNetworkUpdate(LevelInfo level, out int packed, out int deltaMilliseconds)
{
    local float now, dilation, eventLifetime;
    local int cooldown, age;
    local byte direction;
    local bool bRecovery, bChanged;

    if (Timing.SourcePawn == none || level.Pauser != none) {
        return false;
    }

    now = level.TimeSeconds;
    if (now < NextSendAt) {
        return false;
    }
    dilation = FMax(0.01, level.TimeDilation);
    bRecovery = Timing.ReadyAt > 0.0 && now - Timing.ReadyAt < RecoveryFade*dilation;
    if (Timing.EventDirection != 0) {
        eventLifetime = TimingFade;
        if (Timing.Delta < 0.0) {
            eventLifetime = DenialHoldTime + DenialFadeTime;
        }
        if (now - Timing.EventAt < eventLifetime*dilation) {
            direction = Timing.EventDirection;
        }
    }
    bChanged = Timing.WallDirections != LastSentWalls || bRecovery != bSentRecovery
        || Timing.bDodgeInProgress != bSentDodgeInProgress
        || direction != LastSentDirection
        || (direction != 0 && Timing.EventAt != LastSentEventAt);
    if (!bChanged && ((Timing.WallDirections == 0 && !bRecovery && !Timing.bDodgeInProgress && direction == 0)
        || now < NextRefreshAt)) {
        return false;
    }

    if (bRecovery) {
        cooldown = 128 + Clamp(Round((Timing.ReadyAt - now)*100.0/dilation), -127, 127);
    }
    if (direction != 0) {
        age = Clamp(Round((now - Timing.EventAt)*100.0/dilation), 0, 127);
        deltaMilliseconds = Round(FClamp(Timing.Delta, -1.0, 3600.0)*1000.0);
        if (Timing.Delta < 0.0) {
            deltaMilliseconds = Min(-1, deltaMilliseconds);
        }
    }
    packed = int(Timing.WallDirections) | (cooldown << 4) | (int(direction) << 12) | (age << 15);
    if (Timing.bDodgeInProgress) {
        packed = packed | (1 << 22);
    }
    LastSentWalls = Timing.WallDirections;
    bSentRecovery = bRecovery;
    bSentDodgeInProgress = Timing.bDodgeInProgress;
    LastSentDirection = direction;
    LastSentEventAt = Timing.EventAt;
    NextSendAt = now + 0.10*dilation;
    NextRefreshAt = now + 0.20*dilation;
    return true;
}

static final function UnpackTiming(
    Pawn sourcePawn,
    int packed,
    int deltaMilliseconds,
    out sDodgeTiming timing)
{
    local float now, dilation;
    local int cooldown;
    local sDodgeTiming received;

    if (packed != 0) {
        now = sourcePawn.Level.TimeSeconds;
        dilation = FMax(0.01, sourcePawn.Level.TimeDilation);
        cooldown = (packed >> 4) & 255;
        received.SourcePawn = sourcePawn;
        received.WallDirections = byte(packed & 15);
        received.StatusExpiresAt = now + StatusLifetime*dilation;
        received.bDodgeInProgress = (packed & (1 << 22)) != 0;
        if (cooldown != 0) {
            received.ReadyAt = now + float(cooldown - 128)*0.01*dilation;
        }
        received.EventDirection = byte((packed >> 12) & 7);
        received.EventAt = now - float((packed >> 15) & 127)*0.01*dilation;
        received.Delta = float(deltaMilliseconds)*0.001;
        if (((packed >> 23) & 3) != 0) {
            received.Delta = FMin(-0.001, received.Delta);
        }
    }
    timing = received;
}

defaultproperties
{
    DodgeLockout=0.35
    DodgeInputRate=1.1
    RecoveryFade=0.12
    TimingFade=0.85
    DenialHoldTime=0.30
    DenialFadeTime=0.40
}
