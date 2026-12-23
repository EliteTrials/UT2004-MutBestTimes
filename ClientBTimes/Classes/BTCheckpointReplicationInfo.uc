//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTCheckpointReplicationInfo extends ReplicationInfo
    notplaceable;

const CheckpointHistoryRadius=96;

var bool bCheckpointHasLocation, bMapCheckpoint;
var bool bCheckpointHistoryEnabled;
var vector CheckpointLocation;
var int CheckpointUses, CheckpointLivesRemaining;
var int CheckpointNumber;
var bool bCheckpointPractice;
var bool bCheckpointWillRespawn;
var bool bSpawnedAtCheckpoint;
var bool bCheckpointRecoveryAvailable;
var vector CheckpointRecoveryStart;

replication
{
    reliable if (bNetInitial || bNetDirty)
        bCheckpointHasLocation, CheckpointLivesRemaining, bCheckpointWillRespawn;
    reliable if (bNetOwner && (bNetInitial || bNetDirty))
        bCheckpointRecoveryAvailable, CheckpointRecoveryStart;

    reliable if (bNetOwner || (Level.ReplicationViewer != none
        && Level.ReplicationViewer != Owner && PlayerController(Owner) != none
        && Level.ReplicationViewTarget == PlayerController(Owner).Pawn))
        bMapCheckpoint, bCheckpointHistoryEnabled, CheckpointLocation, CheckpointUses,
        CheckpointNumber, bCheckpointPractice, bSpawnedAtCheckpoint;
}

final simulated function bool IsNearCheckpointHistory(Pawn playerPawn)
{
    return bCheckpointHistoryEnabled && (IsNearCheckpoint(playerPawn)
        || (bCheckpointRecoveryAvailable && playerPawn != none && playerPawn.Health > 0
            && playerPawn.Controller == Owner && VSize(playerPawn.Location - CheckpointRecoveryStart) <= CheckpointHistoryRadius));
}

final simulated function bool IsNearCheckpoint(Pawn playerPawn)
{
    return bCheckpointHasLocation && playerPawn != none && playerPawn.Health > 0
        && playerPawn.Controller == Owner
        && VSize(playerPawn.Location - CheckpointLocation) <= CheckpointHistoryRadius;
}

defaultproperties
{
    CheckpointLivesRemaining=-1
    bAlwaysRelevant=True
    NetUpdateFrequency=2.0
}
