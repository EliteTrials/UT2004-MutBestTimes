//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTCheckpointHandler extends Info
    notplaceable
    dependson(BTCheckpointData);

const GHOST_DRAFT_OBJECT = "GhostDraft";
const GHOST_DRAFT_COPY_BATCH = 512;
const MAX_CHECKPOINT_HISTORY = 32;

struct sLevelCheckpoint
{
    var Controller Player;
    var BTServer_CheckPointNavigation Start;
    var PlayerStart StagingStart;
    var array<Actor> UsedMapCheckpointVolumes;
    var string PlayerGuid, LevelName;
    var int TeamIndex;
    var BTCheckpointData.CheckpointState State;
    var bool bRestoreTimeline;
    var bool bSpawnApplied, bSpawnPending, bSpawnFailed, bRecovering;
    var int SavedRunIndex;
};

struct PendingGhostDraft
{
    var int SavedIndex, PlayerIndex, MapIndex;
    var int FrameCount, CopiedFrames, SaveAttempts;
    var BTGhostRecorder Recorder;
    var BTGhostDataDraft Data;
    var string PackageName;
    var BTCheckpointData.SavedCheckpoint PreviousRun;
};

var() const class<LocalMessage> CheckpointSetMessageClass;

var private MutBestTimes BT;

/**
 * Active set checkpoints in a level, either by player or by a map placed trigger.
 * Player set checkpoint made times will be marked; but a map placed checkpoint made time will be treated as normal.
 */
var private array<sLevelCheckpoint> Active;

struct sDisconnectedCheckpointLives
{
    var int PlayerId, LivesRemaining;
};
var private array<sDisconnectedCheckpointLives> DisconnectedCheckpointLives;
var private array<int> CreditedObjectiveTeams;
var private array<Pawn> PendingCheckpointRelocations;

var private array<Controller> PendingUseReset;
var private array<Controller> PracticePlayers;
var private Controller RestoringPlayer, MovingMapCheckpointPlayer;

var private BTCheckpointData Storage;
var private string CheckpointsDataPackageName;
var private bool bDirty;
var private array<PendingGhostDraft> GhostDraftQueue;
var private array<string> RetiredGhostDrafts;

var private BTCheckpointEventListener EventListener;

// Don't need to call CheckReplacement.
event PreBeginPlay();
event PostBeginPlay()
{
    BT = MutBestTimes(Owner);
    Disable('Tick');

    if (BTServer_SoloMode(BT.CurMode) != none) {
        // Hack for map placed checkpoints
        // PhysicsVolume->Event => 'BTimes_SoloCheckPointVolume'
        EventListener = Spawn(Class'BTCheckpointEventListener', self, 'BTimes_SoloCheckPointVolume');
    }
}

// Clear checkpoints on new round.
event Reset()
{
    local Controller player;
    local BTClient_ClientReplication client;

    while (Active.Length > 0) {
        if (Active[0].Player != none) {
            DetachCheckpoint(Active[0].Player);
        } else {
            Active.Remove(0, 1);
        }
    }

    for (player = Level.ControllerList; player != none; player = player.NextController) {
        if (PlayerController(player) != none && player.PlayerReplicationInfo != none) {
            ClearPractice(player);
            client = BT.GetRep(player);
            if (client != none) {
                client.ClientSpawnPawn = none;
                client.bCheckpointCleared = false;
                client.NetUpdateTime = Level.TimeSeconds - 1;
            }
        }
    }
    PendingUseReset.Length = 0;
    PendingCheckpointRelocations.Length = 0;
    Disable('Tick');
    ResetCheckpointLives();
}

event Destroyed()
{
    if (EventListener != none) {
        EventListener.Destroy();
    }
}

final function PlayerMapCheckpointTrigger(Actor other, Pawn pawn)
{
    local int index, i;

    if (PlayerController(pawn.Controller) == none || pawn.Controller == MovingMapCheckpointPlayer) {
        return;
    }

    index = FindActive(pawn.Controller);
    if (index >= 0) {
        for (i = 0; i < Active[index].UsedMapCheckpointVolumes.Length; ++i) {
            if (Active[index].UsedMapCheckpointVolumes[i] == other) {
                return;
            }
        }
    }

    SetMapCheckpoint(pawn.Controller, other);
}

final function bool UsesCheckpointLives()
{
    return !BT.bSoloMap && BT.ModeIsTrials();
}

final function ResetCheckpointLives()
{
    local Controller player;
    local BTClient_ClientReplication client;
    local BTCheckpointReplicationInfo checkpointInfo;

    DisconnectedCheckpointLives.Length = 0;
    CreditedObjectiveTeams.Length = 0;
    if (UsesCheckpointLives()) {
        for (player = Level.ControllerList; player != none; player = player.NextController) {
            if (player.PlayerReplicationInfo == none) {
                continue;
            }
            client = BT.GetRep(player);
            if (client != none) {
                client.CheckpointLivesRemaining = 1;
                client.bRestoreCheckpointLives = false;
                client.bCheckpointLivesSpawn = false;
                client.NetUpdateTime = Level.TimeSeconds - 1;
                checkpointInfo = GetOrCreateCheckpointReplicationInfo(client);
                if (checkpointInfo != none) {
                    NotifyCheckpointStateChanged(client, checkpointInfo);
                }
            }
        }
    }
}

final function bool DidRoundUseCheckpoint()
{
    return BT.RoundSession.IsCheckpointRound();
}

final function CreditCheckpointObjective(PlayerReplicationInfo scorer, BTClient_ClientReplication client)
{
    local int i, team, relocation;
    local GameObjective objective;
    local BTCheckpointReplicationInfo checkpointInfo;

    if (!UsesCheckpointLives() || Level.Game.bGameEnded || client == none || client.PlayerId <= 0
        || IsCheckpointPractice(Controller(scorer.Owner))) {
        return;
    }

    // ScoreObjective also receives shared-score callbacks. The objective's actual scorer is assigned before its first callback.
    for (i = 0; i < BT.Objectives.Length; ++i) {
        objective = BT.Objectives[i];
        if (objective == none || objective.DisabledBy != scorer || (!objective.bDisabled && !objective.bTeamControlled)) {
            continue;
        }
        team = 1;
        if (objective.bTeamControlled) {
            team += objective.DefenderTeamIndex;
        }
        if (i >= CreditedObjectiveTeams.Length) {
            CreditedObjectiveTeams.Length = BT.Objectives.Length;
        }
        if (CreditedObjectiveTeams[i] == team) {
            continue;
        }
        CreditedObjectiveTeams[i] = team;

        for (relocation = 0; relocation < PendingCheckpointRelocations.Length; ++relocation) {
            if (PendingCheckpointRelocations[relocation] != none
                && PendingCheckpointRelocations[relocation].Controller == scorer.Owner) {
                PendingCheckpointRelocations.Remove(relocation, 1);
                ResolveCheckpointRelocation(PlayerController(scorer.Owner), client);
                break;
            }
        }
        ++client.CheckpointLivesRemaining;
        client.ClientCheckpointLifeNotice(client.CheckpointLivesRemaining, true);
        client.NetUpdateTime = Level.TimeSeconds - 1;
        BT.RoundSession.RecordCheckpointObjective(client);
        checkpointInfo = client.CPRI;
        if (checkpointInfo != none) {
            checkpointInfo.bCheckpointWillRespawn = CanUseActiveCheckpoint(FindActive(Controller(client.Owner)), client);
            NotifyCheckpointStateChanged(client, checkpointInfo);
        }
        return;
    }
}

private function RestoreCheckpointLives(BTClient_ClientReplication client, Pawn pawn)
{
    local int i;

    if (UsesCheckpointLives() && client.PlayerId > 0) {
        client.CheckpointLivesRemaining = 1;
        for (i = 0; i < DisconnectedCheckpointLives.Length; ++i) {
            if (DisconnectedCheckpointLives[i].PlayerId != client.PlayerId) {
                continue;
            }
            client.CheckpointLivesRemaining = DisconnectedCheckpointLives[i].LivesRemaining;
            client.bRestoreCheckpointLives = pawn == none || client.bBriefingSpawnPending;
            DisconnectedCheckpointLives.Remove(i, 1);
            return;
        }
    }
}

private function SaveCheckpointLives(Controller player)
{
    local BTClient_ClientReplication client;
    local int i;

    client = BT.GetRep(player);
    if (client == none || client.PlayerId <= 0 || !UsesCheckpointLives() || Level.Game.bGameEnded) {
        return;
    }

    for (i = 0; i < DisconnectedCheckpointLives.Length; ++i) {
        if (DisconnectedCheckpointLives[i].PlayerId == client.PlayerId) {
            break;
        }
    }
    if (i == DisconnectedCheckpointLives.Length) {
        DisconnectedCheckpointLives.Length = i + 1;
    }
    DisconnectedCheckpointLives[i].PlayerId = client.PlayerId;
    DisconnectedCheckpointLives[i].LivesRemaining = client.CheckpointLivesRemaining;
}

private function NotifyCheckpointRespawn(PlayerController player, Pawn pawn, int remaining)
{
    local Controller viewer;
    local PlayerController spectator;
    local BTClient_ClientReplication client;

    client = BT.GetRep(player);
    client.ClientCheckpointLifeNotice(remaining, false);
    for (viewer = Level.ControllerList; viewer != none; viewer = viewer.NextController) {
        spectator = PlayerController(viewer);
        if (spectator != none && spectator != player && spectator.PlayerReplicationInfo != none
            && (spectator.PlayerReplicationInfo.bIsSpectator || spectator.PlayerReplicationInfo.bOnlySpectator)
            && (spectator.RealViewTarget == player || spectator.ViewTarget == pawn || spectator.ViewTarget == player)) {
            client = BT.GetRep(spectator);
            if (client != none) {
                client.ClientCheckpointLifeNotice(remaining, false);
            }
        }
    }
}

final function InitializeClient(BTClient_ClientReplication client, Pawn pawn)
{
    local BTCheckpointReplicationInfo checkpointInfo;

    RestoreCheckpointLives(client, pawn);
    if (UsesCheckpointLives()) {
        checkpointInfo = GetOrCreateCheckpointReplicationInfo(client);
        if (checkpointInfo != none) {
            NotifyCheckpointStateChanged(client, checkpointInfo);
        }
    }
    client.OnRequestCheckpointHistory = SendCheckpointHistory;
    client.OnRestoreCheckpointHistory = RestoreCheckpointHistory;
    client.OnClearCheckpoint = ClearCheckpointFromMenu;
    client.OnResumeCheckpoint = ResumeSavedCheckpoint;
    RefreshCheckpointAvailability(client, pawn);
}

final function BTClient_ClientReplication BeginForcedCheckpointRespawn(Controller player)
{
    local BTClient_ClientReplication client;

    if (!UsesCheckpointLives() || PlayerController(player) == none || player.PlayerReplicationInfo == none) {
        return none;
    }
    client = BT.GetRep(player);
    if (client == none) {
        return none;
    }

    client.bForcedCheckpointRespawn = true;
    if (IsCheckpointPractice(player)) {
        // An in-place relocation must not lift the restrictions from a practice pawn.
        DetachCheckpoint(player, true);
    } else {
        DetachCheckpoint(player);
        client.ClientSpawnPawn = none;
        client.bCheckpointLivesSpawn = false;
        client.bCheckpointCleared = false;
    }

    return client;
}

final function HandleClientCommand(PlayerController sender, string command)
{
    if (command == "clientspawn") {
        command = "setcheckpoint";
        if (HasCommandCheckpoint(sender)) {
            command = "clearcheckpoint";
        }
    }

    if (command == "setcheckpoint") {
        if (BT.ModeIsTrials()) {
            SetPersonalCheckpointCommand(sender);
        }
    } else if (command == "clearcheckpoint") {
        if (BT.bQuickStart) {
            BT.SendErrorMessage(sender, BT.lzCS_NoQuickStartDelete);
        } else {
            if (ClearPlayerCheckpoint(sender)) {
                sender.ClientMessage("Checkpoint cleared");
                if (IsCheckpointPractice(sender)) {
                    sender.ClientMessage("This run remains practice until you respawn.");
                }
            }
        }
    }
}

final function bool HandleChatCommand(PlayerController sender, string command, string value)
{
    local string resumeError;

    if (command == "resetcp") {
        BT.SendErrorMessage(sender, "Deprecated command, instead use !nocp");
        return true;
    }

    if (command == "cp" && value ~= "resume") {
        if (!SupportsCheckpointHistory()) {
            BT.SendErrorMessage(sender, "Saved checkpoint resume is unavailable in this trials mode.");
        } else {
            resumeError = ResumeSavedCheckpoint(sender);
            if (resumeError != "") {
                BT.SendErrorMessage(sender, resumeError);
            }
        }
    } else if (command == "nocp") {
        HandleClientCommand(sender, "clearcheckpoint");
    } else if (command == "cp" && value ~= "ghost") {
        if (BTServer_SoloMode(BT.CurMode) != none && !BT.bQuickStart && BT.CurMode.CanSetClientSpawn(sender)) {
            SetPersonalCheckpoint(sender, true);
        } else {
            BT.SendErrorMessage(sender, BT.lzCS_NotEnabled);
        }
    } else if (command == "cp" && value == "") {
        HandleClientCommand(sender, "clientspawn");
    } else if (value == "" || value ~= "set") {
        HandleClientCommand(sender, "setcheckpoint");
    } else {
        BT.SendErrorMessage(sender, "Use !cp, !cp set, !cp ghost, !cp resume, or !nocp.");
    }

    return true;
}

private function SetPersonalCheckpointCommand(PlayerController player)
{
    if (CanSetPersonalCheckpoint(player)) {
        SetPersonalCheckpoint(player, false);
    }
}

private function ProgressPersonalCheckpointAchievement(BTClient_ClientReplication client)
{
    BT.PDatManager.ProgressAchievementByID(client.PlayerIndex, 'clientspawn_1');
}

final function bool IsClientSpawnPlayer( Pawn other )
{
    local BTClient_ClientReplication CRI;
    local BTServer_CheckPointNavigation checkpoint;

    if (other == none || other.Controller == none || other.Controller.PlayerReplicationInfo == none) {
        return false;
    }

    CRI = BT.GetRep( other.Controller );
    checkpoint = BTServer_CheckPointNavigation(other.LastStartSpot);
    return CRI != none && CRI.ClientSpawnPawn == other
        && (checkpoint == none || checkpoint.bPlayerSet);
}

final function GetCompletionCounts(BTClient_ClientReplication client, out int checkpoints, out int respawns)
{
    local Controller player;
    local int index;

    if (UsesCheckpointLives()) {
        respawns = BT.RoundSession.GetCheckpointUses(client.PlayerId);
    }

    player = Controller(client.Owner);
    if (player == none || client.ClientSpawnPawn == none || client.ClientSpawnPawn != player.Pawn) {
        return;
    }

    index = FindActive(player);
    if (HasActiveCheckpoint(index)) {
        checkpoints = Active[index].State.FirstSnapshotId + Active[index].State.History.Length;
        if (!UsesCheckpointLives()) {
            respawns = Active[index].State.Uses;
        }
    } else if (client.bCheckpointCleared && client.CPRI != none) {
        checkpoints = client.CPRI.CheckpointNumber;
        if (!UsesCheckpointLives()) {
            respawns = client.CPRI.CheckpointUses;
        }
    }
}

private function bool IsCheckpointPlacementBlocked(PlayerController player)
{
    return BT.bQuickStart
        || player.Pawn == none
        || player.Pawn.Health <= 0
        || player.Pawn.Physics != PHYS_Walking
        || Mover(player.Pawn.Base) != none;
}

private function bool SupportsCheckpointHistory()
{
    return BT.bSoloMap && !BT.bGroupMap;
}

private function bool PlayerSetCheckpointCanCompleteMap()
{
    return UsesCheckpointLives() || (BT.bSoloMap && BT.bClientSpawnPlayersCanCompleteMap);
}

final function bool IsRestrictedCheckpointPawn(Pawn pawn)
{
    return pawn != none && (IsCheckpointPractice(pawn.Controller)
        || (!PlayerSetCheckpointCanCompleteMap() && IsClientSpawnPlayer(pawn)));
}

private function bool CanSetPersonalCheckpoint(PlayerController player)
{
    if (!BT.CurMode.CanSetClientSpawn(player)) {
        BT.SendErrorMessage(player, BT.lzCS_NotEnabled);
        return false;
    }

    if (IsCheckpointPlacementBlocked(player)) {
        BT.SendErrorMessage(player, BT.lzCS_NoPawn);
        return false;
    }

    return (UsesCheckpointLives() && !IsCheckpointPractice(player)) || CanPlaceClientSpawn(player);
}

private function bool CanPlaceClientSpawn(PlayerController Sender)
{
    local int i, j;
    local vector v;
    local float d;

    // Secure code...
    j = BT.Objectives.Length;
    for( i = 0; i < j; ++ i )
    {
        if( BT.Objectives[i] != None && BT.Objectives[i].bActive )
        {
            v = (Sender.Pawn.Location - BT.Objectives[i].Location);
            v.Z = 0;
            d = VSize( v );
            if( d <= (BT.Objectives[i].CollisionRadius + Sender.Pawn.CollisionRadius)*1.2 )
            {
                BT.SendErrorMessage( Sender, BT.lzCS_NotAllowed );
                return false;
            }
        }
    }

    if( BT.bTriggersKillClientSpawnPlayers || BT.bAlwaysKillClientSpawnPlayersNearTriggers )
    {
        j = BT.Triggers.Length;
        for( i = 0; i < j; ++ i )
        {
            if( BT.Triggers[i] != None && BT.Triggers[i].bBlockNonZeroExtentTraces )
            {
                v = (Sender.Pawn.Location - BT.Triggers[i].Location);
                v.Z = 0;
                d = VSize( v );
                if( d <= (BT.Triggers[i].CollisionRadius + Sender.Pawn.CollisionRadius)*1.2 )
                {
                    BT.SendErrorMessage( Sender, BT.lzCS_NotAllowed );
                    return false;
                }
            }
        }
    }

    return true;
}

private function string GetPlayerLevelName(BTClient_ClientReplication client)
{
    local BTClient_LevelReplication activeLevel;

    activeLevel = client.PlayingLevel;
    if (activeLevel == none) {
        activeLevel = BT.MRI.MapLevel;
    }

    if (activeLevel == none) {
        if (BT.MRI.BaseLevel == none) {
            return BT.CurrentMapName;
        }
        return "";
    }

    return activeLevel.GetFullName(BT.CurrentMapName);
}

private function string GetPlayerGuid(BTClient_ClientReplication client)
{
    if (client == none || client.PlayerIndex < 0 || client.PlayerIndex >= BT.PDat.Player.Length) {
        return "";
    }

    return BT.PDat.Player[client.PlayerIndex].PLID;
}

private function bool LoadStorage(optional bool bCreate)
{
    local float elapsed;
    if (!SupportsCheckpointHistory()) {
        return false;
    }

    if (CheckpointsDataPackageName == "") {
        CheckpointsDataPackageName = "BTCheckpoints_"$BT.CurrentMapName$BT.DatabaseSuffix;
        Clock(elapsed);
        Storage = Level.Game.LoadDataObject(class'BTCheckpointData', "Checkpoints", CheckpointsDataPackageName);
        UnClock(elapsed);
        BT.ReportSlowWork("checkpoint storage loading", elapsed);
    }

    if (Storage == none && bCreate) {
        Storage = Level.Game.CreateDataObject(class'BTCheckpointData', "Checkpoints", CheckpointsDataPackageName);
    }

    return Storage != none;
}

private function int FindSavedRun(string guid, string levelName)
{
    local int i;

    if (guid == "" || levelName == "" || !LoadStorage()) {
        return -1;
    }

    for (i = 0; i < Storage.SavedRuns.Length; ++i) {
        if (Storage.SavedRuns[i].PlayerGuid == guid &&
            Storage.SavedRuns[i].LevelName == levelName) {
            return i;
        }
    }

    return -1;
}

private function int FindOrCreateSavedRun(string guid, string levelName)
{
    local int index;

    index = FindSavedRun(guid, levelName);
    if (index < 0) {
        for (index = 0; index < Storage.SavedRuns.Length; ++index) {
            if (Storage.SavedRuns[index].PlayerGuid == "") {
                break;
            }
        }
        if (index == Storage.SavedRuns.Length) {
            Storage.SavedRuns.Length = index + 1;
        }
        Storage.SavedRuns[index].PlayerGuid = guid;
        Storage.SavedRuns[index].LevelName = levelName;
    }

    return index;
}

private function int FindActive(Controller player)
{
    local int i;

    if (player == none) {
        return -1;
    }

    for (i = 0; i < Active.Length; ++i) {
        if (Active[i].Player == player) {
            return i;
        }
    }

    return -1;
}

private function bool HasActiveCheckpoint(int index)
{
    return index >= 0
        && Active[index].State.Current >= 0
        && Active[index].State.Current < Active[index].State.History.Length;
}

private function int FindOrCreateActive(Controller player, string levelName)
{
    local int index;
    local sLevelCheckpoint checkpoint;

    index = FindActive(player);
    if (index >= 0) {
        return index;
    }

    checkpoint.Player = player;
    checkpoint.LevelName = levelName;
    checkpoint.TeamIndex = -1;
    if (player.PlayerReplicationInfo != none &&
        player.PlayerReplicationInfo.Team != none) {
        checkpoint.TeamIndex = player.PlayerReplicationInfo.Team.TeamIndex;
    }
    checkpoint.State.Current = -1;
    checkpoint.SavedRunIndex = -1;
    index = Active.Length;
    Active[index] = checkpoint;
    return index;
}

private function BTCheckpointReplicationInfo GetOrCreateCheckpointReplicationInfo(BTClient_ClientReplication client)
{
    local PlayerController player;

    if (client == none) {
        return none;
    }

    if (client.CPRI == none) {
        player = PlayerController(client.Owner);

        client.CPRI = BT.Spawn(class'BTCheckpointReplicationInfo', player);
    }

    return client.CPRI;
}

final function bool IsCheckpointPractice(Controller player)
{
    local int i;

    if (player == none) {
        return false;
    }

    for (i = 0; i < PracticePlayers.Length; ++i) {
        if (PracticePlayers[i] == player) {
            return true;
        }
    }

    return false;
}

final function ClearPractice(Controller player)
{
    local int i;
    local BTClient_ClientReplication client;

    for (i = PracticePlayers.Length - 1; i >= 0; --i) {
        if (PracticePlayers[i] == player || PracticePlayers[i] == none) {
            PracticePlayers.Remove(i, 1);
        }
    }
    if (player != none && player.PlayerReplicationInfo != none) {
        client = BT.GetRep(player);
        if (client != none) {
            DestroyCheckpointReplicationInfo(client);
            SetCheckpointResumeAvailable(client, false);
        }
    }
}

private function DestroyCheckpointReplicationInfo(BTClient_ClientReplication client)
{
    local BTCheckpointReplicationInfo checkpointInfo;

    if (client == none || client.CPRI == none) {
        return;
    }

    checkpointInfo = client.CPRI;
    checkpointInfo.bCheckpointRecoveryAvailable = false;
    if (UsesCheckpointLives()) {
        checkpointInfo.bCheckpointHasLocation = false;
        checkpointInfo.bCheckpointWillRespawn = false;
        checkpointInfo.bCheckpointPractice = false;
        checkpointInfo.bSpawnedAtCheckpoint = false;
        checkpointInfo.CheckpointNumber = 0;
        checkpointInfo.CheckpointUses = 0;
        NotifyCheckpointStateChanged(client, checkpointInfo);
        return;
    }

    client.CPRI = none;
    client.NetUpdateTime = Level.TimeSeconds - 1;
    checkpointInfo.Destroy();
}

private function NotifyCheckpointStateChanged(BTClient_ClientReplication client, BTCheckpointReplicationInfo checkpointInfo)
{
    checkpointInfo.CheckpointLivesRemaining = -1;
    if (UsesCheckpointLives() && !checkpointInfo.bCheckpointPractice) {
        checkpointInfo.CheckpointLivesRemaining = client.CheckpointLivesRemaining;
        if (client.CheckpointLivesRemaining == 0) {
            checkpointInfo.bCheckpointWillRespawn = false;
        }
    }

    checkpointInfo.NetUpdateTime = Level.TimeSeconds - 1;
    client.NetUpdateTime = Level.TimeSeconds - 1;
}

private function ClearCheckpointSpawnState(BTClient_ClientReplication client)
{
    if (client != none && client.CPRI != none) {
        client.CPRI.bCheckpointHasLocation = false;
        client.CPRI.bSpawnedAtCheckpoint = false;
        NotifyCheckpointStateChanged(client, client.CPRI);
    }
}

private function ClearPendingUseReset(Controller player)
{
    local int i;

    for (i = PendingUseReset.Length - 1; i >= 0; --i) {
        if (PendingUseReset[i] == player) {
            PendingUseReset.Remove(i, 1);
        }
    }
}

final function ApplyPendingUseReset(Controller player)
{
    local BTClient_ClientReplication client;
    local int i;

    for (i = 0; i < PendingUseReset.Length; ++i) {
        if (PendingUseReset[i] == player) {
            PendingUseReset.Remove(i, 1);

            client = BT.GetRep(player);
            if (client != none) {
                ClearPractice(player);
                client.ClientSpawnPawn = none;
                client.bCheckpointCleared = false;
                client.NetUpdateTime = Level.TimeSeconds - 1;
            }

            return;
        }
    }
}

private function DetachCheckpoint(Controller player, optional bool bDelayUseResetUntilRespawn)
{
    local int i, index;
    local BTServer_CheckPointNavigation start;
    local BTClient_ClientReplication client;
    local BTCheckpointReplicationInfo checkpointInfo;

    index = FindActive(player);
    if (index >= 0) {
        start = Active[index].Start;
        // Keep the last start around while the pawn still refers to it for run eligibility.
        if (start != none && (player.Pawn == none || player.Pawn.LastStartSpot != start)) {
            start.Destroy();
        }

        Active.Remove(index, 1);
    }

    if (player == none || player.PlayerReplicationInfo == none) {
        ClearPendingUseReset(player);
        return;
    }

    if (bDelayUseResetUntilRespawn) {
        for (i = 0; i < PendingUseReset.Length; ++i) {
            if (PendingUseReset[i] == player) {
                break;
            }
        }
        if (i == PendingUseReset.Length) {
            PendingUseReset[PendingUseReset.Length] = player;
        }
    } else {
        ClearPendingUseReset(player);
    }

    client = BT.GetRep(player);
    if (client == none || client.CPRI == none) {
        return;
    }

    checkpointInfo = client.CPRI;
    checkpointInfo.bCheckpointRecoveryAvailable = false;
    if (!bDelayUseResetUntilRespawn) {
        if (!IsCheckpointPractice(player)) {
            if (!UsesCheckpointLives()) {
                DestroyCheckpointReplicationInfo(client);
                return;
            }
            checkpointInfo.CheckpointNumber = 0;
            checkpointInfo.CheckpointUses = 0;
        } else {
            checkpointInfo.CheckpointNumber = 0;
        }
    }

    checkpointInfo.bCheckpointWillRespawn = false;
    checkpointInfo.bCheckpointHasLocation = false;
    NotifyCheckpointStateChanged(client, checkpointInfo);
}

final function ClearStaleStart(Controller player, optional NavigationPoint currentStart)
{
    local BTServer_CheckPointNavigation start;
    local int index;

    if (PlayerController(player) != none && !IsRestoringCheckpoint(player)) {
        index = FindActive(player);
        foreach DynamicActors(Class'BTServer_CheckPointNavigation', start) {
            if (start.Owner == player && start != currentStart
                && (index < 0 || Active[index].Start != start)) {
                start.Destroy();
            }
        }
    }
}

final function bool RemoveSavedCheckPoint(
    Controller player,
    optional bool bDelayUseResetUntilRespawn,
    optional bool bRequireActive)
{
    local int savedIndex, activeIndex;
    local BTClient_ClientReplication client;

    if (player == none || player.PlayerReplicationInfo == none) {
        DetachCheckpoint(player, bDelayUseResetUntilRespawn);
        return false;
    }

    client = BT.GetRep(player);
    activeIndex = FindActive(player);
    if (client == none || (bRequireActive && !HasActiveCheckpoint(activeIndex))) {
        return false;
    }
    savedIndex = FindSavedRun(GetPlayerGuid(client), GetPlayerLevelName(client));
    if (activeIndex < 0 && savedIndex < 0) {
        return false;
    }
    if (savedIndex >= 0) {
        // Keep the slot stable for pending restores on other connections.
        ClearGhostDraft(savedIndex);
        Storage.SavedRuns[savedIndex].PlayerGuid = "";
        Storage.SavedRuns[savedIndex].LevelName = "";
        Storage.SavedRuns[savedIndex].State.History.Length = 0;
        bDirty = true;
        if (TimerRate <= 0.0) {
            SetTimer(0.2, true);
        }
    }

    DetachCheckpoint(player, bDelayUseResetUntilRespawn);
    SetCheckpointResumeAvailable(client, false);
    return activeIndex >= 0 || savedIndex >= 0;
}

final function bool ClearPlayerCheckpoint(PlayerController player)
{
    local BTClient_ClientReplication client;

    client = BT.GetRep(player);
    if (client == none) {
        return false;
    }

    // Keep the current pawn's restrictions until its next normal spawn.
    if (!RemoveSavedCheckpoint(player, true)) {
        return false;
    }

    client.bCheckpointCleared = true;
    client.NetUpdateTime = Level.TimeSeconds - 1;
    FlushSavedCheckpoints();
    return true;
}

final function ClearPlayerSetCheckpointOnObjective(PlayerController player)
{
    if (!UsesCheckpointLives() || !HasCommandCheckpoint(player)) {
        return;
    }

    Log("Clearing personal checkpoint on objective for" @ player @ "on" @ BT.CurrentMapName, 'BTCheckpoints');
    RemoveSavedCheckpoint(player, false, true);
}

final function ClearMapCheckpointOnSuicide(Controller player)
{
    local int index;

    index = FindActive(player);
    if (HasActiveCheckpoint(index) && !Active[index].State.History[Active[index].State.Current].bPlayerSet) {
        Log("Clearing map checkpoint on suicide for" @ player @ "on" @ BT.CurrentMapName, 'BTCheckpoints');
        DetachCheckpoint(player, true);
    }
}

final function bool HasCommandCheckpoint(Controller player)
{
    local int index;

    index = FindActive(player);
    return HasActiveCheckpoint(index) && Active[index].State.History[Active[index].State.Current].bPlayerSet;
}

private function bool SetMapCheckpoint(Controller player, Actor checkpointSource)
{
    local BTClient_ClientReplication client;
    local int placementError;

    // Players with a 'Client Spawn' and defenders should not be able to set checkpoints
    client = BT.GetRep(player);
    if (client == none || IsCheckpointPractice(player)
        || (!UsesCheckpointLives() && IsClientSpawnPlayer(player.Pawn))) {
        return false;
    }

    if (CaptureCheckpoint(PlayerController(player), client, checkpointSource, false, placementError)) {
        Level.Game.BroadcastLocalizedMessage(CheckpointSetMessageClass,
            int(client.GetRunTimerElapsed(client)*100.0), player.PlayerReplicationInfo);
    } else if (placementError != 0) {
        PlayerController(player).ClientMessage("Checkpoint denied: there is not enough room to respawn here.");
        return false;
    } else {
        PlayerController(player).ClientMessage( "Checkpoint denied" );
        return false;
    }

    return true;
}

final function bool SetPersonalCheckpoint(PlayerController player, bool bGhost)
{
    local BTClient_ClientReplication client;
    local int placementError;

    if (player.Pawn == none
        || player.Pawn.Health <= 0
        || player.PlayerReplicationInfo == none
        || player.PlayerReplicationInfo.bOnlySpectator) {
        return false;
    }

    client = BT.GetRep(player);
    if (client == none || GetPlayerLevelName(client) == "") {
        player.ClientMessage("Choose a level before setting a checkpoint.");
        return false;
    }

    if (!CaptureCheckpoint(player, client, none, bGhost, placementError)) {
        if (placementError != 0) {
            player.ClientMessage("Checkpoint denied: there is not enough room to respawn here.");
        } else if (bGhost) {
            player.ClientMessage("No ghost marker is available in this level.");
        } else {
            BT.SendErrorMessage(player, BT.lzCS_Failed);
        }

        return false;
    }

    if (bGhost) {
        BT.SendSucceedMessage(player, "Ghost checkpoint set. This run is practice only.");
    } else {
        BT.SendSucceedMessage(player, BT.lzCS_Set);

        if (UsesCheckpointLives() && !IsCheckpointPractice(player)) {
            if (client.CheckpointLivesRemaining == 0) {
                player.ClientMessage("Checkpoint depleted. Earn a life from an objective or return to normal spawn.");
            }
        } else if (PlayerSetCheckpointCanCompleteMap()) {
            BT.SendSucceedMessage(player, BT.lzCS_AllowComplete);
        } else if (BT.bTriggersKillClientSpawnPlayers || BT.bAlwaysKillClientSpawnPlayersNearTriggers) {
            BT.SendErrorMessage(player, BT.lzCS_ObjAndTrigger);
        } else {
            BT.SendErrorMessage(player, BT.lzCS_Obj);
        }

        if (!IsCheckpointPractice(player)) {
            ProgressPersonalCheckpointAchievement(client);
        }
    }

    return true;
}

private function bool CaptureCheckpoint(
    PlayerController player,
    BTClient_ClientReplication client,
    Actor source,
    bool bGhost,
    out int placementError)
{
    local BTCheckpointData.CheckpointSnapshot snapshot;
    local BTCheckpointReplicationInfo checkpointInfo;
    local BTGhostRecorder recorder;
    local string levelName;
    local int index, health, snapshotLimit;
    local bool bKeepHistory;

    levelName = GetPlayerLevelName(client);
    if (levelName == "") {
        return false;
    }

    CapturePlayerState(player.Pawn, source, snapshot);
    if (bGhost) {
        if (BT.GhostManager == none || !BT.GhostManager.FindClosestGhostMarker(player, levelName, snapshot.Location,
            snapshot.Rotation, snapshot.Velocity, snapshot.Acceleration, snapshot.Physics, health, snapshot.ElapsedTime)) {
            return false;
        }
        snapshot.Health = Max(health, 1);
        snapshot.bGhostCheckpoint = true;
    } else {
        snapshot.ElapsedTime = FMax(0, Level.TimeSeconds - client.RunTimer.StartedAt);
    }

    snapshot.bPlayerSet = source == none;
    if (source != none) {
        snapshot.UseLimit = int(source.GetPropertyText("CheckPointUses"));
    }

    // Nothing below this point may change checkpoint state until the respawn
    // cylinder and, when needed, the staging start have been checked.
    if (!CanPlaceCheckpointSnapshot(player, snapshot, player.Pawn.Class, true)) {
        placementError = 1;
        return false;
    }

    bKeepHistory = SupportsCheckpointHistory();
    if (bKeepHistory && BT.GhostManager != none && BT.GhostManager.Saver != none) {
        recorder = BT.GhostManager.Saver.FindPlayerRecorder(player);
        if (recorder != none) {
            snapshot.RecordedFrameCount = recorder.FrameCount;
        }
    }

    index = FindActive(player);
    if (index >= 0 && Active[index].LevelName != levelName) {
        DetachCheckpoint(player);
    }
    checkpointInfo = GetOrCreateCheckpointReplicationInfo(client);
    if (checkpointInfo == none) {
        return false;
    }

    ClearPendingUseReset(player);
    index = FindOrCreateActive(player, levelName);
    Active[index].bSpawnFailed = false;
    if (client.bCheckpointCleared && client.ClientSpawnPawn == player.Pawn) {
        // Clearing an eligible checkpoint can leave the same timed run in progress.
        Active[index].State.FirstSnapshotId = checkpointInfo.CheckpointNumber;
        Active[index].State.Uses = checkpointInfo.CheckpointUses;
    }
    if (source != none) {
        Active[index].UsedMapCheckpointVolumes[Active[index].UsedMapCheckpointVolumes.Length] = source;
    }
    Active[index].PlayerGuid = GetPlayerGuid(client);
    Active[index].TeamIndex = -1;
    if (player.PlayerReplicationInfo != none && player.PlayerReplicationInfo.Team != none) {
        Active[index].TeamIndex = player.PlayerReplicationInfo.Team.TeamIndex;
    }
    snapshotLimit = 1;
    if (bKeepHistory) {
        snapshotLimit = MAX_CHECKPOINT_HISTORY;
    }
    if (Active[index].State.History.Length >= snapshotLimit) {
        Active[index].State.History.Remove(0, 1);
        ++Active[index].State.FirstSnapshotId;
    }
    Active[index].State.Current = Active[index].State.History.Length;
    Active[index].State.History[Active[index].State.Current] = snapshot;
    Active[index].State.CurrentUses = 0;
    SetCheckpointResumeAvailable(client, false);
    client.bCheckpointCleared = false;

    checkpointInfo.bCheckpointHistoryEnabled = bKeepHistory;
    checkpointInfo.bCheckpointRecoveryAvailable = false;
    checkpointInfo.bCheckpointHasLocation = true;
    checkpointInfo.CheckpointLocation = snapshot.Location;
    checkpointInfo.bMapCheckpoint = !snapshot.bPlayerSet;
    checkpointInfo.bCheckpointWillRespawn = true;
    checkpointInfo.CheckpointNumber = GetSnapshotId(index, Active[index].State.Current);

    if (bGhost) {
        EnterPractice(player, checkpointInfo);
        ApplyPracticeToPawn(player.Pawn);
    }
    NotifyCheckpointStateChanged(client, checkpointInfo);

    if (source != none && !IsCheckpointPractice(player)) {
        BT.PDatManager.ProgressAchievementByType(client.PlayerIndex, 'CheckpointUses', 1);
    }

    return true;
}

// Test the spawn cylinder against the world with an isolated, non-replicated
// actor. A short trace can miss a cylinder that starts inside BSP.
static final function bool FitsCheckpointCylinder(Actor tracer, Pawn ignoredPawn, vector location, class<Pawn> pawnClass, bool bCrouched)
{
    local BTCheckpointCollisionProbe probe;
    local vector delta, origin;
    local Actor hit;
    local float radius, height;
    local bool bFits;

    if (pawnClass == none || (bCrouched && !pawnClass.default.bCanCrouch)) {
        return false;
    }
    radius = pawnClass.default.CollisionRadius;
    height = pawnClass.default.CollisionHeight;
    if (bCrouched) {
        radius = pawnClass.default.CrouchRadius;
        height = pawnClass.default.CrouchHeight;
    }
    if (radius <= 0 || height <= 0) {
        return false;
    }

    // Leave a small contact tolerance for floors and walls.
    radius = FMax(0.1, radius - 0.5);
    height = FMax(0.1, height - 0.5);
    origin = location + vect(0,0,1);
    probe = tracer.Spawn(class'BTCheckpointCollisionProbe',,, origin);
    if (probe == none) {
        return false;
    }
    bFits = probe.SetCollisionSize(radius, height);
    if (bFits) {
        probe.bCollideWorld = true;
        bFits = probe.SetLocation(location) && VSize(probe.Location - location) < 0.1;
    }
    probe.Destroy();
    if (!bFits) {
        return false;
    }

    // Check blocking actors separately without enabling actor collision on
    // the probe, which would otherwise touch triggers and volumes.
    foreach tracer.CollidingActors(class'Actor', hit, radius + height, location) {
        if (hit == ignoredPawn || !hit.bBlockActors || !hit.bCollideActors) {
            continue;
        }
        delta = hit.Location - location;
        if (Abs(delta.Z) < height + hit.CollisionHeight - 0.5) {
            delta.Z = 0;
            if (VSize(delta) < radius + hit.CollisionRadius - 0.5) {
                return false;
            }
        }
    }
    return true;
}

private function class<Pawn> GetCheckpointPawnClass(Controller player)
{
    local ASPlayerReplicationInfo pri;
    local class<Pawn> overrideClass;

    pri = ASPlayerReplicationInfo(player.PlayerReplicationInfo);
    if (pri != none && pri.PawnOverrideClass != "") {
        overrideClass = class<Pawn>(DynamicLoadObject(pri.PawnOverrideClass, class'Class', true));
        if (overrideClass != none) {
            return overrideClass;
        }
    }
    if (player.PawnClass != none) {
        return player.PawnClass;
    }
    return Level.Game.GetDefaultPlayerClass(player);
}

private function bool CanPlaceCheckpointSnapshot(
    PlayerController player, out BTCheckpointData.CheckpointSnapshot snapshot, class<Pawn> pawnClass,
    optional bool bReadOnly)
{
    if (!FitsCheckpointCylinder(self, player.Pawn, snapshot.Location, pawnClass, snapshot.bMapSpawnCrouched)) {
        return false;
    }
    // Checkpoint pawns are first spawned at a regular start, then relocated.
    return FindCheckpointStagingStart(player, pawnClass, bReadOnly) != none;
}

private function FailCheckpointSpawn(int index, BTClient_ClientReplication client, string reason)
{
    local int current;

    current = Active[index].State.Current;
    Warn("Checkpoint spawn failed:" @ reason @ "map=" $ Active[index].LevelName
        @ "controller=" $ client.Owner
        @ "location=" $ Active[index].State.History[current].Location);
    Active[index].bSpawnFailed = true;
    Active[index].bSpawnPending = false;
    if (IsRestoringCheckpoint(Controller(client.Owner))) {
        return;
    }
    client.ClientSpawnPawn = none;
    if (client.CPRI != none) {
        client.CPRI.bSpawnedAtCheckpoint = false;
        client.CPRI.bCheckpointWillRespawn = false;
        NotifyCheckpointStateChanged(client, client.CPRI);
    }
    if (SupportsCheckpointHistory()) {
        PlayerController(client.Owner).ClientMessage("Could not respawn at your checkpoint. Use the level start to open checkpoint history.");
    } else {
        PlayerController(client.Owner).ClientMessage("Could not respawn at your checkpoint. You have returned to the normal start.");
    }
}

final function NavigationPoint FindCheckpointStart(Controller player)
{
    local int index;
    local BTCheckpointData.CheckpointSnapshot snapshot;
    local BTServer_CheckPointNavigation start;
    local PlayerStart safeStart;
    local vector spawnLocation;
    local BTClient_ClientReplication client;

    client = BT.GetRep(player);
    if (client == none) {
        return none;
    }
    index = FindActive(player);
    if (index < 0) {
        index = ReattachRoundCheckpoint(client);
    }
    if (!CanUseActiveCheckpoint(index, client)) {
        return none;
    }

    snapshot = Active[index].State.History[Active[index].State.Current];
    Active[index].bSpawnApplied = false;
    Active[index].bSpawnPending = false;
    Active[index].StagingStart = none;
    safeStart = FindCheckpointStagingStart(player, GetCheckpointPawnClass(player));
    if (safeStart == none
        || !FitsCheckpointCylinder(self, player.Pawn, snapshot.Location, GetCheckpointPawnClass(player), snapshot.bMapSpawnCrouched)
        || !FitsCheckpointCylinder(self, player.Pawn, safeStart.Location, GetCheckpointPawnClass(player), false)) {
        FailCheckpointSpawn(index, client, "no fitting staging start or checkpoint cylinder");
        return none;
    }
    Active[index].StagingStart = safeStart;
    spawnLocation = safeStart.Location;

    start = Active[index].Start;
    if (start == none) {
        start = Spawn(class'BTServer_CheckPointNavigation', player,, spawnLocation, snapshot.Rotation);
        Active[index].Start = start;
    } else {
        start.SetRotation(snapshot.Rotation);
        if (!start.SetLocation(spawnLocation)) {
            FailCheckpointSpawn(index, client, "could not move checkpoint start");
            return none;
        }
    }

    if (start != none) {
        start.bPlayerSet = snapshot.bPlayerSet;
        Active[index].bSpawnPending = true;
    } else {
        FailCheckpointSpawn(index, client, "could not create checkpoint start");
    }

    return start;
}

private function bool CanUseActiveCheckpoint(int index, BTClient_ClientReplication client)
{
    local Controller player;
    local int useLimit;

    if (!HasActiveCheckpoint(index) || Active[index].bSpawnFailed || Active[index].LevelName != GetPlayerLevelName(client)) {
        return false;
    }

    player = Controller(client.Owner);
    if (player == none) {
        return false;
    }
    if (Active[index].TeamIndex >= 0 && (player.PlayerReplicationInfo == none
        || player.PlayerReplicationInfo.Team == none
        || player.PlayerReplicationInfo.Team.TeamIndex != Active[index].TeamIndex)) {
        return false;
    }

    if (UsesCheckpointLives() && !Active[index].State.bPractice && !IsCheckpointPractice(player)
        && client.CheckpointLivesRemaining == 0) {
        return false;
    }

    useLimit = Active[index].State.History[Active[index].State.Current].UseLimit;
    return useLimit <= 0 || Active[index].State.CurrentUses < useLimit;
}

private function PlayerStart FindCheckpointStagingStart(Controller player, class<Pawn> pawnClass, optional bool bReadOnly)
{
    local PlayerStart start;
    local BTClient_ClientReplication client;

    if (bReadOnly) {
        client = BT.GetRep(player);
    }

    foreach AllActors(class'PlayerStart', start) {
        if (BTServer_CheckPointNavigation(start) != none) {
            continue;
        }
        // ModeValidatePlayerStart may change the player's pawn override. During
        // placement checks, use the read-only solo start rule instead.
        if (bReadOnly) {
            if (BTServer_SoloMode(BT.CurMode) != none && client != none && client.PlayingLevel != none) {
                if (!client.PlayingLevel.IsValidPlayerStart(player, start)) {
                    continue;
                }
            } else if (ASGameInfo(Level.Game) != none) {
                if (!start.bEnabled) {
                    continue;
                }
            } else if (player.PlayerReplicationInfo == none
                || (player.PlayerReplicationInfo.Team == none && start.TeamNumber != 255)
                || (player.PlayerReplicationInfo.Team != none
                    && start.TeamNumber != player.PlayerReplicationInfo.Team.TeamIndex)) {
                continue;
            }
        } else if (!BT.CurMode.ModeValidatePlayerStart(player, start)) {
            continue;
        }
        if (FitsCheckpointCylinder(self, player.Pawn, start.Location, pawnClass, false)) {
            return start;
        }
    }

    return none;
}

private function bool PlaceCrouchedCheckpointPawn(Pawn pawn, PlayerController player, vector location)
{
    local bool bMoved, bWantedCrouch;
    local Actor.EPhysics spawnPhysics;

    if (!pawn.bCanCrouch) {
        return false;
    }

    spawnPhysics = pawn.Physics;
    bWantedCrouch = pawn.bWantsToCrouch;
    MovingMapCheckpointPlayer = player;
    pawn.SetPhysics(PHYS_Walking);
    pawn.ShouldCrouch(true);
    pawn.AutonomousPhysics(0.001);
    if (pawn.bIsCrouched) {
        bMoved = pawn.SetLocation(location);
    }
    if (!bMoved) {
        pawn.SetPhysics(PHYS_Walking);
        pawn.ShouldCrouch(bWantedCrouch);
        pawn.AutonomousPhysics(0.001);
    }
    pawn.SetPhysics(spawnPhysics);
    MovingMapCheckpointPlayer = none;

    return bMoved;
}

private function HandleFailedCheckpointSpawn(
    Controller player,
    BTClient_ClientReplication client,
    int index)
{
    if (index < 0 || !Active[index].bSpawnPending || IsRestoringCheckpoint(player)) {
        return;
    }

    if (Active[index].Start != none && Active[index].StagingStart != none
        && player.Pawn != none && player.Pawn.LastStartSpot == Active[index].Start) {
        player.Pawn.LastStartSpot = Active[index].StagingStart;
        player.Pawn.Anchor = Active[index].StagingStart;
        player.StartSpot = Active[index].StagingStart;
    }
    FailCheckpointSpawn(index, client, "spawn used a different start");
}

final function bool IsRestoringCheckpoint(Controller player)
{
    return player != none && RestoringPlayer == player;
}

final function bool IsCheckpointSpawnFailed(Controller player)
{
    local int index;

    index = FindActive(player);
    return HasActiveCheckpoint(index) && Active[index].bSpawnFailed;
}

private function PrepareFailedCheckpointFallback(Pawn pawn, BTClient_ClientReplication client, int index)
{
    local PlayerController player;
    local BTCheckpointReplicationInfo checkpointInfo;

    if (!SupportsCheckpointHistory() || IsRestoringCheckpoint(Controller(client.Owner))) {
        return;
    }
    player = PlayerController(pawn.Controller);
    checkpointInfo = GetOrCreateCheckpointReplicationInfo(client);
    if (player == none || checkpointInfo == none) {
        return;
    }

    // The fallback must not become a fresh eligible run. Keep the existing
    // clock and history while restricting the pawn to practice.
    Active[index].State.bPractice = true;
    EnterPractice(player, checkpointInfo);
    ApplyPracticeToPawn(pawn);
    client.ResumeRunTimer();
    if (BT.GhostManager != none && BT.GhostManager.Saver != none) {
        DiscardPlayerRecording(player);
    }
    InvalidateHistoryFrames(index, -1);
    NotifyCheckpointStateChanged(client, checkpointInfo);
}

private function int GetSnapshotId(int index, int snapshotIndex)
{
    return Active[index].State.FirstSnapshotId + snapshotIndex + 1;
}

final function bool ApplyCheckpointSpawn(Pawn pawn, BTClient_ClientReplication client)
{
    local int index, savedIndex;
    local BTCheckpointData.CheckpointSnapshot snapshot;
    local PlayerController player;
    local BTCheckpointReplicationInfo checkpointInfo;
    local bool bPractice, bHasDraft, bLimited, bMoved;
    local BTGhostRecorder recorder;

    player = PlayerController(pawn.Controller);
    index = FindActive(player);
    bLimited = UsesCheckpointLives() && client != none && !IsCheckpointPractice(player)
        && (index < 0 || !Active[index].State.bPractice);
    if (player == none
        || client == none
        || !HasActiveCheckpoint(index)
        || Active[index].Start == none
        || pawn.LastStartSpot != Active[index].Start) {
        if (client != none && !IsRestoringCheckpoint(player)) {
            client.ClientSpawnPawn = none;
            if (index >= 0 && !Active[index].bSpawnPending && !Active[index].bSpawnFailed) {
                Active[index].UsedMapCheckpointVolumes.Length = 0;
            }
            HandleFailedCheckpointSpawn(player, client, index);
            if (index >= 0 && Active[index].bSpawnFailed) {
                PrepareFailedCheckpointFallback(pawn, client, index);
            }
            if (bLimited && (index < 0 || !Active[index].bSpawnFailed)) {
                ApplyNormalSpawnLives(player, client);
            }
            if (index < 0 || !Active[index].bSpawnFailed) {
                ClearCheckpointSpawnState(client);
            }
        }
        return false;
    }

    if (bLimited && Active[index].bSpawnApplied) {
        // Assault can replace the pawn class immediately after spawning it at the checkpoint.
        client.ClientSpawnPawn = pawn;
        return true;
    }

    checkpointInfo = GetOrCreateCheckpointReplicationInfo(client);
    if (checkpointInfo == none) {
        HandleFailedCheckpointSpawn(player, client, index);
        return false;
    }

    snapshot = Active[index].State.History[Active[index].State.Current];
    bPractice = IsCheckpointPractice(player) || Active[index].State.bPractice || snapshot.bGhostCheckpoint;
    if (snapshot.bMapSpawnCrouched) {
        bMoved = PlaceCrouchedCheckpointPawn(pawn, player, snapshot.Location);
    } else {
        bMoved = pawn.SetLocation(snapshot.Location);
    }
    if (!bMoved) {
        FailCheckpointSpawn(index, client, "pawn relocation failed");
        PrepareFailedCheckpointFallback(pawn, client, index);
        if (Active[index].StagingStart != none && !IsRestoringCheckpoint(player)) {
            pawn.LastStartSpot = Active[index].StagingStart;
            pawn.Anchor = Active[index].StagingStart;
            player.StartSpot = Active[index].StagingStart;
        }
        return false;
    }

    if (bPractice) {
        BlockCheckpointInteractions(pawn);
    }
    if (snapshot.bMapSpawnCrouched) {
        Active[index].Start.SetCollisionSize(pawn.CollisionRadius, pawn.CollisionHeight);
    }
    Active[index].Start.SetLocation(pawn.Location);
    pawn.Anchor = Active[index].Start;
    player.ClientSetLocation(pawn.Location, snapshot.Rotation);

    Active[index].bSpawnPending = false;
    client.ClientSpawnPawn = pawn;
    checkpointInfo.bSpawnedAtCheckpoint = true;
    if (snapshot.bPlayerSet && !bPractice && !PlayerSetCheckpointCanCompleteMap()) {
        BlockCheckpointInteractions(pawn, true);
    }
    ApplyPlayerState(pawn, snapshot, SupportsCheckpointHistory() && !Active[index].bRecovering);
    if (bPractice) {
        EnterPractice(player, checkpointInfo);
    }
    ClearPendingUseReset(player);
    Active[index].bSpawnApplied = true;
    SetCheckpointResumeAvailable(client, false);
    client.bCheckpointCleared = false;
    checkpointInfo.bCheckpointHistoryEnabled = SupportsCheckpointHistory();
    checkpointInfo.bCheckpointHasLocation = true;
    checkpointInfo.CheckpointLocation = pawn.Location;
    checkpointInfo.bMapCheckpoint = !snapshot.bPlayerSet;
    checkpointInfo.bCheckpointWillRespawn = false;
    if (!Active[index].bRecovering) {
        ++Active[index].State.Uses;
        ++Active[index].State.CurrentUses;
    }
    if (bLimited && !bPractice) {
        BT.RoundSession.RecordCheckpointRespawn(client);
    }
    checkpointInfo.CheckpointUses = Active[index].State.Uses;
    checkpointInfo.CheckpointNumber = GetSnapshotId(index, Active[index].State.Current);
    if (bLimited && !bPractice) {
        client.bRestoreCheckpointLives = false;
        client.bCheckpointLivesSpawn = true;
        --client.CheckpointLivesRemaining;
        checkpointInfo.bCheckpointWillRespawn = CanUseActiveCheckpoint(index, client);
        NotifyCheckpointRespawn(player, pawn, client.CheckpointLivesRemaining);
    }
    NotifyCheckpointStateChanged(client, checkpointInfo);

    if (Active[index].bRecovering) {
        // Recovery is practice. Keep the live clock and never splice an old ghost into it.
        if (BT.GhostManager != none && BT.GhostManager.Saver != none) {
            DiscardPlayerRecording(player);
        }
        InvalidateHistoryFrames(index, -1);
        Active[index].bRecovering = false;
    } else if (snapshot.bGhostCheckpoint || Active[index].bRestoreTimeline) {
        client.RestoreCheckpointTimer(snapshot.ElapsedTime);
    } else if (BT.bSoloMap) {
        client.ResumeRunTimer();
    }

    if (Active[index].bRestoreTimeline) {
        savedIndex = Active[index].SavedRunIndex;
        if (BT.GhostManager != none && BT.GhostManager.Saver != none) {
            if (savedIndex >= 0 && Storage != none && savedIndex < Storage.SavedRuns.Length) {
                bHasDraft = ResumeGhostDraft(player, savedIndex, snapshot.RecordedFrameCount, snapshot.ElapsedTime);
            } else {
                recorder = BT.GhostManager.Saver.FindPlayerRecorder(player);
                if (snapshot.RecordedFrameCount >= 0 && recorder != none
                    && recorder.FrameCount >= snapshot.RecordedFrameCount) {
                    BT.GhostManager.Saver.RewindPlayerRecording(player, snapshot.RecordedFrameCount, snapshot.ElapsedTime);
                    bHasDraft = true;
                } else {
                    DiscardPlayerRecording(player);
                }
            }
        }
        if (bHasDraft) {
            InvalidateHistoryFrames(index, snapshot.RecordedFrameCount);
        } else {
            InvalidateHistoryFrames(index, -1);
        }
        Active[index].bRestoreTimeline = false;
        Active[index].SavedRunIndex = -1;
    }

    return true;
}

private function ApplyNormalSpawnLives(Controller player, BTClient_ClientReplication client)
{
    client.bCheckpointLivesSpawn = false;
    if (client.CheckpointLivesRemaining == 0) {
        DetachCheckpoint(player);
        if (!client.bRestoreCheckpointLives && !client.bForcedCheckpointRespawn) {
            client.CheckpointLivesRemaining = 1;
        }
    }
    client.bRestoreCheckpointLives = false;
    if (client.CPRI != none) {
        NotifyCheckpointStateChanged(client, client.CPRI);
    } else {
        client.NetUpdateTime = Level.TimeSeconds - 1;
    }
}

final function ClearDepletedCheckpoint(Controller player)
{
    local BTClient_ClientReplication client;

    if (player != none && player.PlayerReplicationInfo != none
        && UsesCheckpointLives() && !IsCheckpointPractice(player)) {
        client = BT.GetRep(player);
        if (client != none && client.CheckpointLivesRemaining == 0) {
            if (HasActiveCheckpoint(FindActive(player))) {
                Log("Clearing depleted checkpoint for" @ player @ "on" @ BT.CurrentMapName, 'BTCheckpoints');
            }
            DetachCheckpoint(player);
        }
    }
}

final function QueueCheckpointRelocation(Pawn pawn, BTClient_ClientReplication client)
{
    local int i;

    if (!UsesCheckpointLives() || client.bForcedCheckpointRespawn || IsCheckpointPractice(pawn.Controller)
        || pawn.Controller.StartSpot == none
        || (pawn.Controller.StartSpot == pawn.LastStartSpot && client.CheckpointLivesRemaining > 0
            && BTServer_CheckPointNavigation(pawn.LastStartSpot) == none)) {
        return;
    }

    for (i = 0; i < PendingCheckpointRelocations.Length; ++i) {
        if (PendingCheckpointRelocations[i] == pawn) {
            return;
        }
    }
    PendingCheckpointRelocations[PendingCheckpointRelocations.Length] = pawn;
    Enable('Tick');
}

event Tick(float delta)
{
    local Pawn pawn;

    while (PendingCheckpointRelocations.Length > 0) {
        pawn = PendingCheckpointRelocations[PendingCheckpointRelocations.Length - 1];
        PendingCheckpointRelocations.Remove(PendingCheckpointRelocations.Length - 1, 1);
        if (pawn != none && pawn.Controller != none && pawn.Controller.PlayerReplicationInfo != none) {
            ResolveCheckpointRelocation(PlayerController(pawn.Controller), BT.GetRep(pawn.Controller));
        }
    }
    Disable('Tick');
}

private function ResolveCheckpointRelocation(PlayerController player, BTClient_ClientReplication client)
{
    local int index;
    local Pawn pawn;
    local PlayerStart start;

    if (player == none || client == none || IsCheckpointPractice(player)) {
        return;
    }
    pawn = player.Pawn;
    start = PlayerStart(player.StartSpot);
    // Assault can move the existing pawn to a start instead of creating a new pawn.
    if (pawn == none || pawn.Health <= 0 || start == none
        || VSize(pawn.Location - start.Location) > 1.0) {
        return;
    }

    index = FindActive(player);
    if (HasActiveCheckpoint(index) && start == Active[index].Start && !Active[index].bSpawnApplied
        && CanUseActiveCheckpoint(index, client)) {
        pawn.LastStartSpot = start;
        ApplyCheckpointSpawn(pawn, client);
    } else if (BTServer_CheckPointNavigation(start) == none && pawn.LastStartSpot != start) {
        pawn.LastStartSpot = start;
        client.ClientSpawnPawn = none;
        ApplyNormalSpawnLives(player, client);
        ClearCheckpointSpawnState(client);
        RefreshCheckpointAvailability(client, pawn);
    }
}

private function InvalidateHistoryFrames(int index, int frameCount)
{
    local int i;

    for (i = 0; i < Active[index].State.History.Length; ++i) {
        if (Active[index].State.History[i].RecordedFrameCount > frameCount) {
            Active[index].State.History[i].RecordedFrameCount = -1;
        }
    }
}

final function InvalidateCheckpointRecording(Controller player)
{
    local int index;

    index = FindActive(player);
    if (SupportsCheckpointHistory() && HasActiveCheckpoint(index)) {
        InvalidateHistoryFrames(index, -1);
    }
}

private function bool CanOpenHistory(BTClient_ClientReplication client)
{
    local PlayerController player;
    local int index;

    if (!SupportsCheckpointHistory() || client.CPRI == none) {
        return false;
    }

    player = PlayerController(client.Owner);
    if (player == none) {
        return false;
    }

    if (!client.CPRI.IsNearCheckpointHistory(player.Pawn)) {
        return false;
    }

    index = FindActive(player);
    return HasActiveCheckpoint(index) && Active[index].LevelName == GetPlayerLevelName(client);
}

final function string SendCheckpointHistory(BTClient_ClientReplication client, int requestId)
{
    local PlayerController player;
    local int index, i, savedIndex;
    local string label, errorText;

    player = PlayerController(client.Owner);
    if (player != none && client.IsAtCheckpointResumeSpawn(player.Pawn)) {
        savedIndex = FindSavedRun(GetPlayerGuid(client), GetPlayerLevelName(client));
        errorText = GetCheckpointResumeError(player, savedIndex);
        if (errorText != "") {
            return errorText;
        }

        i = Storage.SavedRuns[savedIndex].State.Current;
        client.ClientCheckpointHistoryEntry(requestId, 0, Storage.SavedRuns[savedIndex].State.History[i].ElapsedTime, false, "Saved checkpoint");
        return "";
    }

    if (CanOpenHistory(client)) {
        index = FindActive(player);
        for (i = 0; i < Active[index].State.History.Length; ++i) {
            label = "Checkpoint" @ GetSnapshotId(index, i);
            if (Active[index].State.History[i].bGhostCheckpoint) {
                label @= "(ghost)";
            }

            if (i == Active[index].State.Current && Active[index].bSpawnFailed) {
                label @= "(recovery)";
            }
            client.ClientCheckpointHistoryEntry(requestId, GetSnapshotId(index, i), Active[index].State.History[i].ElapsedTime,
                i == Active[index].State.Current && !Active[index].bSpawnFailed, label);
        }
        return "";
    }

    return "No checkpoint is available here.";
}

final function string ClearCheckpointFromMenu(BTClient_ClientReplication client)
{
    local PlayerController player;

    player = PlayerController(client.Owner);
    if (player == none || (!CanOpenHistory(client) && !client.IsAtCheckpointResumeSpawn(player.Pawn))) {
        return "Return to your checkpoint or level start to clear it.";
    }
    if (BT.bQuickStart || Level.Game.bGameEnded) {
        return "Checkpoints cannot be cleared in this match state.";
    }
    if (!ClearPlayerCheckpoint(player)) {
        return "There is no checkpoint to clear.";
    }

    return "";
}

final function string RestoreCheckpointHistory(BTClient_ClientReplication client, int snapshotId)
{
    local PlayerController player;
    local int index, previous, previousUses;
    local bool bPreviousPractice, bPreviousFailed;

    if (!CanOpenHistory(client)) {
        return "Return to your checkpoint to restore an earlier one.";
    }

    player = PlayerController(client.Owner);
    index = FindActive(player);
    snapshotId -= Active[index].State.FirstSnapshotId + 1;
    previous = Active[index].State.Current;
    if (snapshotId < 0 || snapshotId >= Active[index].State.History.Length
        || (snapshotId == previous && !Active[index].bSpawnFailed)) {
        return "That checkpoint is unavailable.";
    }
    if (!CanPlaceCheckpointSnapshot(player, Active[index].State.History[snapshotId], GetCheckpointPawnClass(player), true)) {
        return "There is still not enough room to respawn at that checkpoint.";
    }
    if (Active[index].State.History[snapshotId].UseLimit > 0
        && Active[index].State.CurrentUses >= Active[index].State.History[snapshotId].UseLimit) {
        return "That checkpoint has reached its use limit.";
    }

    bPreviousFailed = Active[index].bSpawnFailed;
    Active[index].bSpawnFailed = false;
    Active[index].bRecovering = bPreviousFailed;
    previousUses = Active[index].State.CurrentUses;
    bPreviousPractice = Active[index].State.bPractice;
    Active[index].State.Current = snapshotId;
    // Keep the existing use count when recovering; it must never replenish lives.
    if (!bPreviousFailed) {
        Active[index].State.CurrentUses = 0;
    }
    Active[index].State.bPractice = true;
    // Recovery enters practice without rewinding the live run timer.
    Active[index].bRestoreTimeline = !bPreviousFailed && snapshotId != previous;

    if (!RestartFromCheckpoint(player)) {
        Active[index].State.Current = previous;
        Active[index].State.CurrentUses = previousUses;
        Active[index].State.bPractice = bPreviousPractice;
        Active[index].bSpawnFailed = bPreviousFailed;
        Active[index].bRecovering = false;
        Active[index].bRestoreTimeline = false;
        return "Could not respawn at that checkpoint.";
    }

    return "";
}

private function EnterPractice(Controller player, BTCheckpointReplicationInfo checkpointInfo)
{
    if (!IsCheckpointPractice(player)) {
        PracticePlayers[PracticePlayers.Length] = player;
    }

    checkpointInfo.bCheckpointPractice = true;
}

final function ApplyPracticeToPawn(Pawn pawn, optional bool bInteractionsBlocked, optional Pawn oldPawn)
{
    local Projectile shot;

    if (!bInteractionsBlocked) {
        BlockCheckpointInteractions(pawn);
    }
    pawn.bNoWeaponFiring = false;

    if (pawn.Weapon != none) {
        pawn.Weapon.ImmediateStopFire();
    }
    foreach DynamicActors(class'Projectile', shot) {
        if (shot.Instigator == pawn || (oldPawn != none && shot.Instigator == oldPawn)) {
            shot.Destroy();
        }
    }
}

private function BlockCheckpointInteractions(Pawn pawn, optional bool bAddTriggerSafety)
{
    local BTServer_ClientSpawnInfo triggerSafety;

    pawn.bCanUse = false;
    // Stock destroyable objectives scale damage from the pawn without calling GameRules.NetDamage.
    // pawn.DamageScaling = 0.0;
    // pawn.bBlockZeroExtentTraces = false;
    pawn.bBlockNonZeroExtentTraces = false;
    if (pawn.bCollideActors || pawn.bBlockActors || pawn.bBlockPlayers) {
        pawn.SetCollision(false, false, false);
    }

    if (bAddTriggerSafety) {
        triggerSafety = Spawn(class'BTServer_ClientSpawnInfo', pawn);
        triggerSafety.BT = BT;
    }
}

private function bool RestartFromCheckpoint(PlayerController player)
{
    local Pawn oldPawn;
    local BTServer_CheckPointNavigation oldStart;
    local NavigationPoint oldControllerStart;
    local BTClient_ClientReplication client;
    local byte oldSpawnPing;
    local bool bOldCollideActors, bOldBlockActors, bOldBlockPlayers;
    local int index;

    index = FindActive(player);
    if (!HasActiveCheckpoint(index)) {
        return false;
    }

    Active[index].bSpawnApplied = false;
    oldStart = Active[index].Start;
    Active[index].Start = none;
    oldControllerStart = player.StartSpot;
    oldPawn = player.Pawn;
    client = BT.GetRep(player);
    oldSpawnPing = client.SpawnPing;
    if (oldPawn != none) {
        bOldCollideActors = oldPawn.bCollideActors;
        bOldBlockActors = oldPawn.bBlockActors;
        bOldBlockPlayers = oldPawn.bBlockPlayers;
        oldPawn.SetCollision(false, false, false);
    }

    RestoringPlayer = player;
    Level.Game.RestartPlayer(player);
    RestoringPlayer = none;
    if (player.Pawn == none || player.Pawn == oldPawn || !Active[index].bSpawnApplied) {
        player.StartSpot = oldControllerStart;
        if (player.Pawn != none && player.Pawn != oldPawn) {
            player.Pawn.Destroy();
        }
        if (oldPawn != none && !oldPawn.bDeleteMe) {
            oldPawn.SetCollision(bOldCollideActors, bOldBlockActors, bOldBlockPlayers);
            player.Pawn = oldPawn;
            player.Possess(oldPawn);
        }
        client.myPawn = player.Pawn;
        client.SpawnPing = oldSpawnPing;
        client.NetUpdateTime = Level.TimeSeconds - 1;
        if (Active[index].Start != none) {
            Active[index].Start.Destroy();
        }
        Active[index].Start = oldStart;
        return false;
    }

    if (IsCheckpointPractice(player)) {
        ApplyPracticeToPawn(player.Pawn, true, oldPawn);
    }
    if (oldPawn != none && !oldPawn.bDeleteMe) {
        oldPawn.Destroy();
    }
    if (oldStart != none) {
        oldStart.Destroy();
    }

    return true;
}

final function string ResumeSavedCheckpoint(PlayerController player)
{
    local BTClient_ClientReplication client;
    local int index, savedIndex, current, firstSnapshot;
    local string resumeError;

    if (player.Pawn == none || player.Pawn.Health <= 0 || player.PlayerReplicationInfo == none
        || player.PlayerReplicationInfo.bOnlySpectator) {
        return "Spawn in the saved level before resuming your checkpoint.";
    }

    client = BT.GetRep(player);
    if (client == none || GetPlayerLevelName(client) == "") {
        return "Enter the saved level before resuming your checkpoint.";
    }
    if (HasActiveCheckpoint(FindActive(player))) {
        return "You already have an active checkpoint.";
    }
    savedIndex = FindSavedRun(GetPlayerGuid(client), GetPlayerLevelName(client));
    resumeError = GetCheckpointResumeError(player, savedIndex);
    if (resumeError != "") {
        return resumeError;
    }
    current = Storage.SavedRuns[savedIndex].State.Current;

    index = FindOrCreateActive(player, GetPlayerLevelName(client));
    Active[index].State = Storage.SavedRuns[savedIndex].State;
    Active[index].bRestoreTimeline = true;
    Active[index].SavedRunIndex = savedIndex;
    Active[index].State.bPractice = Active[index].State.bPractice || IsCheckpointPractice(player)
        || Active[index].State.History[current].bGhostCheckpoint;
    if (Active[index].State.History.Length > MAX_CHECKPOINT_HISTORY) {
        firstSnapshot = Min(current, Active[index].State.History.Length - MAX_CHECKPOINT_HISTORY);
        Active[index].State.History.Remove(0, firstSnapshot);
        Active[index].State.History.Length = MAX_CHECKPOINT_HISTORY;
        Active[index].State.FirstSnapshotId += firstSnapshot;
        Active[index].State.Current -= firstSnapshot;
    }

    if (!RestartFromCheckpoint(player)) {
        Active.Remove(index, 1);
        return "The checkpoint was found, but you could not respawn there.";
    }

    return "";
}

private function string GetCheckpointResumeError(PlayerController player, int savedIndex, optional bool bCheckingAvailability)
{
    local int current;

    if (!SupportsCheckpointHistory() || BT.IsCompetitiveTeamModeActive() || Level.Game.bGameEnded
        || (BT.bQuickStart && !bCheckingAvailability)) {
        return "Checkpoints cannot be resumed in this match state.";
    }
    if (savedIndex < 0) {
        return "No saved checkpoint was found for this level.";
    }
    current = Storage.SavedRuns[savedIndex].State.Current;
    if (current < 0 || current >= Storage.SavedRuns[savedIndex].State.History.Length) {
        return "This saved checkpoint has no valid snapshot.";
    }
    if (Storage.SavedRuns[savedIndex].State.History[current].bPlayerSet && !BT.CurMode.CanSetClientSpawn(player)) {
        return "Checkpoint use is disabled for this trials mode.";
    }
    if (Storage.SavedRuns[savedIndex].State.History[current].UseLimit > 0
        && Storage.SavedRuns[savedIndex].State.CurrentUses >= Storage.SavedRuns[savedIndex].State.History[current].UseLimit) {
        return "This saved checkpoint has reached its use limit.";
    }
    return "";
}

final function bool HasSavedCheckpoint(BTClient_ClientReplication client, BTClient_LevelReplication levelRep)
{
    if (!SupportsCheckpointHistory() || client == none || levelRep == none || PlayerController(client.Owner) == none) {
        return false;
    }

    return GetCheckpointResumeError(PlayerController(client.Owner),
        FindSavedRun(GetPlayerGuid(client), levelRep.GetFullName(BT.CurrentMapName)), true) == "";
}

final function RefreshCheckpointAvailability(BTClient_ClientReplication client, Pawn pawn)
{
    local BTClient_LevelReplication levelRep;
    local BTCheckpointReplicationInfo checkpointInfo;
    local NavigationPoint start;
    local int index;

    index = FindActive(Controller(client.Owner));
    if (HasActiveCheckpoint(index) && Active[index].bSpawnFailed) {
        checkpointInfo = GetOrCreateCheckpointReplicationInfo(client);
        if (checkpointInfo != none) {
            checkpointInfo.bCheckpointHistoryEnabled = SupportsCheckpointHistory();
            checkpointInfo.bCheckpointRecoveryAvailable = SupportsCheckpointHistory()
                && pawn != none && pawn.LastStartSpot != none && BTServer_CheckPointNavigation(pawn.LastStartSpot) == none;
            if (checkpointInfo.bCheckpointRecoveryAvailable) {
                checkpointInfo.CheckpointRecoveryStart = pawn.LastStartSpot.Location;
            }
            NotifyCheckpointStateChanged(client, checkpointInfo);
        }
        return;
    }

    if (!SupportsCheckpointHistory()) {
        index = FindActive(Controller(client.Owner));
        if (index < 0) {
            index = ReattachRoundCheckpoint(client);
        }
        if (CanUseActiveCheckpoint(index, client) && (pawn == none || client.ClientSpawnPawn != pawn)) {
            checkpointInfo = GetOrCreateCheckpointReplicationInfo(client);
            if (checkpointInfo != none) {
                checkpointInfo.bCheckpointHasLocation = true;
                checkpointInfo.CheckpointLocation = Active[index].State.History[Active[index].State.Current].Location;
                checkpointInfo.bMapCheckpoint = !Active[index].State.History[Active[index].State.Current].bPlayerSet;
                checkpointInfo.bCheckpointWillRespawn = true;
                checkpointInfo.CheckpointUses = Active[index].State.Uses;
                checkpointInfo.CheckpointNumber = GetSnapshotId(index, Active[index].State.Current);
                NotifyCheckpointStateChanged(client, checkpointInfo);
            }
        }
        return;
    }

    levelRep = client.PlayingLevel;
    if (levelRep == none) {
        levelRep = BT.MRI.MapLevel;
    }
    if (pawn != none && pawn.LastStartSpot != none
        && BTServer_CheckPointNavigation(pawn.LastStartSpot) == none) {
        start = pawn.LastStartSpot;
    }
    SetCheckpointResumeAvailable(client, start != none && !HasActiveCheckpoint(FindActive(Controller(client.Owner)))
        && HasSavedCheckpoint(client, levelRep), start);
}

private function SetCheckpointResumeAvailable(BTClient_ClientReplication client, bool bAvailable, optional NavigationPoint start)
{
    if (client.bCanResumeCheckpoint == bAvailable && (!bAvailable || client.CheckpointResumeStart == start.Location)) {
        return;
    }

    client.bCanResumeCheckpoint = bAvailable;
    if (bAvailable) {
        client.CheckpointResumeStart = start.Location;
    }
    client.NetUpdateTime = Level.TimeSeconds - 1;
}

final function SavePlayerCheckpoint(Controller player, optional bool bKeepForReconnect)
{
    local int index;

    if (bKeepForReconnect) {
        SaveCheckpointLives(player);
    }
    index = FindActive(player);
    if (HasActiveCheckpoint(index)) {
        if (SupportsCheckpointHistory()) {
            if (player.PlayerReplicationInfo != none) {
                SaveActiveCheckpoint(player, index);
            }
        } else if (bKeepForReconnect && Active[index].PlayerGuid != "") {
            // The round reset discards these snapshots along with the connected players' checkpoints.
            Active[index].State.bPractice = IsCheckpointPractice(player);
            if (Active[index].Start != none) {
                Active[index].Start.Destroy();
                Active[index].Start = none;
            }
            Active[index].Player = none;
            ClearPendingUseReset(player);
            return;
        }
    }
    DetachCheckpoint(player);
}

private function int ReattachRoundCheckpoint(BTClient_ClientReplication client)
{
    local PlayerController player;
    local string guid;
    local int i;

    if (SupportsCheckpointHistory()) {
        return -1;
    }
    player = PlayerController(client.Owner);
    if (player == none) {
        return -1;
    }
    guid = GetPlayerGuid(client);
    if (guid == "") {
        return -1;
    }

    for (i = 0; i < Active.Length; ++i) {
        if (Active[i].Player == none && Active[i].PlayerGuid == guid && Active[i].LevelName == GetPlayerLevelName(client)) {
            Active[i].Player = player;
            return i;
        }
    }
    return -1;
}

private function SaveActiveCheckpoint(Controller player, int index)
{
    local BTClient_ClientReplication client;
    local string guid, levelName;
    local int savedIndex, frameCount;

    client = BT.GetRep(player);
    guid = GetPlayerGuid(client);
    levelName = Active[index].LevelName;
    if (guid == "" || levelName == "" || !LoadStorage(true)) {
        return;
    }

    savedIndex = FindOrCreateSavedRun(guid, levelName);
    frameCount = Active[index].State.History[Active[index].State.Current].RecordedFrameCount;
    if (frameCount <= 0) {
        CancelPendingGhostDraft(savedIndex, false);
        RetireGhostDraft(savedIndex);
    } else if (!QueueGhostDraft(player, savedIndex, client.PlayerIndex, frameCount)
        && (Storage.SavedRuns[savedIndex].DraftPackageName != "" || FindPendingGhostDraft(savedIndex) >= 0)) {
        return;
    }

    Storage.SavedRuns[savedIndex].State = Active[index].State;
    Storage.SavedRuns[savedIndex].State.bPractice = IsCheckpointPractice(player);
    bDirty = true;
    if (TimerRate <= 0.0 || (GhostDraftQueue.Length > 0 && TimerRate > 0.2)) {
        SetTimer(0.2, true);
    }
}

private function bool QueueGhostDraft(Controller player, int savedIndex, int playerIndex, int frameCount)
{
    local int mapIndex, index;
    local BTGhostRecorder recorder;

    if (BT.GhostManager == none || BT.GhostManager.Saver == none
        || playerIndex < 0 || playerIndex >= BT.PDat.Player.Length
        || BT.PDat.Player[playerIndex].PLID != Storage.SavedRuns[savedIndex].PlayerGuid) {
        return false;
    }
    mapIndex = BT.RDat.FindRecord(Storage.SavedRuns[savedIndex].LevelName);
    if (mapIndex < 0) {
        return false;
    }
    recorder = BT.GhostManager.Saver.FindPlayerRecorder(player);
    if (recorder == none || recorder.FrameCount < frameCount) {
        return false;
    }

    recorder = BT.GhostManager.Saver.TakePlayerRecorder(player);
    // Keep the frozen recording alive after its original controller disconnects or starts a new run.
    recorder.SetOwner(self);
    recorder.Timeline.TrimTimeline(frameCount);
    CancelPendingGhostDraft(savedIndex, true);
    index = GhostDraftQueue.Length;
    GhostDraftQueue.Length = index + 1;
    GhostDraftQueue[index].SavedIndex = savedIndex;
    GhostDraftQueue[index].PlayerIndex = playerIndex;
    GhostDraftQueue[index].MapIndex = mapIndex;
    GhostDraftQueue[index].Recorder = recorder;
    GhostDraftQueue[index].FrameCount = frameCount;
    GhostDraftQueue[index].PreviousRun = Storage.SavedRuns[savedIndex];
    return true;
}

private function string AllocateGhostDraftPackage(int playerIndex, int mapIndex, string previousPackage)
{
    local Manifest manifest;
    local int i, suffix;
    local string stem, candidate;

    stem = "BTGhostDraft_" $ playerIndex $ "_" $ mapIndex;
    candidate = stem;
    manifest = Level.Game.GetSavedGames();
    // Replacements keep the prior package intact until the checkpoint points at the new one.
    while (true) {
        if (candidate != previousPackage) {
            if (manifest == none) {
                return candidate;
            }
            for (i = 0; i < manifest.ManifestEntries.Length; ++i) {
                if (manifest.ManifestEntries[i] ~= candidate || manifest.ManifestEntries[i] ~= (candidate $ ".uvx")) {
                    break;
                }
            }
            if (i == manifest.ManifestEntries.Length) {
                return candidate;
            }
        }
        ++suffix;
        candidate = stem $ "_" $ suffix;
    }
}

private function ClearGhostDraft(int savedIndex)
{
    CancelPendingGhostDraft(savedIndex, false);
    RetireGhostDraft(savedIndex);
}

private function CancelPendingGhostDraft(int savedIndex, bool bRestorePrevious)
{
    local int i;

    i = FindPendingGhostDraft(savedIndex);
    if (i >= 0) {
        if (bRestorePrevious && GhostDraftQueue[i].PreviousRun.DraftPackageName != "") {
            Storage.SavedRuns[savedIndex] = GhostDraftQueue[i].PreviousRun;
        }
        ReleaseGhostDraftJob(i);
    }
}

private function int FindPendingGhostDraft(int savedIndex)
{
    local int i;

    for (i = 0; i < GhostDraftQueue.Length; ++i) {
        if (GhostDraftQueue[i].SavedIndex == savedIndex) {
            return i;
        }
    }

    return -1;
}

private function RetireGhostDraft(int savedIndex)
{
    local string draftPackage;

    draftPackage = Storage.SavedRuns[savedIndex].DraftPackageName;
    if (draftPackage != "") {
        RetiredGhostDrafts[RetiredGhostDrafts.Length] = draftPackage;
        Storage.SavedRuns[savedIndex].DraftPackageName = "";
    }
}

private function ReleaseGhostDraftJob(int index)
{
    if (GhostDraftQueue[index].Recorder != none) {
        GhostDraftQueue[index].Recorder.Destroy();
    }
    GhostDraftQueue.Remove(index, 1);
}

private function FailGhostDraftSave()
{
    local int savedIndex;

    if (++GhostDraftQueue[0].SaveAttempts < 3) {
        return;
    }

    savedIndex = GhostDraftQueue[0].SavedIndex;
    CancelPendingGhostDraft(savedIndex, true);
}

private function ProcessGhostDraft(bool bDrain)
{
    local BTGhostDataDraft data;
    local BTGhostRecorder recorder;
    local string draftPackage;
    local int savedIndex, firstFrame, lastFrame, frameCount, i;
    local int firstVelocity, lastVelocity, firstAcceleration, lastAcceleration;
    local int firstRotation, lastRotation;

    savedIndex = GhostDraftQueue[0].SavedIndex;
    recorder = GhostDraftQueue[0].Recorder;
    frameCount = GhostDraftQueue[0].FrameCount;
    if (recorder == none || frameCount == 0) {
        CancelPendingGhostDraft(savedIndex, true);
        return;
    }

    data = GhostDraftQueue[0].Data;
    draftPackage = GhostDraftQueue[0].PackageName;
    if (data == none) {
        draftPackage = AllocateGhostDraftPackage(GhostDraftQueue[0].PlayerIndex, GhostDraftQueue[0].MapIndex,
            Storage.SavedRuns[savedIndex].DraftPackageName);
        data = Level.Game.CreateDataObject(class'BTGhostDataDraft', GHOST_DRAFT_OBJECT, draftPackage);
        if (data == none) {
            Warn("Could not create ghost draft package" @ draftPackage);
            FailGhostDraftSave();
            return;
        }

        data.Draft.PlayerGuid = Storage.SavedRuns[savedIndex].PlayerGuid;
        data.Draft.PlayerId = GhostDraftQueue[0].PlayerIndex + 1;
        data.Draft.MapName = Storage.SavedRuns[savedIndex].LevelName;
        data.Draft.MapId = GhostDraftQueue[0].MapIndex + 1;
        data.Draft.FramesPerSecond = recorder.FramesPerSecond;
        data.Timeline = recorder.Timeline.Timeline;
        GhostDraftQueue[0].Data = data;
        GhostDraftQueue[0].PackageName = draftPackage;
    }

    firstFrame = GhostDraftQueue[0].CopiedFrames;
    if (bDrain && firstFrame < frameCount) {
        data.Draft.Moves = recorder.Frames;
        data.Draft.Moves.Length = frameCount;
        data.Draft.VelocityFrames = recorder.VelocityFrames;
        data.Draft.VelocityFrames.Length = class'BTGhostData'.static.GetVelocityFrameCount(recorder.Frames, frameCount);
        data.Draft.AccelerationFrames = recorder.AccelerationFrames;
        data.Draft.AccelerationFrames.Length = class'BTGhostData'.static.GetAccelerationFrameCount(recorder.Frames, frameCount);
        data.Draft.RotationFrames = recorder.RotationFrames;
        data.Draft.RotationFrames.Length = class'BTGhostData'.static.GetRotationFrameCount(recorder.Frames, frameCount);
        GhostDraftQueue[0].CopiedFrames = frameCount;
    } else if (firstFrame < frameCount) {
        lastFrame = Min(firstFrame + GHOST_DRAFT_COPY_BATCH, frameCount);
        firstVelocity = class'BTGhostData'.static.GetVelocityFrameCount(recorder.Frames, firstFrame);
        lastVelocity = class'BTGhostData'.static.GetVelocityFrameCount(recorder.Frames, lastFrame);
        firstAcceleration = class'BTGhostData'.static.GetAccelerationFrameCount(recorder.Frames, firstFrame);
        lastAcceleration = class'BTGhostData'.static.GetAccelerationFrameCount(recorder.Frames, lastFrame);
        firstRotation = class'BTGhostData'.static.GetRotationFrameCount(recorder.Frames, firstFrame);
        lastRotation = class'BTGhostData'.static.GetRotationFrameCount(recorder.Frames, lastFrame);
        data.Draft.Moves.Length = lastFrame;
        data.Draft.VelocityFrames.Length = lastVelocity;
        data.Draft.AccelerationFrames.Length = lastAcceleration;
        data.Draft.RotationFrames.Length = lastRotation;
        for (i = firstFrame; i < lastFrame; ++i) {
            data.Draft.Moves[i] = recorder.Frames[i];
        }
        for (i = firstVelocity; i < lastVelocity; ++i) {
            data.Draft.VelocityFrames[i] = recorder.VelocityFrames[i];
        }
        for (i = firstAcceleration; i < lastAcceleration; ++i) {
            data.Draft.AccelerationFrames[i] = recorder.AccelerationFrames[i];
        }
        for (i = firstRotation; i < lastRotation; ++i) {
            data.Draft.RotationFrames[i] = recorder.RotationFrames[i];
        }
        GhostDraftQueue[0].CopiedFrames = lastFrame;
        // Serialize on a later timer tick, apart from the last batch of frame copies.
        return;
    }

    if (Level.Game.SavePackage(draftPackage)) {
        RetireGhostDraft(savedIndex);
        Storage.SavedRuns[savedIndex].DraftPackageName = draftPackage;
        bDirty = true;
        ReleaseGhostDraftJob(0);
    } else {
        Warn("Could not save ghost draft package" @ draftPackage);
        FailGhostDraftSave();
    }
}

private function bool ResumeGhostDraft(PlayerController player, int savedIndex, int expectedFrames, float elapsedTime)
{
    local BTGhostDataDraft data;
    local BTGhostRecorder recorder;
    local string draftPackage;
    local int i, playerId, mapId;
    local float elapsed;

    if (expectedFrames < 0) {
        DiscardPlayerRecording(player);
        return false;
    }
    if (expectedFrames == 0) {
        BT.GhostManager.Saver.RewindPlayerRecording(player, 0, elapsedTime);
        return true;
    }

    playerId = BT.FindPlayerId(Storage.SavedRuns[savedIndex].PlayerGuid);
    mapId = BT.RDat.FindRecord(Storage.SavedRuns[savedIndex].LevelName) + 1;
    if (playerId <= 0 || mapId <= 0) {
        DiscardPlayerRecording(player);
        return false;
    }

    i = FindPendingGhostDraft(savedIndex);
    if (i >= 0) {
        recorder = GhostDraftQueue[i].Recorder;
        if (recorder != none && GhostDraftQueue[i].FrameCount >= expectedFrames
            && GhostDraftQueue[i].PlayerIndex + 1 == playerId
            && GhostDraftQueue[i].MapIndex + 1 == mapId) {
            BT.GhostManager.Saver.ResumePlayerRecording(
                player,
                recorder.Frames,
                recorder.VelocityFrames,
                recorder.AccelerationFrames,
                recorder.RotationFrames,
                recorder.FramesPerSecond,
                expectedFrames,
                recorder.Timeline.Timeline,
                elapsedTime
            );
            return true;
        }
    } else {
        draftPackage = Storage.SavedRuns[savedIndex].DraftPackageName;
        if (draftPackage != "") {
            Clock(elapsed);
            data = Level.Game.LoadDataObject(class'BTGhostDataDraft', GHOST_DRAFT_OBJECT, draftPackage);
            UnClock(elapsed);
            BT.ReportSlowWork("checkpoint ghost draft loading", elapsed);
            if (data != none) {
                if (data.Draft.PlayerGuid == Storage.SavedRuns[savedIndex].PlayerGuid
                    && data.Draft.PlayerId == playerId
                    && data.Draft.MapName == Storage.SavedRuns[savedIndex].LevelName
                    && data.Draft.MapId == mapId
                    && data.Draft.Moves.Length >= expectedFrames) {
                    BT.GhostManager.Saver.ResumePlayerRecording(
                        player,
                        data.Draft.Moves,
                        data.Draft.VelocityFrames,
                        data.Draft.AccelerationFrames,
                        data.Draft.RotationFrames,
                        data.Draft.FramesPerSecond,
                        expectedFrames,
                        data.Timeline,
                        elapsedTime
                    );
                    return true;
                }
            }
        }
    }

    // A recording started here would omit the first part of the run.
    DiscardPlayerRecording(player);
    player.ClientMessage("Checkpoint restored. This run has no ghost recording because its draft is missing or incomplete.");
    return false;
}

private function DiscardPlayerRecording(Controller player)
{
    local BTGhostRecorder recorder;

    recorder = BT.GhostManager.Saver.TakePlayerRecorder(player);
    if (recorder != none) {
        recorder.Destroy();
    }
}

event Timer()
{
    if (GhostDraftQueue.Length > 0) {
        ProcessGhostDraft(false);
    }
    if (GhostDraftQueue.Length == 0) {
        FlushSavedCheckpoints();
        if (!bDirty) {
            SetTimer(0.0, false);
        } else if (TimerRate < 2.0) {
            SetTimer(2.0, true);
        }
    }
}

final function FlushSavedCheckpoints(optional bool bDrainGhostDrafts)
{
    local int i;

    if (bDrainGhostDrafts) {
        // Map travel cannot leave actor-owned recording jobs behind.
        while (GhostDraftQueue.Length > 0) {
            ProcessGhostDraft(true);
        }
    }
    if (GhostDraftQueue.Length > 0 || !bDirty || Storage == none) {
        return;
    }
    if (!Level.Game.SavePackage(CheckpointsDataPackageName)) {
        Warn("Could not save checkpoints for" @ BT.CurrentMapName);
        return;
    }

    bDirty = false;
    for (i = 0; i < RetiredGhostDrafts.Length; ++i) {
        Level.Game.DeletePackage(RetiredGhostDrafts[i]);
    }
    RetiredGhostDrafts.Length = 0;
}

static function CapturePlayerState(Pawn pawn, Actor destination, out BTCheckpointData.CheckpointSnapshot snapshot)
{
    local Inventory item;
    local Weapon weapon;
    local Volume remoteLocation;
    local ASPlayerReplicationInfo assaultPRI;

    snapshot.Health = pawn.Health;
    snapshot.Shield = pawn.ShieldStrength;
    snapshot.Weapons.Length = 0;
    snapshot.PrimaryAmmo.Length = 0;
    snapshot.SecondaryAmmo.Length = 0;
    snapshot.Keys.Length = 0;
    snapshot.KeyClass = none;
    snapshot.SelectedWeapon = none;
    if (pawn.Weapon != none) {
        snapshot.SelectedWeapon = pawn.Weapon.Class;
    }

    for (item = pawn.Inventory; item != none; item = item.Inventory) {
        weapon = Weapon(item);
        if (weapon != none) {
            snapshot.Weapons[snapshot.Weapons.Length] = weapon.Class;
            snapshot.PrimaryAmmo[snapshot.PrimaryAmmo.Length] = weapon.AmmoAmount(0);
            snapshot.SecondaryAmmo[snapshot.SecondaryAmmo.Length] = weapon.AmmoAmount(1);
        } else if (IsCheckpointKey(item)) {
            snapshot.KeyClass = item.Class;
            snapshot.Keys[snapshot.Keys.Length] = item.GetPropertyText("KeyName");
        }
    }

    assaultPRI = ASPlayerReplicationInfo(pawn.PlayerReplicationInfo);
    if (assaultPRI != none) {
        snapshot.Objectives = assaultPRI.DisabledObjectivesCount;
        snapshot.FinalObjective = assaultPRI.DisabledFinalObjective;
    }

    snapshot.Location = pawn.Location;
    snapshot.Rotation = pawn.Rotation;
    if (pawn.Controller != none) {
        snapshot.Rotation = pawn.Controller.Rotation;
    }
    snapshot.Velocity = pawn.Velocity;
    snapshot.Acceleration = pawn.Acceleration;
    snapshot.Physics = pawn.Physics;
    remoteLocation = Volume(destination);
    if (remoteLocation != none && remoteLocation.AssociatedActor != none) {
        snapshot.Location = remoteLocation.AssociatedActor.Location;
        snapshot.Rotation = remoteLocation.AssociatedActor.Rotation;
    } else if (destination != none) {
        snapshot.bMapSpawnCrouched = pawn.bIsCrouched;
    }
}

static function ApplyPlayerState(Pawn pawn, out BTCheckpointData.CheckpointSnapshot snapshot, bool bRestoreObjectiveProgress)
{
    local bool couldThrow;
    local int i;
    local class<Weapon> weaponClass;
    local class<Inventory> keyClass;
    local Weapon weapon;
    local Inventory savedKey;
    local ASPlayerReplicationInfo assaultPRI;

    pawn.Health = Max(snapshot.Health, 1);
    pawn.ShieldStrength = snapshot.Shield;

    RemoveUnsavedEquipment(pawn, snapshot);

    for (i = 0; i < snapshot.Weapons.Length; ++i) {
        weaponClass = snapshot.Weapons[i];
        if (weaponClass == none) {
            continue;
        }

        couldThrow = weaponClass.default.bCanThrow;
        weaponClass.default.bCanThrow = false;
        pawn.GiveWeapon(string(weaponClass));
        weaponClass.default.bCanThrow = couldThrow;

        weapon = Weapon(pawn.FindInventoryType(weaponClass));
        if (weapon != none && i < snapshot.PrimaryAmmo.Length && i < snapshot.SecondaryAmmo.Length) {
            RestoreAmmo(weapon, 0, snapshot.PrimaryAmmo[i]);
            if (weapon.AmmoClass[1] != weapon.AmmoClass[0]) {
                RestoreAmmo(weapon, 1, snapshot.SecondaryAmmo[i]);
            }
        }
    }

    keyClass = snapshot.KeyClass;
    if (keyClass != none) {
        for (i = 0; i < snapshot.Keys.Length; ++i) {
            savedKey = pawn.Spawn(keyClass, pawn);
            if (savedKey != none) {
                savedKey.SetPropertyText("KeyName", snapshot.Keys[i]);
                pawn.AddInventory(savedKey);
            }
        }
    }

    if (bRestoreObjectiveProgress) {
        assaultPRI = ASPlayerReplicationInfo(pawn.PlayerReplicationInfo);
        if (assaultPRI != none) {
            assaultPRI.DisabledObjectivesCount = snapshot.Objectives;
            assaultPRI.DisabledFinalObjective = snapshot.FinalObjective;
        }
    }

    if (snapshot.bGhostCheckpoint) {
        pawn.SetPhysics(snapshot.Physics);
        pawn.Velocity = snapshot.Velocity;
        pawn.Acceleration = snapshot.Acceleration;

        if (PlayerController(pawn.Controller) != none) {
            pawn.Controller.SetRotation(snapshot.Rotation);
            PlayerController(pawn.Controller).ClientSetRotation(snapshot.Rotation);
        }
    }

    if (snapshot.SelectedWeapon != none && pawn.Controller != none && pawn.FindInventoryType(snapshot.SelectedWeapon) != none) {
        pawn.Controller.ClientSetWeapon(snapshot.SelectedWeapon);
    }
}

private static function bool IsCheckpointKey(Inventory item)
{
    return item.IsA('LCAKeyInventory') || item.IsA('LCA_KeyInventory');
}

private static function RemoveUnsavedEquipment(Pawn pawn, out BTCheckpointData.CheckpointSnapshot snapshot)
{
    local Inventory item, nextItem;
    local int i;

    for (item = pawn.Inventory; item != none; item = nextItem) {
        nextItem = item.Inventory;
        if (Weapon(item) != none) {
            for (i = 0; i < snapshot.Weapons.Length; ++i) {
                if (item.Class == snapshot.Weapons[i]) {
                    break;
                }
            }
            if (i < snapshot.Weapons.Length) {
                continue;
            }
        } else if (!IsCheckpointKey(item)) {
            continue;
        }
        if (item == pawn.PendingWeapon) {
            pawn.PendingWeapon = none;
        }
        // A weapon can also destroy ammo items and unlink them from the list.
        if (item.Destroy()) {
            nextItem = pawn.Inventory;
        }
    }
}

private static function RestoreAmmo(Weapon weapon, int mode, int amount)
{
    local int difference;

    difference = amount - weapon.AmmoAmount(mode);
    if (difference < 0) {
        weapon.ConsumeAmmo(mode, -difference, true);
    } else if (difference > 0) {
        weapon.AddAmmo(difference, mode);
    }
}

defaultproperties
{
    CheckpointSetMessageClass=class'BTClient_CheckPointSetMessage'
}
