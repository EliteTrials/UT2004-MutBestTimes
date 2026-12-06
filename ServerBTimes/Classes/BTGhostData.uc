//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe and Marco Hulden. All Rights Reserved.
//=============================================================================
class BTGhostData extends Object;

// Data structure changelog:
//      Version 6:
//          Stores move indices and changed-only velocity, acceleration, and rotation values.
//      Version 7:
//          Adds a timestamped event stream over indexed movement samples.
const Version = 7;
const IndexedMoveVersion = 6;
const FrameBufferGrowth = 256;
const EventIndexMask = 0x00FFFFFF;
const PhysicsCrouchBit = 0x100;

// Legacy rotation format used by ghost data versions 1 through 5.
// Used to be stored in a .ini file, so variable names had to be compact
// -- and were kept as-is to port .ini based ghosts to .uvx
struct sTinyRot
{
    var byte
        Y,                                                                      // Yaw
        P;                                                                      // Pitch
};

// Keep the original type name and layout so legacy MO properties remain loadable.
struct sMovesDataType
{
    var Vector
        P,                                                                      // Position
        V,                                                                      // Velocity
        A;                                                                      // Acceleration

    var sTinyRot R;                                                             // ViewRotation
    var int H;                                                                  // Health
};

struct sGhostMoveDataType
{
    var Vector P;                                                               // Position changes are usually unique per sample.
    // Rotator is serialized as three tagless ints: Pitch=velocity, Yaw=acceleration, Roll=rotation.
    var Rotator ChannelIndices;
    var int H;                                                                  // Health remains inline; indexing costs as much as the value.
};

struct sGhostFrameDataType
{
    var Vector Location, Velocity, Acceleration;
    var Rotator Rotation;
    var int Health;
};

// The ordinal is part of the on-disk format. Add new types at the end.
enum EMoveDeltaFrameType
{
    FT_Spawn,
    FT_Move,
    FT_HealthChange,
    FT_PhysicsChange,
    FT_EnterVehicle,
    FT_ExitVehicle,
    FT_SwitchWeapon,
    FT_BehindView,
    FT_Jump,
    FT_Dodge,
    FT_DoubleJump,
    FT_Fire,
    FT_Died
};

struct sGhostHealthFrame
{
    var int Health;
    var float Shield;
};

struct sGhostJumpFrame
{
    var float Timing;
    var bool bEdgeJump;
};

struct sGhostDodgeFrame
{
    var float Timing;
    var int Direction;
};

struct sGhostTimelineData
{
    // Seconds since recording began. Equal timestamps execute in insertion order.
    var array<float> Deltas;
    // High byte is the type. The low 24 bits hold an array index or an inline value.
    var array<int> PackedIndices;
    var array<sGhostHealthFrame> HealthFrames;
    var array<sGhostJumpFrame> JumpFrames;
    var array<sGhostDodgeFrame> DodgeFrames;
    // Weapon index zero means unarmed. Vehicle indices are zero-based.
    var array<string> WeaponClasses, VehicleClasses;
};

// Legacy frames stay in MO so pre-v6 packages can still be loaded and converted.
var array<sMovesDataType> MO "LegacyMoves";
var int UsedGhostFPS "SampleInterval";

/** What version this object was saved in. */
var int DataVersion "SavedDataVersion";

/** Player's GUID. */
var string PLID "PlayerGuid";

// (Version 6+) The id of the player that this ghost was recorded for,
// -- we can reconstruct this from the guid, but not if the login were to become tied to a discord auth instead.
var int PlayerId;

// (Version 6+) The id of the map at the time of this recorded ghost.
var int MapId;

// (Version 6+) The name of the map at the time of this recorded ghost.
var string MapName;

// (Version 6+) The record time when this ghost was recorded.
var float PlayerRecordTime;

// (Version 6+) One-based slot in the map's personal-record list when saved.
var int RecordId;

// Unix timestamp in seconds.
var int RecordDate;

// (Version 6+) Unique ghost-file identity, separate from the owner's PLID.
var string GhostId;

/** The amount of time after the start of the game that this ghost began to record. */
var float RelativeStartTime;

// (Version 6+)
var array<sGhostMoveDataType> Moves;
var array<Vector> VelocityFrames, AccelerationFrames;
var array<Rotator> RotationFrames;

// (Version 6+) The final delta move to represent the last move of an uneven interval.
var sGhostMoveDataType DeltaMove;
var bool bHasDeltaMove;
var sGhostTimelineData Timeline;

var transient rotator RelativeSpawnDir;
var transient bool bIsDirty;
var private transient array<float> MoveTimes;
var private transient array<int> StateEventIndices;
var private transient bool bTimelineCached;

final function vector GetStartLocation()
{
    local sGhostFrameDataType move;

    if (GetMoveCount() == 0) {
        return vect(0, 0, 0);
    }

    GetMoveData(0, move);
    return move.Location;
}

final function GetFrame(int frameIndex, out vector location, out rotator rotation, vector spawnOffset)
{
    local sGhostFrameDataType move;

    GetMoveData(frameIndex, move);
    location = move.Location + spawnOffset;
    rotation = move.Rotation;
}

final function int GetMoveCount()
{
    if (DataVersion >= IndexedMoveVersion) {
        return Moves.Length;
    }

    return MO.Length;
}

final function GetMoveData(int frameIndex, out sGhostFrameDataType move)
{
    local sGhostMoveDataType indexedMove;

    if (DataVersion >= IndexedMoveVersion) {
        indexedMove = Moves[frameIndex];
        move.Location = indexedMove.P;
        move.Velocity = VelocityFrames[indexedMove.ChannelIndices.Pitch];
        move.Acceleration = AccelerationFrames[indexedMove.ChannelIndices.Yaw];
        move.Rotation = RotationFrames[indexedMove.ChannelIndices.Roll];
        move.Health = indexedMove.H;
        return;
    }

    move.Location = MO[frameIndex].P;
    move.Velocity = MO[frameIndex].V;
    move.Acceleration = MO[frameIndex].A;
    move.Rotation = DecodeLegacyRotation(MO[frameIndex].R);
    move.Health = MO[frameIndex].H;
}

final function bool GetDeltaMoveData(out sGhostFrameDataType move)
{
    if (!bHasDeltaMove || DeltaMove.ChannelIndices.Pitch < 0 || DeltaMove.ChannelIndices.Pitch >= VelocityFrames.Length
        || DeltaMove.ChannelIndices.Yaw < 0 || DeltaMove.ChannelIndices.Yaw >= AccelerationFrames.Length
        || DeltaMove.ChannelIndices.Roll < 0 || DeltaMove.ChannelIndices.Roll >= RotationFrames.Length) {
        return false;
    }

    move.Location = DeltaMove.P;
    move.Velocity = VelocityFrames[DeltaMove.ChannelIndices.Pitch];
    move.Acceleration = AccelerationFrames[DeltaMove.ChannelIndices.Yaw];
    move.Rotation = RotationFrames[DeltaMove.ChannelIndices.Roll];
    move.Health = DeltaMove.H;
    return true;
}

final function bool UpgradeData()
{
    local int i;
    local int velocityCount, accelerationCount, rotationCount;
    local sGhostFrameDataType move;

    if (DataVersion >= IndexedMoveVersion) {
        return false;
    }

    Moves.Length = 0;
    VelocityFrames.Length = 0;
    AccelerationFrames.Length = 0;
    RotationFrames.Length = 0;
    for (i = 0; i < MO.Length; ++i) {
        GetMoveData(i, move);
        AppendCompressedMove(
            Moves,
            VelocityFrames,
            AccelerationFrames,
            RotationFrames,
            i,
            velocityCount,
            accelerationCount,
            rotationCount,
            move
        );
    }

    Moves.Length = MO.Length;
    VelocityFrames.Length = velocityCount;
    AccelerationFrames.Length = accelerationCount;
    RotationFrames.Length = rotationCount;
    MO.Length = 0;
    DataVersion = IndexedMoveVersion;
    return true;
}

final function int GetEventCount()
{
    if (DataVersion <= IndexedMoveVersion) {
        return 0;
    }
    return Min(Timeline.Deltas.Length, Timeline.PackedIndices.Length);
}

final function bool GetEvent(
    int eventIndex,
    out float timeStamp,
    out EMoveDeltaFrameType type,
    out int index)
{
    local int packed;

    if (eventIndex < 0 || eventIndex >= GetEventCount()) {
        return false;
    }
    packed = Timeline.PackedIndices[eventIndex];
    timeStamp = Timeline.Deltas[eventIndex];
    type = EMoveDeltaFrameType((packed >>> 24) & 255);
    index = packed & EventIndexMask;
    return true;
}

final function float GetLastEventTime()
{
    local int eventCount;

    eventCount = GetEventCount();
    if (eventCount > 0) {
        return Timeline.Deltas[eventCount - 1];
    }
    return 0.0;
}

final function float GetEventTime(int eventIndex)
{
    if (eventIndex >= 0 && eventIndex < GetEventCount()) {
        return Timeline.Deltas[eventIndex];
    }
    return 0.0;
}

final function int GetStateEventCount()
{
    if (!bTimelineCached) {
        CacheTimeline();
    }
    return StateEventIndices.Length;
}

final function int GetStateEventIndex(int stateIndex)
{
    if (stateIndex < 0 || stateIndex >= GetStateEventCount()) {
        return -1;
    }
    return StateEventIndices[stateIndex];
}

final function float GetMoveTime(int frameIndex)
{
    if (DataVersion > IndexedMoveVersion && frameIndex >= 0 && frameIndex < Moves.Length) {
        if (!bTimelineCached) {
            CacheTimeline();
        }
        return MoveTimes[frameIndex];
    }
    return GetSampleTime(frameIndex);
}

private function float GetSampleTime(int frameIndex)
{
    if (UsedGhostFPS > 0) {
        return float(frameIndex)/UsedGhostFPS;
    }
    return 0.0;
}

private function CacheTimeline()
{
    local int i, frameIndex, nextFrame, eventCount, packed;
    local float previousTime;
    local EMoveDeltaFrameType type;

    StateEventIndices.Length = 0;
    MoveTimes.Length = Moves.Length;
    eventCount = GetEventCount();
    for (i = 0; i < eventCount; ++i) {
        packed = Timeline.PackedIndices[i];
        type = EMoveDeltaFrameType(packed >>> 24);
        if (type != FT_Move) {
            if (type == FT_Spawn || type == FT_Died || type == FT_HealthChange || type == FT_PhysicsChange
                || type == FT_EnterVehicle || type == FT_ExitVehicle || type == FT_SwitchWeapon || type == FT_BehindView) {
                StateEventIndices[StateEventIndices.Length] = i;
            }
            continue;
        }
        frameIndex = packed & EventIndexMask;
        if (frameIndex < nextFrame || frameIndex >= MoveTimes.Length) {
            continue;
        }
        while (nextFrame < frameIndex) {
            previousTime = FClamp(GetSampleTime(nextFrame), previousTime, FMax(previousTime, Timeline.Deltas[i]));
            MoveTimes[nextFrame] = previousTime;
            ++nextFrame;
        }
        previousTime = FMax(previousTime, Timeline.Deltas[i]);
        MoveTimes[nextFrame++] = previousTime;
    }
    while (nextFrame < MoveTimes.Length) {
        MoveTimes[nextFrame] = FMax(previousTime, GetSampleTime(nextFrame));
        ++nextFrame;
    }
    bTimelineCached = true;
}

final function int FindMoveAtTime(float timeStamp)
{
    local int low, high, mid;

    high = GetMoveCount() - 1;
    if (high < 0) {
        return -1;
    }
    while (low < high) {
        mid = (low + high + 1)/2;
        if (GetMoveTime(mid) <= timeStamp) {
            low = mid;
        } else {
            high = mid - 1;
        }
    }
    return low;
}

final function bool AppendEvent(float timeStamp, EMoveDeltaFrameType type, optional int index)
{
    local int eventIndex;

    if (index < 0 || index > EventIndexMask) {
        return false;
    }
    eventIndex = Timeline.Deltas.Length;
    timeStamp = FMax(GetLastEventTime(), timeStamp);
    Timeline.Deltas.Length = eventIndex + 1;
    Timeline.PackedIndices.Length = eventIndex + 1;
    Timeline.Deltas[eventIndex] = timeStamp;
    Timeline.PackedIndices[eventIndex] = (int(type) << 24) | index;
    bTimelineCached = false;
    return true;
}

final function AppendHealth(float timeStamp, int health, float shield)
{
    local int index;

    index = Timeline.HealthFrames.Length;
    if (AppendEvent(timeStamp, FT_HealthChange, index)) {
        Timeline.HealthFrames.Length = index + 1;
        Timeline.HealthFrames[index].Health = health;
        Timeline.HealthFrames[index].Shield = shield;
    }
}

final function AppendWeapon(float timeStamp, string classPath)
{
    local int index;

    if (classPath == "") {
        AppendEvent(timeStamp, FT_SwitchWeapon);
        return;
    }
    index = FindClassPath(Timeline.WeaponClasses, classPath);
    if (AppendEvent(timeStamp, FT_SwitchWeapon, index + 1) && index == Timeline.WeaponClasses.Length) {
        Timeline.WeaponClasses[index] = classPath;
    }
}

final function AppendVehicle(float timeStamp, string classPath)
{
    local int index;

    if (classPath == "") {
        AppendEvent(timeStamp, FT_ExitVehicle);
        return;
    }
    index = FindClassPath(Timeline.VehicleClasses, classPath);
    if (AppendEvent(timeStamp, FT_EnterVehicle, index) && index == Timeline.VehicleClasses.Length) {
        Timeline.VehicleClasses[index] = classPath;
    }
}

private function int FindClassPath(out array<string> classPaths, string classPath)
{
    local int i;

    for (i = 0; i < classPaths.Length; ++i) {
        if (classPaths[i] ~= classPath) {
            break;
        }
    }
    return i;
}

final function AppendJump(float timeStamp, float timing, optional bool bDoubleJump, optional bool bEdgeJump)
{
    local int index;
    local EMoveDeltaFrameType type;

    type = FT_Jump;
    if (bDoubleJump) {
        type = FT_DoubleJump;
    }
    index = Timeline.JumpFrames.Length;
    if (AppendEvent(timeStamp, type, index)) {
        Timeline.JumpFrames.Length = index + 1;
        Timeline.JumpFrames[index].Timing = timing;
        Timeline.JumpFrames[index].bEdgeJump = bEdgeJump;
    }
}

final function AppendDodge(float timeStamp, int direction, float timing)
{
    local int index;

    index = Timeline.DodgeFrames.Length;
    if (AppendEvent(timeStamp, FT_Dodge, index)) {
        Timeline.DodgeFrames.Length = index + 1;
        Timeline.DodgeFrames[index].Direction = direction;
        Timeline.DodgeFrames[index].Timing = timing;
    }
}

final function SetTimeline(out sGhostTimelineData source)
{
    Timeline = source;
    bTimelineCached = false;
}

final function CopyRecordingFrom(BTGhostData source)
{
    MO = source.MO;
    Moves = source.Moves;
    VelocityFrames = source.VelocityFrames;
    AccelerationFrames = source.AccelerationFrames;
    RotationFrames = source.RotationFrames;
    DeltaMove = source.DeltaMove;
    bHasDeltaMove = source.bHasDeltaMove;
    UsedGhostFPS = source.UsedGhostFPS;
    DataVersion = source.DataVersion;
    RelativeStartTime = source.RelativeStartTime;
    SetTimeline(source.Timeline);
}

final function ResetTimeline()
{
    local sGhostTimelineData emptyTimeline;

    SetTimeline(emptyTimeline);
}

final function RestoreTimeline(out sGhostTimelineData source, int frameCount, float sampleRate)
{
    local int i;

    SetTimeline(source);
    TrimTimeline(frameCount);
    if (GetEventCount() == 0 && sampleRate > 0.0) {
        // Checkpoint drafts from v6 have movement samples but no event stream.
        for (i = 0; i < frameCount; ++i) {
            AppendEvent(float(i)/sampleRate, FT_Move, i);
        }
    }
}

final function TrimTimeline(int frameCount)
{
    local int eventIndex, packed, index;

    if (frameCount <= 0) {
        ResetTimeline();
        return;
    }
    for (eventIndex = GetEventCount() - 1; eventIndex >= 0; --eventIndex) {
        packed = Timeline.PackedIndices[eventIndex];
        index = packed & EventIndexMask;
        switch (EMoveDeltaFrameType(packed >>> 24)) {
            case FT_Move:
                if (index < frameCount) {
                    Timeline.Deltas.Length = eventIndex + 1;
                    Timeline.PackedIndices.Length = eventIndex + 1;
                    bTimelineCached = false;
                    return;
                }
                break;

            case FT_HealthChange:
                Timeline.HealthFrames.Length = Min(Timeline.HealthFrames.Length, index);
                break;

            case FT_Jump:
            case FT_DoubleJump:
                Timeline.JumpFrames.Length = Min(Timeline.JumpFrames.Length, index);
                break;

            case FT_Dodge:
                Timeline.DodgeFrames.Length = Min(Timeline.DodgeFrames.Length, index);
                break;
        }
    }
    ResetTimeline();
}

static final function AppendCompressedMove(
    out array<sGhostMoveDataType> moves,
    out array<Vector> velocityFrames,
    out array<Vector> accelerationFrames,
    out array<Rotator> rotationFrames,
    int moveIndex,
    out int velocityCount,
    out int accelerationCount,
    out int rotationCount,
    sGhostFrameDataType frame)
{
    local sGhostMoveDataType indexedMove, previousMove;
    local int bufferLength;

    bufferLength = ((moveIndex + 1 + FrameBufferGrowth - 1) / FrameBufferGrowth) * FrameBufferGrowth;
    if (moves.Length < bufferLength) {
        moves.Length = bufferLength;
    }
    bufferLength = ((velocityCount + 1 + FrameBufferGrowth - 1) / FrameBufferGrowth) * FrameBufferGrowth;
    if (velocityFrames.Length < bufferLength) {
        velocityFrames.Length = bufferLength;
    }
    bufferLength = ((accelerationCount + 1 + FrameBufferGrowth - 1) / FrameBufferGrowth) * FrameBufferGrowth;
    if (accelerationFrames.Length < bufferLength) {
        accelerationFrames.Length = bufferLength;
    }
    bufferLength = ((rotationCount + 1 + FrameBufferGrowth - 1) / FrameBufferGrowth) * FrameBufferGrowth;
    if (rotationFrames.Length < bufferLength) {
        rotationFrames.Length = bufferLength;
    }

    indexedMove.P = frame.Location;
    indexedMove.H = frame.Health;
    if (moveIndex > 0) {
        previousMove = moves[moveIndex - 1];
    }

    if (moveIndex > 0 && SameVector(frame.Velocity, velocityFrames[previousMove.ChannelIndices.Pitch])) {
        indexedMove.ChannelIndices.Pitch = previousMove.ChannelIndices.Pitch;
    } else {
        indexedMove.ChannelIndices.Pitch = velocityCount;
        velocityFrames[velocityCount] = frame.Velocity;
        ++velocityCount;
    }

    if (moveIndex > 0 && SameVector(frame.Acceleration, accelerationFrames[previousMove.ChannelIndices.Yaw])) {
        indexedMove.ChannelIndices.Yaw = previousMove.ChannelIndices.Yaw;
    } else {
        indexedMove.ChannelIndices.Yaw = accelerationCount;
        accelerationFrames[accelerationCount] = frame.Acceleration;
        ++accelerationCount;
    }

    if (moveIndex > 0 && SameRotator(frame.Rotation, rotationFrames[previousMove.ChannelIndices.Roll])) {
        indexedMove.ChannelIndices.Roll = previousMove.ChannelIndices.Roll;
    } else {
        indexedMove.ChannelIndices.Roll = rotationCount;
        rotationFrames[rotationCount] = frame.Rotation;
        ++rotationCount;
    }

    moves[moveIndex] = indexedMove;
}

static final function bool SameVector(vector left, vector right)
{
    return left.X == right.X && left.Y == right.Y && left.Z == right.Z;
}

static final function bool SameRotator(rotator left, rotator right)
{
    return left.Pitch == right.Pitch && left.Yaw == right.Yaw && left.Roll == right.Roll;
}

static final function string MakeCurrentGhostId(string mapName, string playerGuid)
{
    // The current file layout stores one ghost per map and player.
    // Keep this independent from PLID so it can become an opaque ID later.
    return "Ghost:" $ Locs(mapName) $ ":" $ Locs(playerGuid);
}

static final function int GetVelocityFrameCount(array<sGhostMoveDataType> moves, int moveCount)
{
    if (moveCount <= 0) {
        return 0;
    }

    return moves[moveCount - 1].ChannelIndices.Pitch + 1;
}

static final function int GetAccelerationFrameCount(array<sGhostMoveDataType> moves, int moveCount)
{
    if (moveCount <= 0) {
        return 0;
    }

    return moves[moveCount - 1].ChannelIndices.Yaw + 1;
}

static final function int GetRotationFrameCount(array<sGhostMoveDataType> moves, int moveCount)
{
    if (moveCount <= 0) {
        return 0;
    }

    return moves[moveCount - 1].ChannelIndices.Roll + 1;
}

// Decodes rotations from the legacy compressed ghost frame format.
static final function Rotator DecodeLegacyRotation(sTinyRot TR)
{
    local Rotator Rot;

    // Left, Right
    Rot.Yaw = TR.Y*1024;
    Rot.Pitch = TR.P*1024;
    return Rot;
}

final function Init()
{
    DataVersion = Version;
}
