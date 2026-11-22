//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe and Marco Hulden. All Rights Reserved.
//=============================================================================
class BTGhostData extends Object;

// Data structure changelog:
//      Version 5:
//          Added FramePhysics
const Version = 5;

// Old compression for .ini saving
struct sTinyRot
{
    var byte
        Y,                                                                      // Yaw
        P;                                                                      // Pitch
};

// old data structure, backward compatible when it was still stored using a .ini layout, so hence the layout is COMPACT.
struct sMovesDataType
{
    var Vector
        P,                                                                      // Position
        V,                                                                      // Velocity
        A;                                                                      // Acceleration

    var sTinyRot R;                                                             // ViewRotation
    var int H;                                                                  // Health
};

var array<sMovesDataType> MO;
// Kept separate so saved movement structs from older packages retain their layout.
var array<Actor.EPhysics> FramePhysics;
var int UsedGhostFPS;

/** What version this object was saved in. */
var int DataVersion;

/** Player's GUID. */
var string PLID;

/** The amount of time after the start of the game that this ghost began to record. */
var float RelativeStartTime;

var transient rotator RelativeSpawnDir;
var transient bool bIsDirty;

final function vector GetStartLocation()
{
    if( MO.Length == 0 )
        return vect(0, 0, 0);

    return MO[0].P;
}

final function GetFrame(int frameIndex, out vector location, out rotator rotation, vector spawnOffset)
{
    location = MO[frameIndex].P + spawnOffset;
    rotation = TinyRotToRot( MO[frameIndex].R );
}

/**
 * Plays the next movement for Ghost.
 * Returns true if more moves are available.
 */
final function bool PerformNextMove(out int nextMove, BTClient_Ghost p, vector spawnOffset)
{
    if( MO.Length == 0 )
        nextMove = 0;

    if( nextMove >= MO.Length )
        return false;

    if( p.Health != MO[nextMove].H )
    {
        p.Health = MO[nextMove].H;
        p.bHidden = p.Health <= 0;
    }

    // Pawns don't use pitch!
    p.SetLocation( MO[nextMove].P + spawnOffset );
    p.SetRotation( TinyRotToRot( MO[nextMove].R, true ) );
    p.SetViewRotation( TinyRotToRot(MO[nextMove].R) );
    p.Velocity = MO[nextMove].V;
    if (p.Velocity.Z > 0 && p.Physics == PHYS_Walking) {
        p.SetPhysics(PHYS_Falling);
    }
    p.Acceleration = MO[nextMove].A;
    p.NetUpdateTime = p.Level.TimeSeconds - 1;

    return !(++ nextMove >= MO.Length);
}

// Get the real rotation from the TinyRot
final function Rotator TinyRotToRot( sTinyRot TR, optional bool bIgnorePitch )
{
    local Rotator Rot;

    // Left, Right
    Rot.Yaw = TR.Y*1024;
    // Up, Down
    if( bIgnorePitch )
        return Rot;

    Rot.Pitch = TR.P*1024;
    return Rot;
}

final function Init()
{
    DataVersion = Version;
}
