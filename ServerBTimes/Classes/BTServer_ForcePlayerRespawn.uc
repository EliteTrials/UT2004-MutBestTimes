// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTServer_ForcePlayerRespawn extends Trigger_ASForcePlayerRespawn
    notplaceable;

event Trigger(Actor other, Pawn eventInstigator)
{
    local Controller player;
    local BTClient_ClientReplication client;
    local BTCheckpointHandler checkpointHandler;

    if (Role != ROLE_Authority || eventInstigator == none || ASGameInfo(Level.Game) == none) {
        return;
    }

    player = eventInstigator.Controller;
    if (player == none || BTGhostController(player) != none || player.PlayerReplicationInfo == none
        || player.PlayerReplicationInfo.bOnlySpectator || player.PlayerReplicationInfo.Team == none
        || !ApprovePlayerTeam(player.PlayerReplicationInfo.Team.TeamIndex)
        || (Constraint == EFTRC_PawnClass && ConstraintPawnClass != none && player.PawnClass != ConstraintPawnClass)) {
        return;
    }

    checkpointHandler = MutBestTimes(Owner).CheckPointHandler;
    if (checkpointHandler != none) {
        client = checkpointHandler.BeginForcedCheckpointRespawn(player);
    }
    super.Trigger(other, eventInstigator);
    if (client != none) {
        client.bForcedCheckpointRespawn = false;
    }
}
