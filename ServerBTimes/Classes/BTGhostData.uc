//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe and Marco Hulden. All Rights Reserved.
//=============================================================================
class BTGhostData extends Object;

// Data structure changelog:
//      Version 6:
//          Stores move indices and changed-only velocity, acceleration, and rotation values.
//          Only used in development so far.
const Version = 6;
const FrameBufferGrowth = 256;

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
    var Vector P, V, A;
    var Rotator R;
    var int H;
};

// blueprint for V7 (We can probably capture a bunch of these from a SavedMove)
enum MoveDeltaFrameType
{
    // Spawned in (received a new pawn)
    FT_Spawn,
    // Position, velocity, accel etc (sGhostMoveDataType)
    FT_Move,
    // And shield etc
    // We also could have a ghost effect here to display this health change, e.g. clone the ghost's mesh and skin, increase size by 1, together with a nice effect will go far!
    FT_HealthChange,
    // Landed, falling, crouched etc
    FT_PhysicsChange,
    // Full path of vehicle, so we can emulate a ghost vehicle and have the ghost possess it
    // And a ghost-skin like look :)
    // Ensure the path of the vehicle class is only stored once into an array of unique vehicle classes used.
    FT_EnterVehicle,
    // Fade out and remove (silent) the ghost vehicle
    FT_ExitVehicle,
    // Full path of the weapon class; we'll have a GhostWeapon that bridges the correct weapon, but overrides world interactable causes.
    // And a ghost-skin like look :)
    // Ensure the path of the weapon class is only stored once into an array of unique weapon classes used.
    FT_SwitchWeapon,
    // Toggled behind view state
    FT_BehindView,
    // Jump event, including jump time
    FT_Jump,
    // DoubleClickDir change, including dodge time (from when it came available)
    FT_Dodge,
    // Double jump and Edge jump event, including jump time
    FT_DoubleJump,
    // Current weapon was fired, a ghost could create a fake ghost version of the weapon firing, one that does not interact with world interactions.
    FT_Fire,
    // Pawn became none
    FT_Died,
    // more???
};

// blueprint for V7
// When timer >= Move[i].Time perform move, even when there are multiple in sequence.
struct sGhostMoveDeltaFrame
{
    // Timestamp relative to the recording start time.
    var float TimeStamp;

    // Compact these as one int?
    // var MoveDeltaFrameType Type;
    // var int Index;
    var int PackedIndex; // Type and Index
};

// sGhostMoveDeltaFrame realized as two arrays to reduce FProperty tag count
var array<float> Deltas;
// Type and Index to frame type.
var array<int> PackedIndices; // Type (1byte) and Index (3byte); must take into consideration max indices length.

// Various arrays, an array for each frame type
// var array<SwitchWeaponFrame> WeaponSwitchFrames;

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

var transient rotator RelativeSpawnDir;
var transient bool bIsDirty;

final function vector GetStartLocation()
{
    local sGhostFrameDataType move;

    if (GetMoveCount() == 0) {
        return vect(0, 0, 0);
    }

    GetMoveData(0, move);
    return move.P;
}

final function GetFrame(int frameIndex, out vector location, out rotator rotation, vector spawnOffset)
{
    local sGhostFrameDataType move;

    GetMoveData(frameIndex, move);
    location = move.P + spawnOffset;
    rotation = move.R;
}

final function int GetMoveCount()
{
    if (DataVersion >= Version) {
        return Moves.Length;
    }

    return MO.Length;
}

final function GetMoveData(int frameIndex, out sGhostFrameDataType move)
{
    local sGhostMoveDataType indexedMove;

    if (DataVersion >= Version) {
        indexedMove = Moves[frameIndex];
        move.P = indexedMove.P;
        move.V = VelocityFrames[indexedMove.ChannelIndices.Pitch];
        move.A = AccelerationFrames[indexedMove.ChannelIndices.Yaw];
        move.R = RotationFrames[indexedMove.ChannelIndices.Roll];
        move.H = indexedMove.H;
        return;
    }

    move.P = MO[frameIndex].P;
    move.V = MO[frameIndex].V;
    move.A = MO[frameIndex].A;
    move.R = DecodeLegacyRotation(MO[frameIndex].R);
    move.H = MO[frameIndex].H;
}

final function bool GetDeltaMoveData(out sGhostFrameDataType move)
{
    if (!bHasDeltaMove || DeltaMove.ChannelIndices.Pitch < 0 || DeltaMove.ChannelIndices.Pitch >= VelocityFrames.Length
        || DeltaMove.ChannelIndices.Yaw < 0 || DeltaMove.ChannelIndices.Yaw >= AccelerationFrames.Length
        || DeltaMove.ChannelIndices.Roll < 0 || DeltaMove.ChannelIndices.Roll >= RotationFrames.Length) {
        return false;
    }

    move.P = DeltaMove.P;
    move.V = VelocityFrames[DeltaMove.ChannelIndices.Pitch];
    move.A = AccelerationFrames[DeltaMove.ChannelIndices.Yaw];
    move.R = RotationFrames[DeltaMove.ChannelIndices.Roll];
    move.H = DeltaMove.H;
    return true;
}

final function bool UpgradeData()
{
    local int i;
    local int velocityCount, accelerationCount, rotationCount;
    local sGhostFrameDataType move;

    if (DataVersion >= Version) {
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
    DataVersion = Version;
    return true;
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

    indexedMove.P = frame.P;
    indexedMove.H = frame.H;
    if (moveIndex > 0) {
        previousMove = moves[moveIndex - 1];
    }

    if (moveIndex > 0 && SameVector(frame.V, velocityFrames[previousMove.ChannelIndices.Pitch])) {
        indexedMove.ChannelIndices.Pitch = previousMove.ChannelIndices.Pitch;
    } else {
        indexedMove.ChannelIndices.Pitch = velocityCount;
        velocityFrames[velocityCount] = frame.V;
        ++velocityCount;
    }

    if (moveIndex > 0 && SameVector(frame.A, accelerationFrames[previousMove.ChannelIndices.Yaw])) {
        indexedMove.ChannelIndices.Yaw = previousMove.ChannelIndices.Yaw;
    } else {
        indexedMove.ChannelIndices.Yaw = accelerationCount;
        accelerationFrames[accelerationCount] = frame.A;
        ++accelerationCount;
    }

    if (moveIndex > 0 && SameRotator(frame.R, rotationFrames[previousMove.ChannelIndices.Roll])) {
        indexedMove.ChannelIndices.Roll = previousMove.ChannelIndices.Roll;
    } else {
        indexedMove.ChannelIndices.Roll = rotationCount;
        rotationFrames[rotationCount] = frame.R;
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
