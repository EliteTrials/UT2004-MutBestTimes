// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGhostSaveCompression extends BTGhostData;

const BucketCount = 4096;
const MaxProbes = 4;
const DeltaSamplesPerTick = 32;
const DeltaPropertyAllowance = 96;

var private array<int> VelocityBuckets, AccelerationBuckets, HealthBuckets;
var private int NextMove, NextEvent, VelocityCount, AccelerationCount, HealthCount;
var private int LastVelocitySource, LastAccelerationSource, VelocityIndex, AccelerationIndex;
var private int NextPackedMove;
var private bool bVelocityInOrder, bAccelerationInOrder, bRotationInOrder, bPacking;
var private BTGhostDeltaCodec.sPositionCursor PositionWriter;
var private BTGhostDeltaCodec.sRotationCursor RotationWriter;

final function Initialize(BTGhostRecorder recorder)
{
    Moves.Length = recorder.FrameCount;
    VelocityFrames.Length = recorder.VelocityFrameCount;
    AccelerationFrames.Length = recorder.AccelerationFrameCount;
    RotationFrames.Length = recorder.RotationFrameCount;
    VelocityBuckets.Length = BucketCount;
    AccelerationBuckets.Length = BucketCount;
    HealthBuckets.Length = BucketCount;
    LastVelocitySource = -1;
    LastAccelerationSource = -1;
    bVelocityInOrder = true;
    bAccelerationInOrder = true;
    bRotationInOrder = true;
    SetTimeline(recorder.Timeline.Timeline);
}

final function bool CopyBatch(BTGhostRecorder recorder, int moveBudget, int eventBudget)
{
    local int last, packed, sourceIndex;
    local sGhostMoveDataType move;

    if (bPacking) {
        return Moves.Length == 0 || PackMoveBatch();
    }

    last = Min(NextMove + moveBudget, Moves.Length);
    while (NextMove < last) {
        move = recorder.Frames[NextMove];
        sourceIndex = move.ChannelIndices.Pitch;
        if (sourceIndex != LastVelocitySource) {
            LastVelocitySource = sourceIndex;
            VelocityIndex = InternVector(recorder.VelocityFrames[sourceIndex], VelocityFrames, VelocityBuckets, VelocityCount);
        }
        sourceIndex = move.ChannelIndices.Yaw;
        if (sourceIndex != LastAccelerationSource) {
            LastAccelerationSource = sourceIndex;
            AccelerationIndex = InternVector(
                recorder.AccelerationFrames[sourceIndex], AccelerationFrames, AccelerationBuckets, AccelerationCount);
        }
        sourceIndex = move.ChannelIndices.Roll;
        RotationFrames[sourceIndex] = recorder.RotationFrames[sourceIndex];
        bVelocityInOrder = bVelocityInOrder && VelocityIndex == NextMove;
        bAccelerationInOrder = bAccelerationInOrder && AccelerationIndex == NextMove;
        bRotationInOrder = bRotationInOrder && sourceIndex == NextMove;
        move.ChannelIndices.Pitch = VelocityIndex;
        move.ChannelIndices.Yaw = AccelerationIndex;
        Moves[NextMove] = move;
        ++NextMove;
    }

    last = Min(NextEvent + eventBudget, Timeline.PackedIndices.Length);
    while (NextEvent < last) {
        packed = Timeline.PackedIndices[NextEvent];
        if (EMoveDeltaFrameType(packed >>> 24) == FT_HealthChange) {
            sourceIndex = packed & EventIndexMask;
            Timeline.PackedIndices[NextEvent] = (packed & ~EventIndexMask)
                | InternHealth(recorder.Timeline.Timeline.HealthFrames[sourceIndex]);
        }
        ++NextEvent;
    }

    if (NextMove < Moves.Length || NextEvent < Timeline.PackedIndices.Length) {
        return false;
    }

    VelocityFrames.Length = VelocityCount;
    AccelerationFrames.Length = AccelerationCount;
    Timeline.HealthFrames.Length = HealthCount;
    InitPackedMoves(Moves.Length, bVelocityInOrder, bAccelerationInOrder, bRotationInOrder);
    bPacking = true;
    return PackMoveBatch();
}

private final function bool PackMoveBatch()
{
    local int last;

    last = Min(NextPackedMove + DeltaSamplesPerTick, Moves.Length);
    while (NextPackedMove < last) {
        WritePackedMove(NextPackedMove, Moves[NextPackedMove]);
        class'BTGhostDeltaCodec'.static.WritePosition(DeltaPositions, PositionWriter, Moves[NextPackedMove].P);
        ++NextPackedMove;
    }
    last = Min(DeltaRotations.Count + DeltaSamplesPerTick, RotationFrames.Length);
    while (DeltaRotations.Count < last) {
        class'BTGhostDeltaCodec'.static.WriteRotation(DeltaRotations, RotationWriter, RotationFrames[DeltaRotations.Count]);
    }
    if (NextPackedMove < Moves.Length || DeltaRotations.Count < RotationFrames.Length) {
        return false;
    }

    Moves.Length = 0;
    KeepSmallerDeltaChannels();
    return true;
}

private final function KeepSmallerDeltaChannels()
{
    local BTGhostDeltaCodec.sPositionDeltas emptyPositions;
    local BTGhostDeltaCodec.sRotationDeltas emptyRotations;
    local int positionBytes, rotationBytes;

    positionBytes = DeltaPositions.Bytes.Length
        + 4*(DeltaPositions.ByteOffsets.Length + DeltaPositions.LiteralOffsets.Length + DeltaPositions.Literals.Length);
    rotationBytes = DeltaRotations.Bytes.Length + 4*DeltaRotations.ByteOffsets.Length;
    // Include room for the package's additional property tags before choosing a delta channel.
    if (positionBytes + DeltaPropertyAllowance < PackedMoveLocations.Length*12) {
        PackedMoveLocations.Length = 0;
    } else {
        DeltaPositions = emptyPositions;
    }
    if (rotationBytes + DeltaPropertyAllowance < RotationFrames.Length*12) {
        RotationFrames.Length = 0;
    } else {
        DeltaRotations = emptyRotations;
    }
}

private static final function int InternVector(
    vector value, out array<Vector> values, out array<int> buckets, out int count)
{
    local int first, slot, probe, index;

    first = ((int(value.X*8.0)*73) ^ (int(value.Y*8.0)*151) ^ (int(value.Z*8.0)*199)) & (BucketCount - 1);
    for (probe = 0; probe < MaxProbes; ++probe) {
        slot = (first + probe) & (BucketCount - 1);
        index = buckets[slot] - 1;
        if (index < 0) {
            first = slot;
            break;
        }
        if (SameVector(values[index], value)) {
            return index;
        }
    }
    // A crowded bucket can evict a lookup entry. Already assigned indices remain valid.
    index = count++;
    values[index] = value;
    buckets[first] = index + 1;
    return index;
}

private final function int InternHealth(sGhostHealthFrame value)
{
    local int first, slot, probe, index;

    first = ((value.Health*73) ^ (int(value.Shield*16.0)*151)) & (BucketCount - 1);
    for (probe = 0; probe < MaxProbes; ++probe) {
        slot = (first + probe) & (BucketCount - 1);
        index = HealthBuckets[slot] - 1;
        if (index < 0) {
            first = slot;
            break;
        }
        if (Timeline.HealthFrames[index].Health == value.Health && Timeline.HealthFrames[index].Shield == value.Shield) {
            return index;
        }
    }
    index = HealthCount++;
    Timeline.HealthFrames[index] = value;
    HealthBuckets[first] = index + 1;
    return index;
}
