// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTLevelCompletionEventInfo extends Info;

enum ECompletionOutcome
{
    LCO_Completed,
    LCO_NewRecord,
    LCO_PersonalBest,
    LCO_PersonalTie,
    LCO_RecordTie,
    LCO_Checkpoint
};

struct sLevelCompletion
{
    var string LevelName;
    var float FinishTime, TimeDelta;
    var int Rank, RankGain;
    var int Checkpoints, Respawns;
    var byte Medal, MedalMask, NewMedals;
    var int MedalTotal;
    var ECompletionOutcome Outcome;
    var bool bUsedCheckpoint;
};

var sLevelCompletion Completion;
var string PlayerName;
var transient int InstigatorPlayerId;
var float StartedAt, ExpiresAt;

final simulated function float GetDisplayDuration()
{
    // Keep the result visible for the full medal animation.
    if (Completion.NewMedals != 0) {
        return default.LifeSpan;
    }

    switch (Completion.Outcome) {
        case LCO_NewRecord:
            return default.LifeSpan;

        case LCO_PersonalBest:
        case LCO_RecordTie:
            return 4.5;

        case LCO_PersonalTie:
            return 3.5;

        default:
            return 2.5;
    }
}

final simulated function PlayNotificationSound()
{
    local PlayerController player;
    local BTClient_Config options;
    local Sound cue;

    player = PlayerController(Owner);
    if (player == none) {
        return;
    }

    options = class'BTClient_Config'.static.FindSavedData();
    switch (Completion.Outcome) {
        case LCO_Checkpoint:
            cue = Class'BTClient_Resources'.default.CheckpointSound;
            break;

        case LCO_NewRecord:
        case LCO_PersonalBest:
            if (options.bPlaySetCue && Completion.NewMedals == 0) {
                cue = Class'BTClient_Resources'.default.NewSound;
            }
            break;

        case LCO_PersonalTie:
        case LCO_RecordTie:
            if (options.bPlayTiedCue) {
                cue = Class'BTClient_Resources'.default.TiedSound;
            }
            break;

        default:
            if (options.bPlayMissedCue) {
                cue = Class'BTClient_Resources'.default.FailSound;
            }
            break;
    }
    if (cue != none) {
        player.ClientPlaySound(cue, true, 2.0, SLOT_Talk);
    }
}

defaultproperties
{
    LifeSpan=6.0
    RemoteRole=ROLE_None
}
