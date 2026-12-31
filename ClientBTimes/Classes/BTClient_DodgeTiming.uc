// Timing formats and stateless helpers; live pawn/input references belong to the owning replication actor.
class BTClient_DodgeTiming extends Object;

const StatusLifetime = 0.40;

var const float DodgeLockout, DodgeInputRate, RecoveryFade, TimingFade, DenialHoldTime, DenialFadeTime;

struct sDodgeTiming
{
    var Pawn SourcePawn;
    var float ReadyAt, EventAt, Delta, Interval, StatusExpiresAt;
    var float CooldownProgress, TapAt, TapTimingAt, TapDelta;
    var byte WallDirections, EventDirection;
    var bool bDodgeInProgress, bHasCooldownProgress, bTapHasTiming, bTapEarly, bTapTimingEarly;
};

static final function float GetStatusLifetime()
{
    return StatusLifetime;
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

static final function UnpackTiming(
    Pawn sourcePawn,
    int packed,
    int deltaMilliseconds,
    int intervalMilliseconds,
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
        received.Interval = float(intervalMilliseconds)*0.001;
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
