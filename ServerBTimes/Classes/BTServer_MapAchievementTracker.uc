// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTServer_MapAchievementTracker extends Info;

struct sPickupGoal
{
    var name PickupActorName;
    var name AchievementId;
    var int MaxPriorPickups;
    var int HealthMustExceed;
    var bool bCheckBeforePickup;
    var bool bCheckMaxZSinceRunStart;
    var float MaxZSinceRunStart;
};

struct sPlayerRun
{
    var int PlayerIndex;
    var float StartedAt;
    var int PickupCount;
    var float MaxZ;
    var bool bRunActive;
};

var private MutBestTimes BT;
var private array<sPickupGoal> PickupGoals;
var private array<sPlayerRun> PlayerRuns;

event PostBeginPlay()
{
    super.PostBeginPlay();
    BT = MutBestTimes(Owner);
}

final function AddPickupGoal(name pickupActorName, name achievementId, int maxPriorPickups,
    int healthMustExceed, bool bCheckBeforePickup, bool bCheckMaxZSinceRunStart, float maxZSinceRunStart)
{
    local int goalIndex;

    for (goalIndex = 0; goalIndex < PickupGoals.Length; ++goalIndex) {
        if (PickupGoals[goalIndex].AchievementId == achievementId) {
            return;
        }
    }

    goalIndex = PickupGoals.Length;
    PickupGoals.Length = goalIndex + 1;
    PickupGoals[goalIndex].PickupActorName = pickupActorName;
    PickupGoals[goalIndex].AchievementId = achievementId;
    PickupGoals[goalIndex].MaxPriorPickups = maxPriorPickups;
    PickupGoals[goalIndex].HealthMustExceed = healthMustExceed;
    PickupGoals[goalIndex].bCheckBeforePickup = bCheckBeforePickup;
    PickupGoals[goalIndex].bCheckMaxZSinceRunStart = bCheckMaxZSinceRunStart;
    PickupGoals[goalIndex].MaxZSinceRunStart = maxZSinceRunStart;
    if (bCheckBeforePickup) {
        EnsurePrePickupTrigger(pickupActorName);
    }
}

event Tick(float DeltaTime)
{
    local Controller controller;

    if (PickupGoals.Length == 0) {
        return;
    }

    for (controller = Level.ControllerList; controller != none; controller = controller.NextController) {
        UpdatePlayerRun(controller, controller.Pawn);
    }
}

final function RecordPickup(Pawn player, Pickup item, bool bAccepted, optional bool bBeforePickup)
{
    local int playerRunIndex, goalIndex;

    if (player == none || item == none || player.Controller == none) {
        return;
    }

    playerRunIndex = UpdatePlayerRun(player.Controller, player);
    if (playerRunIndex < 0) {
        return;
    }

    for (goalIndex = 0; goalIndex < PickupGoals.Length; ++goalIndex) {
        if (PickupGoals[goalIndex].PickupActorName != item.Name) {
            continue;
        }
        if (PickupGoals[goalIndex].bCheckBeforePickup != bBeforePickup) {
            continue;
        }
        if (PickupGoals[goalIndex].MaxPriorPickups >= 0
            && PlayerRuns[playerRunIndex].PickupCount > PickupGoals[goalIndex].MaxPriorPickups) {
            continue;
        }
        if (PickupGoals[goalIndex].HealthMustExceed > 0
            && player.Health <= PickupGoals[goalIndex].HealthMustExceed) {
            continue;
        }
        if (PickupGoals[goalIndex].bCheckMaxZSinceRunStart
            && PlayerRuns[playerRunIndex].MaxZ > PickupGoals[goalIndex].MaxZSinceRunStart) {
            continue;
        }

        BT.AwardMapAchievement(player.Controller, PickupGoals[goalIndex].AchievementId);
    }

    if (bAccepted) {
        ++PlayerRuns[playerRunIndex].PickupCount;
    }
}

private function EnsurePrePickupTrigger(name pickupActorName)
{
    local Pickup pickup;
    local BTServer_MapPickupAchievementTrigger trigger;

    foreach AllActors(class'BTServer_MapPickupAchievementTrigger', trigger) {
        if (trigger.PickupActorName == pickupActorName) {
            return;
        }
    }

    foreach AllActors(class'Pickup', pickup) {
        if (pickup.Name != pickupActorName) {
            continue;
        }

        trigger = Spawn(class'BTServer_MapPickupAchievementTrigger', self, , pickup.Location);
        if (trigger != none) {
            trigger.Initialize(self, pickup);
        } else {
            Log("Could not place a pre-pickup map achievement trigger for" @ pickupActorName, Name);
        }
        return;
    }

    Log("Could not find the pickup for a pre-pickup map achievement trigger:" @ pickupActorName, Name);
}

private function int UpdatePlayerRun(Controller controller, Pawn player)
{
    local BTClient_ClientReplication client;
    local int playerRunIndex;

    if (PlayerController(controller) == none || !PlayerController(controller).bIsPlayer) {
        return -1;
    }

    client = class'MutBestTimes'.static.GetRep(controller);
    if (client == none) {
        return -1;
    }

    playerRunIndex = FindOrCreatePlayerRun(client.PlayerIndex);
    if (BT.CheckPointHandler != none && BT.CheckPointHandler.IsCheckpointPractice(controller)) {
        ResetPlayerRun(playerRunIndex);
        return -1;
    }
    if (!client.RunTimer.bStarted || client.RunTimer.bStopped) {
        ResetPlayerRun(playerRunIndex);
        return -1;
    }

    if (player == none) {
        player = controller.Pawn;
    }
    if (player == none) {
        return -1;
    }

    if (!PlayerRuns[playerRunIndex].bRunActive
        || PlayerRuns[playerRunIndex].StartedAt != client.RunTimer.StartedAt) {
        PlayerRuns[playerRunIndex].StartedAt = client.RunTimer.StartedAt;
        PlayerRuns[playerRunIndex].PickupCount = 0;
        PlayerRuns[playerRunIndex].MaxZ = player.Location.Z;
        PlayerRuns[playerRunIndex].bRunActive = true;
    } else if (player.Location.Z > PlayerRuns[playerRunIndex].MaxZ) {
        PlayerRuns[playerRunIndex].MaxZ = player.Location.Z;
    }

    return playerRunIndex;
}

private function int FindOrCreatePlayerRun(int playerIndex)
{
    local int i;

    for (i = 0; i < PlayerRuns.Length; ++i) {
        if (PlayerRuns[i].PlayerIndex == playerIndex) {
            return i;
        }
    }

    i = PlayerRuns.Length;
    PlayerRuns.Length = i + 1;
    PlayerRuns[i].PlayerIndex = playerIndex;
    return i;
}

private function ResetPlayerRun(int playerRunIndex)
{
    if (playerRunIndex < 0 || playerRunIndex >= PlayerRuns.Length) {
        return;
    }

    PlayerRuns[playerRunIndex].StartedAt = 0.0;
    PlayerRuns[playerRunIndex].PickupCount = 0;
    PlayerRuns[playerRunIndex].MaxZ = 0.0;
    PlayerRuns[playerRunIndex].bRunActive = false;
}

defaultproperties
{
    bAlwaysTick=True
    bHidden=True
    RemoteRole=ROLE_None
}
