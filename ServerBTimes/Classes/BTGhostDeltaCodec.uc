// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGhostDeltaCodec extends Object
    abstract;

const BlockSize = 32;
const MinDelta = -8388608;
const MaxDelta = 8388607;
const MinDeltaBase = -2139095040;
const MaxDeltaBase = 2139095040;

// Each header packs three base-five modes: unchanged, one to three signed bytes, or a literal.
struct sPositionDeltas
{
    var int Count;
    var array<int> ByteOffsets, LiteralOffsets;
    var array<float> Literals;
    var array<byte> Bytes;
};

struct sRotationDeltas
{
    var int Count;
    var array<int> ByteOffsets;
    var array<byte> Bytes;
};

struct sPositionCursor
{
    var bool bReady;
    var int Index, ByteOffset, LiteralOffset;
    var vector Value, Previous;
};

struct sRotationCursor
{
    var bool bReady;
    var int Index, ByteOffset;
    var rotator Value;
};

static final function WritePosition(out sPositionDeltas data, out sPositionCursor cursor, vector value)
{
    local int header, xMode, yMode, zMode;
    local vector prediction;

    if (data.Count % BlockSize == 0) {
        data.ByteOffsets[data.ByteOffsets.Length] = data.Bytes.Length;
        data.LiteralOffsets[data.LiteralOffsets.Length] = data.Literals.Length;
        data.Literals[data.Literals.Length] = value.X;
        data.Literals[data.Literals.Length] = value.Y;
        data.Literals[data.Literals.Length] = value.Z;
        cursor.Previous = value;
    } else {
        // Predict from the last two samples. The first delta in a block predicts no movement.
        prediction = cursor.Value + (cursor.Value - cursor.Previous);
        header = data.Bytes.Length;
        data.Bytes.Length = header + 1;
        xMode = WritePositionComponent(data, value.X, prediction.X);
        yMode = WritePositionComponent(data, value.Y, prediction.Y);
        zMode = WritePositionComponent(data, value.Z, prediction.Z);
        data.Bytes[header] = byte(xMode + 5*yMode + 25*zMode);
        cursor.Previous = cursor.Value;
    }
    cursor.Value = value;
    ++data.Count;
}

static final function WriteRotation(out sRotationDeltas data, out sRotationCursor cursor, rotator value)
{
    local int header, pitchMode, yawMode, rollMode;

    if (data.Count % BlockSize == 0) {
        data.ByteOffsets[data.ByteOffsets.Length] = data.Bytes.Length;
        WriteInt(data.Bytes, value.Pitch, 4);
        WriteInt(data.Bytes, value.Yaw, 4);
        WriteInt(data.Bytes, value.Roll, 4);
    } else {
        header = data.Bytes.Length;
        data.Bytes.Length = header + 1;
        pitchMode = WriteRotationComponent(data.Bytes, value.Pitch, cursor.Value.Pitch);
        yawMode = WriteRotationComponent(data.Bytes, value.Yaw, cursor.Value.Yaw);
        rollMode = WriteRotationComponent(data.Bytes, value.Roll, cursor.Value.Roll);
        data.Bytes[header] = byte(pitchMode + 5*yawMode + 25*rollMode);
    }
    cursor.Value = value;
    ++data.Count;
}

static final function vector ReadPosition(out sPositionDeltas data, out sPositionCursor cursor, int index)
{
    local int block, header;
    local vector prediction, value;

    block = index/BlockSize;
    if (!cursor.bReady || cursor.Index > index || cursor.Index/BlockSize != block) {
        cursor.Index = block*BlockSize;
        cursor.ByteOffset = data.ByteOffsets[block];
        cursor.LiteralOffset = data.LiteralOffsets[block];
        cursor.Value.X = data.Literals[cursor.LiteralOffset++];
        cursor.Value.Y = data.Literals[cursor.LiteralOffset++];
        cursor.Value.Z = data.Literals[cursor.LiteralOffset++];
        cursor.Previous = cursor.Value;
        cursor.bReady = true;
    }

    while (cursor.Index < index) {
        prediction = cursor.Value + (cursor.Value - cursor.Previous);
        header = data.Bytes[cursor.ByteOffset++];
        value.X = ReadPositionComponent(data, cursor, prediction.X, header % 5);
        value.Y = ReadPositionComponent(data, cursor, prediction.Y, (header/5) % 5);
        value.Z = ReadPositionComponent(data, cursor, prediction.Z, header/25);
        cursor.Previous = cursor.Value;
        cursor.Value = value;
        ++cursor.Index;
    }
    return cursor.Value;
}

static final function rotator ReadRotation(out sRotationDeltas data, out sRotationCursor cursor, int index)
{
    local int block, header;

    block = index/BlockSize;
    if (!cursor.bReady || cursor.Index > index || cursor.Index/BlockSize != block) {
        cursor.Index = block*BlockSize;
        cursor.ByteOffset = data.ByteOffsets[block];
        cursor.Value.Pitch = ReadInt(data.Bytes, cursor.ByteOffset, 4);
        cursor.Value.Yaw = ReadInt(data.Bytes, cursor.ByteOffset, 4);
        cursor.Value.Roll = ReadInt(data.Bytes, cursor.ByteOffset, 4);
        cursor.bReady = true;
    }

    while (cursor.Index < index) {
        header = data.Bytes[cursor.ByteOffset++];
        cursor.Value.Pitch = ReadRotationComponent(data.Bytes, cursor.ByteOffset, cursor.Value.Pitch, header % 5);
        cursor.Value.Yaw = ReadRotationComponent(data.Bytes, cursor.ByteOffset, cursor.Value.Yaw, (header/5) % 5);
        cursor.Value.Roll = ReadRotationComponent(data.Bytes, cursor.ByteOffset, cursor.Value.Roll, header/25);
        ++cursor.Index;
    }
    return cursor.Value;
}

private static final function int WritePositionComponent(out sPositionDeltas data, float value, float prediction)
{
    local float scale, scaledDelta;
    local int delta, width;

    // Keep literal zero so either sign of zero survives the round trip.
    if (value != 0.0) {
        if (value == prediction) {
            return 0;
        }
        scale = GetPositionScale(prediction);
        scaledDelta = (value - prediction)*scale;
        if (scaledDelta >= float(MinDelta) && scaledDelta <= float(MaxDelta)) {
            delta = Round(scaledDelta);
            // Write a delta only when the decoder reconstructs the original float exactly.
            if (prediction + float(delta)/scale == value) {
                width = GetDeltaWidth(delta);
                WriteInt(data.Bytes, delta, width);
                return width;
            }
        }
    }
    data.Literals[data.Literals.Length] = value;
    return 4;
}

private static final function float ReadPositionComponent(
    out sPositionDeltas data, out sPositionCursor cursor, float prediction, int width)
{
    if (width == 4) {
        return data.Literals[cursor.LiteralOffset++];
    }
    if (width == 0) {
        return prediction;
    }
    return prediction + float(ReadInt(data.Bytes, cursor.ByteOffset, width))/GetPositionScale(prediction);
}

private static final function float GetPositionScale(float prediction)
{
    local float magnitude, scale;

    // Choose a power-of-two grid near the spacing of floats around the prediction.
    magnitude = Abs(prediction);
    scale = 8388608.0;
    if (magnitude >= 65536.0) {
        magnitude *= 0.0000152587890625;
        scale *= 0.0000152587890625;
    }
    if (magnitude >= 256.0) {
        magnitude *= 0.00390625;
        scale *= 0.00390625;
    }
    if (magnitude >= 16.0) {
        magnitude *= 0.0625;
        scale *= 0.0625;
    }
    if (magnitude >= 4.0) {
        magnitude *= 0.25;
        scale *= 0.25;
    }
    if (magnitude >= 2.0) {
        scale *= 0.5;
    }
    return scale;
}

private static final function int WriteRotationComponent(out array<byte> bytes, int value, int previous)
{
    local int delta, width;

    if (value == previous) {
        return 0;
    }
    if (previous >= MinDeltaBase && previous <= MaxDeltaBase
        && value >= previous + MinDelta && value <= previous + MaxDelta) {
        delta = value - previous;
        width = GetDeltaWidth(delta);
        WriteInt(bytes, delta, width);
        return width;
    }
    WriteInt(bytes, value, 4);
    return 4;
}

private static final function int ReadRotationComponent(out array<byte> bytes, out int offset, int previous, int width)
{
    local int value;

    value = ReadInt(bytes, offset, width);
    if (width == 4) {
        return value;
    }
    return previous + value;
}

private static final function int GetDeltaWidth(int value)
{
    if (value == 0) {
        return 0;
    }
    if (value >= -128 && value <= 127) {
        return 1;
    }
    if (value >= -32768 && value <= 32767) {
        return 2;
    }
    return 3;
}

private static final function WriteInt(out array<byte> bytes, int value, int width)
{
    local int shift;

    for (shift = 0; shift < width*8; shift += 8) {
        bytes[bytes.Length] = byte(value >>> shift);
    }
}

private static final function int ReadInt(out array<byte> bytes, out int offset, int width)
{
    local int shift, value;

    if (width == 0) {
        return 0;
    }
    for (shift = 0; shift < width*8; shift += 8) {
        value = value | (int(bytes[offset++]) << shift);
    }
    if (width < 4 && (value & (1 << (shift - 1))) != 0) {
        value = value | (-1 << shift);
    }
    return value;
}
