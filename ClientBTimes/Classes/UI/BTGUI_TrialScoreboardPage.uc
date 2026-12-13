// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_TrialScoreboardPage extends GUIPage;

var private BTClient_TrialScoreBoard Source;
var private BTGUI_TrialScoreboardView TrialView;
var private int ContextPlayerId;

final function BindScoreboard(BTClient_TrialScoreBoard scoreboard)
{
    Source = scoreboard;
    TrialView = Source.GetTrialView();
    Source.SetInteractive(true);
}

event Closed(GUIComponent sender, bool bCancelled)
{
    local PlayerController player;

    if (Source != none) {
        if (!Source.bDeleteMe) {
            Source.SetInteractive(false);
        }
        player = PlayerOwner();
        if (player != none && player.myHUD != none && player.myHUD.ScoreBoard == Source) {
            player.myHUD.bShowScoreBoard = false;
        }
    }
    Source = none;
    TrialView = none;
    ContextPlayerId = 0;
    super.Closed(sender, bCancelled);
}

event Free()
{
    if (Source != none) {
        if (!Source.bDeleteMe) {
            Source.SetInteractive(false);
        }
    }
    Source = none;
    TrialView = none;
    ContextPlayerId = 0;
    super.Free();
}

private function bool DrawScoreboardPage(Canvas C)
{
    if (Source == none) {
        return true;
    }
    if (Source.bDeleteMe) {
        Source = none;
        TrialView = none;
        return true;
    }
    if (TrialView != none && Source.UpdateGRI()) {
        TrialView.DrawTrialScoreboard(C, true, Controller.ActivePage == self, Controller.MouseX, Controller.MouseY);
    }
    return true;
}

private function bool OnScoreboardClick(GUIComponent sender)
{
    if (TrialView != none && TrialView.IsCloseControl(Controller.MouseX, Controller.MouseY)) {
        Controller.CloseMenu(false);
        return true;
    }
    return false;
}

private function bool OpenPlayerContextMenu(GUIContextMenu sender)
{
    local PlayerReplicationInfo player;
    local BTClient_ClientReplication CRI;

    ContextPlayerId = 0;
    if (TrialView == none) {
        return false;
    }

    player = TrialView.GetPlayerAt(Controller.MouseX, Controller.MouseY);
    CRI = class'BTClient_ClientReplication'.static.GetCRI(player);
    if (CRI == none || CRI.PlayerId <= 0) {
        return false;
    }

    ContextPlayerId = CRI.PlayerId;
    return true;
}

private function SelectPlayerContextAction(GUIContextMenu sender, int index)
{
    local BTGUI_RankingsMenu rankings;
    local int playerId;

    playerId = ContextPlayerId;
    ContextPlayerId = 0;
    if (index != 0 || playerId <= 0 || !Controller.OpenMenu(string(class'BTGUI_RankingsMenu'))) {
        return;
    }

    rankings = BTGUI_RankingsMenu(Controller.ActivePage);
    if (rankings != none) {
        rankings.RankingsPanel.ShowPlayerRecords(string(playerId));
    }
}

private function bool ScoreboardKeyEvent(out byte key, out byte state, float delta)
{
    local Interactions.EInputKey inputKey;
    local Interactions.EInputAction inputAction;

    if (TrialView == none) {
        return false;
    }

    inputKey = EInputKey(key);
    inputAction = EInputAction(state);
    if (inputAction == IST_Release) {
        if (inputKey == IK_MouseWheelUp) {
            return TrialView.HandleScroll(Controller.MouseX, Controller.MouseY, -1);
        }
        if (inputKey == IK_MouseWheelDown) {
            return TrialView.HandleScroll(Controller.MouseX, Controller.MouseY, 1);
        }
    }
    if (inputAction != IST_Press) {
        return false;
    }
    if (inputKey == IK_PageUp) {
        return TrialView.HandleScroll(Controller.MouseX, Controller.MouseY, -1, true);
    }
    if (inputKey == IK_PageDown) {
        return TrialView.HandleScroll(Controller.MouseX, Controller.MouseY, 1, true);
    }

    if (class'BTClient_Interaction'.static.IsKeyBoundToCommand(PlayerOwner(), key, "ShowScores")) {
        Controller.CloseMenu(false);
        return true;
    }
    return false;
}

defaultproperties
{
    WinLeft=0
    WinTop=0
    WinWidth=1
    WinHeight=1
    bRenderWorld=true
    bPauseIfPossible=false
    bAllowedAsLast=true
    bRequire640x480=false
    bCaptureMouse=true
    bTabStop=true
    bRequireReleaseClick=true
    OnDraw=DrawScoreboardPage
    OnClick=OnScoreboardClick
    OnKeyEvent=ScoreboardKeyEvent

    Begin Object Class=GUIContextMenu Name=oPlayerContextMenu
        ContextItems(0)="View Player Records"
        StyleName="BTContextMenu"
        SelectionStyleName="BTContextSelection"
        OnOpen=OpenPlayerContextMenu
        OnSelect=SelectPlayerContextAction
    End Object
    ContextMenu=oPlayerContextMenu
}
