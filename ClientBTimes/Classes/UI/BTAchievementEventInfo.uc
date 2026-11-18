//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTAchievementEventInfo extends Info;

var BTClient_ClientReplication.sAchievementState AchievementEvent;

final simulated function Invoke()
{
    local PlayerController playerController;

    playerController = PlayerController(Owner);
    if (playerController == none) {
        return;
    }

    playerController.ReceiveLocalizedMessage(Class'BTUI_AchievementState', 0,,, self);

    if (playerController.ViewTarget != none) {
        playerController.ViewTarget.PlayOwnedSound(
            Class'BTClient_Config'.static.FindSavedData().AchievementSound,
            SLOT_Interface,
            255,
            true
        );
    }
}

defaultproperties
{
    LifeSpan=8.0
}