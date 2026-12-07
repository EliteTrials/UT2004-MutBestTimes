//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTAchievementEventInfo extends Info;

var BTClient_ClientReplication.sAchievementState AchievementEvent;
var bool bRankingNotice;
var int PreviousRank, CurrentRank, Rating, RatingChange;
var float ShownAt;

final simulated function PlayNotificationSound()
{
    local PlayerController playerController;

    playerController = PlayerController(Owner);
    if (playerController == none) {
        return;
    }

    if (playerController.ViewTarget != none) {
        playerController.ViewTarget.PlayOwnedSound(
            Class'BTClient_Resources'.default.AchievementUnlockedSound,
            SLOT_Talk,
            255,
            true
        );
    }
}

defaultproperties
{
    LifeSpan=8.0
    ShownAt=-1.0
}
