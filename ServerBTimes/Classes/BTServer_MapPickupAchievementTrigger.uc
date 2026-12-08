// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTServer_MapPickupAchievementTrigger extends Triggers;

var private BTServer_MapAchievementTracker Tracker;
var private Pickup TargetPickup;
var name PickupActorName;

final function Initialize(BTServer_MapAchievementTracker achievementTracker, Pickup targetPickup)
{
    if (achievementTracker == none || targetPickup == none) {
        Destroy();
        return;
    }

    Tracker = achievementTracker;
    TargetPickup = targetPickup;
    PickupActorName = targetPickup.Name;
    SetLocation(targetPickup.Location);
    SetCollisionSize(FMax(32.0, targetPickup.CollisionRadius + 24.0), FMax(32.0, targetPickup.CollisionHeight + 24.0));
}

event Touch(Actor Other)
{
    local Pawn player;

    player = Pawn(Other);
    if (player == none || Tracker == none || TargetPickup == none) {
        return;
    }

    Tracker.RecordPickup(player, TargetPickup, false, true);
}

defaultproperties
{
    bHidden=True
    bCollideActors=True
    bBlockActors=False
    bBlockPlayers=False
    RemoteRole=ROLE_None
    CollisionRadius=48.0
    CollisionHeight=48.0
}
