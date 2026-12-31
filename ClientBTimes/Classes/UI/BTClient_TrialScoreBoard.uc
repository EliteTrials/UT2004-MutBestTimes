// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_TrialScoreBoard extends ScoreBoard;

var array<PlayerReplicationInfo> SortedPlayers, SortedSpectators;
var int SavedElapsedTime;
var private BTGUI_TrialScoreboardView TrialView;
var private bool bInteractive;
var private float NextRosterRefresh;

simulated function Init()
{
    super.Init();
    TrialView = new class'BTGUI_TrialScoreboardView';
    TrialView.Initialize(self);
}

simulated event DrawScoreboard(Canvas C)
{
    if (!bInteractive && UpdateGRI()) {
        TrialView.DrawTrialScoreboard(C);
    }
}

final function SetInteractive(bool bEnabled)
{
    bInteractive = bEnabled;
    if (!bEnabled && TrialView != none) {
        TrialView.ResetScroll();
    }
}

final function BTGUI_TrialScoreboardView GetTrialView()
{
    return TrialView;
}

event Destroyed()
{
    if (TrialView != none) {
        TrialView.ClearSource();
        TrialView = none;
    }
    SortedPlayers.Length = 0;
    SortedSpectators.Length = 0;
    super.Destroyed();
}

function bool UpdateGRI()
{
    local int i, team;
    local PlayerReplicationInfo player;

    if (GRI != none && Level.TimeSeconds < NextRosterRefresh) {
        return true;
    }
    if (!super.UpdateGRI()) {
        return false;
    }
    NextRosterRefresh = Level.TimeSeconds + 0.25;

    SortedPlayers.Length = 0;
    SortedSpectators.Length = 0;
    for (team = 0; team < 3; ++team) {
        for (i = 0; i < GRI.PRIArray.Length; ++i) {
            player = GRI.PRIArray[i];
            if (player == none) {
                continue;
            }
            if ((player.bOnlySpectator || player.bIsSpectator) && !player.bWaitingPlayer) {
                if (team == 0 && !player.bBot) {
                    SortedSpectators[SortedSpectators.Length] = player;
                }
            } else if (player.Team != none && player.Team.TeamIndex < 2) {
                if (player.Team.TeamIndex == team) {
                    SortedPlayers[SortedPlayers.Length] = player;
                }
            } else if (team == 2) {
                SortedPlayers[SortedPlayers.Length] = player;
            }
        }
    }

    if ((GRI.ElapsedTime > 0 && GRI.Winner == none) || SavedElapsedTime == 0) {
        SavedElapsedTime = GRI.ElapsedTime;
    }
    return true;
}

defaultproperties
{
    HUDClass=class'HudBase'
}
