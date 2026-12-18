// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_TrialScoreboardPage extends GUIPage;

var private BTClient_TrialScoreBoard Source;
var private BTGUI_TrialScoreboardView TrialView;
var private int ContextPlayerId;
var private string ContextStats, ContextDiscordUsername, ContextDiscordId;

function InitComponent(GUIController inController, GUIComponent inOwner)
{
    super.InitComponent(inController, inOwner);
    ContextMenu.OnOpen = OpenPlayerContextMenu;
    ContextMenu.OnSelect = SelectPlayerContextAction;
}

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
    ContextDiscordUsername = "";
    ContextDiscordId = "";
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
    ContextDiscordUsername = "";
    ContextDiscordId = "";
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

private function string PlayerStats(PlayerReplicationInfo player)
{
    local ASPlayerReplicationInfo assaultPlayer;
    local BTClient_ClientReplication client;
    local string message;

    if (player == none) {
        return "";
    }
    message = "[Trial]" @ player.PlayerName @ "- Score" @ int(player.Score) @ "| Deaths" @ int(player.Deaths);
    assaultPlayer = ASPlayerReplicationInfo(player);
    if (assaultPlayer != none) {
        message @= "| Objectives" @ (assaultPlayer.DisabledObjectivesCount + assaultPlayer.DisabledFinalObjective);
    }
    client = class'BTClient_ClientReplication'.static.GetCRI(player);
    if (client != none && client.PersonalTime > 0) {
        message @= "| Personal Best" @ class'BTClient_Interaction'.static.FormatTimeCompact(client.PersonalTime);
    }
    return message;
}

private function bool OnScoreboardClick(GUIComponent sender)
{
    local PlayerReplicationInfo player;

    if (TrialView != none && Controller.ShiftPressed) {
        player = TrialView.GetPlayerAt(Controller.MouseX, Controller.MouseY);
        if (player != none) {
            class'BTGUI_ChatPing'.static.Send(self, PlayerStats(player));
            return true;
        }
    }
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
    ContextDiscordUsername = "";
    ContextDiscordId = "";
    if (TrialView == none) {
        return false;
    }

    player = TrialView.GetPlayerAt(Controller.MouseX, Controller.MouseY);
    if (player == none) {
        return false;
    }
    ContextStats = PlayerStats(player);
    sender.ContextItems.Length = 0;
    CRI = class'BTClient_ClientReplication'.static.GetCRI(player);
    if (CRI != none && CRI.PlayerId > 0) {
        ContextPlayerId = CRI.PlayerId;
        sender.AddItem("View Player Records");
    }
    if (CRI != none && CRI.DiscordProfile.Username != "") {
        ContextDiscordUsername = CRI.DiscordProfile.Username;
        ContextDiscordId = CRI.DiscordProfile.UserId;
        sender.AddItem("Copy Discord Username");
        if (ContextDiscordId != "") {
            sender.AddItem("View Discord Profile");
        }
    }
    sender.AddItem("Ping in Chat");
    return true;
}

private function SelectPlayerContextAction(GUIContextMenu sender, int index)
{
    local BTGUI_RankingsMenu rankings;
    local int playerId;

    if (index < 0 || index >= sender.ContextItems.Length) {
        return;
    }
    if (sender.ContextItems[index] == "Copy Discord Username") {
        if (ContextDiscordUsername != "") {
            PlayerOwner().CopyToClipboard(ContextDiscordUsername);
        }
        return;
    }
    if (sender.ContextItems[index] == "View Discord Profile") {
        class'BTClient_DiscordLinkReplication'.static.OpenDiscordProfile(PlayerOwner(), ContextDiscordId);
        return;
    }
    if (sender.ContextItems[index] == "Ping in Chat") {
        class'BTGUI_ChatPing'.static.Send(self, ContextStats);
        return;
    }
    playerId = ContextPlayerId;
    ContextPlayerId = 0;
    if (sender.ContextItems[index] != "View Player Records" || playerId <= 0
        || !Controller.OpenMenu(string(class'BTGUI_RankingsMenu'))) {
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

    Begin Object Class=BTGUI_ContextMenu Name=oPlayerContextMenu
        StyleName="BTContextMenu"
        SelectionStyleName="BTContextSelection"
    End Object
    ContextMenu=oPlayerContextMenu
}
