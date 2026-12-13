//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTRoundSession extends Info
    dependson(BTStructs);

struct sRoundPlayer
{
    var int PlayerId, PlayerIndex;
    var int Score, Objectives, FinalObjectives, TeamIndex;
    var int CheckpointUses;
    var bool bDisconnected, bPractice, bUsedCheckpoint;
};

var private MutBestTimes BT;
var private array<sRoundPlayer> Players;
var private bool bCheckpointRound, bRegularCompletionSubmitted;

final function Initialize(MutBestTimes mutator)
{
    BT = mutator;
}

final function bool IsCheckpointRound()
{
    return bCheckpointRound;
}

final function bool TryClaimRegularCompletion()
{
    if (bRegularCompletionSubmitted) {
        return false;
    }

    bRegularCompletionSubmitted = true;
    return true;
}

final function int GetCheckpointUses(int playerId)
{
    local int i;

    i = FindPlayer(playerId);
    if (i >= 0) {
        return Players[i].CheckpointUses;
    }

    return 0;
}

final function RecordCheckpointRespawn(BTClient_ClientReplication client)
{
    local int i;

    i = FindOrCreatePlayer(client);
    ++Players[i].CheckpointUses;
    Players[i].bUsedCheckpoint = true;
    bCheckpointRound = true;
}

final function RecordCheckpointObjective(BTClient_ClientReplication client)
{
    if (client.bCheckpointLivesSpawn) {
        bCheckpointRound = true;
        RecordCheckpointRespawnObjective(client.PlayerId);
    }
}

final function RecordObjective(PlayerController player)
{
    CapturePlayer(player);
}

final function RecordPlayerDisconnected(PlayerController player)
{
    local BTClient_ClientReplication client;
    local int i;

    CapturePlayer(player);
    client = BT.GetRep(player);
    if (client == none || client.PlayerId <= 0) {
        return;
    }
    i = FindPlayer(client.PlayerId);
    if (i >= 0) {
        Players[i].bDisconnected = true;
    }
}

final function RestorePlayerSession(PlayerController player, int playerId)
{
    local int i;

    i = FindPlayer(playerId);
    if (i < 0) {
        CapturePlayer(player);
        return;
    }

    player.PlayerReplicationInfo.Score = Players[i].Score;
    ASPlayerReplicationInfo(player.PlayerReplicationInfo).DisabledObjectivesCount = Players[i].Objectives;
    ASPlayerReplicationInfo(player.PlayerReplicationInfo).DisabledFinalObjective = Players[i].FinalObjectives;
    Players[i].PlayerIndex = BT.GetRep(player).PlayerIndex;
    if (player.PlayerReplicationInfo.Team != none) {
        Players[i].TeamIndex = player.PlayerReplicationInfo.Team.TeamIndex;
    }
    Players[i].bDisconnected = false;
    Players[i].bPractice = BT.CheckPointHandler != none && BT.CheckPointHandler.IsCheckpointPractice(player);
}

final function array<BTStructs.sPlayerReference> GetBestPlayers(optional PlayerController finalScorer)
{
    local Controller controller;
    local PlayerController player;
    local BTClient_ClientReplication client;
    local BTStructs.sPlayerReference temp;
    local array<BTStructs.sPlayerReference> contributors;
    local int i, j, maximum, finalPlayerId;

    for (controller = BT.Level.ControllerList; controller != none; controller = controller.NextController) {
        player = PlayerController(controller);
        if (player == none || player.PlayerReplicationInfo == none || player.PlayerReplicationInfo.bBot
            || !player.bIsPlayer) {
            continue;
        }

        CapturePlayer(player);
    }

    if (finalScorer != none && finalScorer.PlayerReplicationInfo != none) {
        client = BT.GetRep(finalScorer);
        if (client != none) {
            finalPlayerId = client.PlayerId;
        }
        CapturePlayer(finalScorer);
    }

    for (i = 0; i < Players.Length; ++i) {
        if (Players[i].bPractice
            || (Players[i].Objectives <= 0 && Players[i].FinalObjectives <= 0
                && Players[i].PlayerId != finalPlayerId)) {
            continue;
        }

        temp.Player = BT.FindControllerByPlayerIndex(Players[i].PlayerIndex, client);
        temp.PlayerIndex = Players[i].PlayerIndex;
        temp.PlayerId = Players[i].PlayerId;
        temp.Objectives = Players[i].Objectives;
        temp.FinalObjectives = Players[i].FinalObjectives;
        temp.CheckpointUses = Players[i].CheckpointUses;
        temp.Score = GetContributionScore(i);
        contributors[contributors.Length] = temp;
    }

    for (i = 0; i < contributors.Length - 1; ++i) {
        maximum = i;
        for (j = i + 1; j < contributors.Length; ++j) {
            if (contributors[j].Score > contributors[maximum].Score) {
                maximum = j;
            }
        }
        if (maximum != i) {
            temp = contributors[maximum];
            contributors[maximum] = contributors[i];
            contributors[i] = temp;
        }
    }

    return contributors;
}

private function int GetContributionScore(int playerIndex)
{
    return Players[playerIndex].Objectives*50 + Players[playerIndex].FinalObjectives*20;
}

private function int FindPlayer(int playerId)
{
    local int i;

    for (i = 0; i < Players.Length; ++i) {
        if (Players[i].PlayerId == playerId) {
            return i;
        }
    }

    return -1;
}

private function int FindOrCreatePlayer(BTClient_ClientReplication client)
{
    local int i;

    i = FindPlayer(client.PlayerId);
    if (i >= 0) {
        Players[i].PlayerIndex = client.PlayerIndex;
        return i;
    }

    i = Players.Length;
    Players.Length = i + 1;
    Players[i].PlayerId = client.PlayerId;
    Players[i].PlayerIndex = client.PlayerIndex;
    Players[i].TeamIndex = -1;
    return i;
}

private function CapturePlayer(PlayerController player)
{
    local BTClient_ClientReplication client;
    local ASPlayerReplicationInfo assaultPRI;
    local int i;

    if (player == none || player.PlayerReplicationInfo == none) {
        return;
    }
    client = BT.GetRep(player);
    assaultPRI = ASPlayerReplicationInfo(player.PlayerReplicationInfo);
    if (client == none || client.PlayerId <= 0 || assaultPRI == none) {
        return;
    }

    i = FindOrCreatePlayer(client);
    Players[i].Score = player.PlayerReplicationInfo.Score;
    Players[i].Objectives = assaultPRI.DisabledObjectivesCount;
    Players[i].FinalObjectives = assaultPRI.DisabledFinalObjective;
    Players[i].TeamIndex = -1;
    if (player.PlayerReplicationInfo.Team != none) {
        Players[i].TeamIndex = player.PlayerReplicationInfo.Team.TeamIndex;
    }
    Players[i].bDisconnected = false;
    Players[i].bPractice = BT.CheckPointHandler != none && BT.CheckPointHandler.IsCheckpointPractice(player);
}

private function RecordCheckpointRespawnObjective(int playerId)
{
    local int i;

    i = FindPlayer(playerId);
    if (i >= 0) {
        Players[i].bUsedCheckpoint = true;
    }
}
