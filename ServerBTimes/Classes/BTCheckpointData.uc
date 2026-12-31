// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTCheckpointData extends Object;

struct CheckpointSnapshot
{
    var int Health, Shield, Objectives, FinalObjective;

    var array<Class<Weapon> > Weapons;
    var array<int> PrimaryAmmo, SecondaryAmmo;
    var Class<Weapon> SelectedWeapon;

    var array<string> Keys;
    var Class<Inventory> KeyClass; // All keys are presumed to share one class.

    var Vector Location, Velocity, Acceleration;
    var Rotator Rotation;
    var Actor.EPhysics Physics;

    var float ElapsedTime;
    var int RecordedFrameCount, UseLimit;
    var bool bPlayerSet, bGhostCheckpoint;
    // Older snapshots use the standing spawn path.
    var bool bMapSpawnCrouched;
};

struct CheckpointState
{
    var array<CheckpointSnapshot> History;
    var int Current, Uses, CurrentUses;
    var bool bPractice;
    var int FirstSnapshotId;
};

struct SavedCheckpoint
{
    var string PlayerGuid, LevelName;
    var CheckpointState State;
    var string DraftPackageName;
};

var array<SavedCheckpoint> SavedRuns;
