// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_RankingsPanel extends MidGamePanel;

var private automated BTGUI_SectionPanel TableFrame;
var private automated GUITabControl Tabs;
var private automated BTGUI_QueryPanel QueryPanel;
var private BTGUI_PlayerRankingsScoreboard PlayersScoreboard;
var private BTGUI_RecordRankingsScoreboard RecordsScoreboard;
var private BTGUI_RecentRecordsScoreboard RecentRecordsScoreboard;

var private BTClient_ClientReplication Client;

event Free()
{
    Disconnect();
    super.Free();

    // The tab control retains its tab stack when a persistent page is freed.
    Tabs.TabStack.Length = 0;
    Tabs.ActiveTab = none;
    Tabs.PendingTab = none;
}

event InitComponent(GUIController myController, GUIComponent myOwner)
{
    super.InitComponent(myController, myOwner);

    Tabs.SetVisibility(true);
    Tabs.AddTab(
        "Top Players",
        string(class'BTGUI_PlayerRankingsScoreboard'),
        PlayersScoreboard,
        "View the highest-ranked players"
    );
    Tabs.AddTab(
        "Top Records",
        string(class'BTGUI_RecordRankingsScoreboard'),
        RecordsScoreboard,
        "View the fastest times on each map",
        true
    );

    Tabs.AddTab(
        "Recent Records",
        string(class'BTGUI_RecentRecordsScoreboard'),
        RecentRecordsScoreboard,
        "View recent personal bests, vote for maps, or open their records"
    );

    class'BTStaticUtils'.static.ApplyCompactScrollBars(self, myController);
}

event Closed(GUIComponent sender, bool bCancelled)
{
    Disconnect();
    super.Closed(sender, bCancelled);
}

function LevelChanged()
{
    Disconnect();
    super.LevelChanged();
}

function bool InternalOnPreDraw(Canvas C)
{
    local bool bRecentTab;

    bRecentTab = Tabs.ActiveTab != none && Tabs.ActiveTab.MyPanel == RecentRecordsScoreboard;
    if (bRecentTab) {
        TableFrame.WinWidth = 1.0;
    } else {
        TableFrame.WinWidth = default.TableFrame.WinWidth;
    }
    if (QueryPanel.bVisible == bRecentTab) {
        QueryPanel.SetVisibility(!bRecentTab);
    }
    Tabs.TabHeight = FClamp(C.SizeY * 0.036, 35, 50);
    Tabs.SetPosition(
        TableFrame.ActualLeft() + 12, TableFrame.ActualTop() + 12,
        TableFrame.ActualWidth() - 24, TableFrame.ActualHeight() - 24, true
    );

    Connect();
    return false;
}

private function Connect()
{
    local PlayerController player;

    if (Controller == none || PageOwner == none || Controller.ActivePage != PageOwner || !bVisible) {
        RecentRecordsScoreboard.Disconnect();
        return;
    }

    player = PlayerOwner();
    if (player == none) {
        return;
    }
    if (player.Level.NetMode == NM_Standalone && player.Level.Pauser != none) {
        player.SetPause(false);
    }

    if (Client == none || Client.bDeleteMe) {
        if (player.PlayerReplicationInfo == none) {
            return;
        }
        Client = class'BTClient_ClientReplication'.static.GetRep(player);
    }

    if (Client == none) {
        return;
    }
    if (Client.RankingsView == self) {
        UpdateRecentRecordsSubscription();
        return;
    }

    if (Client.RankingsView != none) {
        Client.RankingsView.Disconnect();
    }

    Client.RankingsView = self;
    Tabs.SetVisibility(true);
    InternalOnRankingsTabChanged(Tabs);
    RecordsScoreboard.Connect(Client);
}

private function bool IsPlayersTabActive()
{
    return bVisible && Controller != none && PageOwner != none && Controller.ActivePage == PageOwner
        && Tabs.ActiveTab != none && Tabs.ActiveTab.MyPanel == PlayersScoreboard;
}

private function InternalOnRankingsTabChanged(GUIComponent sender)
{
    if (Client == none || Client.RankingsView != self) {
        return;
    }

    if (IsPlayersTabActive()) {
        PlayersScoreboard.Connect(Client);
    } else {
        PlayersScoreboard.Disconnect(Client);
    }
    UpdateRecentRecordsSubscription();
}

private function UpdateRecentRecordsSubscription()
{
    if (bVisible && Controller != none && PageOwner != none && Controller.ActivePage == PageOwner
        && Tabs.ActiveTab != none && Tabs.ActiveTab.MyPanel == RecentRecordsScoreboard) {
        RecentRecordsScoreboard.Connect(Client);
    } else {
        RecentRecordsScoreboard.Disconnect();
    }
}

private function InternalOnHide()
{
    RecentRecordsScoreboard.Disconnect();
}

private function Disconnect()
{
    RecentRecordsScoreboard.Disconnect();
    if (Client != none && Client.RankingsView == self) {
        PlayersScoreboard.Disconnect(Client);
        RecordsScoreboard.Disconnect(Client);
        Client.RankingsView = none;
        Tabs.SetVisibility(false);
    }

    Client = none;
}

function ReplicationReady(BTGUI_ScoreboardReplicationInfo source)
{
    if (IsPlayersTabActive()) {
        PlayersScoreboard.RepReady(source);
    }
    RecordsScoreboard.RepReady(source);
}

private function InternalOnQueryPlayer(coerce string playerId)
{
    if (playerId != "") {
        QueryPanel.SetQuery("player:" $ playerId);
    }
}

final function ShowPlayerRecords(string playerId)
{
    Connect();
    if (playerId != "" && Client != none && Tabs.ActivateTabByPanel(RecordsScoreboard, true)) {
        RecordsScoreboard.QueryPlayerRecords(playerId);
    }
}

private function InternalOnQueryMap(coerce string mapId)
{
    if (mapId != "") {
        QueryPanel.SetQuery("map:" $ mapId);
    }
}

private function InternalOnQueryMapRecords(string mapId)
{
    ShowMapRecords(mapId);
}

private function InternalOnQueryPlayerRecord(coerce string mapId, coerce string playerId)
{
    if (mapId != "" && playerId != "") {
        QueryPanel.SetQuery("player:" $ playerId @ "map:" $ mapId);
    }
}

function ShowMapRecords(string mapName)
{
    Connect();
    if (mapName == "" || Client == none || !Tabs.ActivateTabByPanel(RecordsScoreboard, false)) {
        return;
    }

    RecordsScoreboard.QueryMapRecords(mapName);
    InternalOnQueryMap(mapName);
}

final static function BTClient_RankingsPanel FindInLoginMenu(GUIPage page)
{
    local UT2K4PlayerLoginMenu loginMenu;

    loginMenu = UT2K4PlayerLoginMenu(page);
    if (loginMenu == none || loginMenu.c_Main == none) {
        return none;
    }

    return BTClient_RankingsPanel(loginMenu.c_Main.FindPanelClass(class'BTClient_RankingsPanel'));
}

final static function bool DeliverQueryResult(PlayerController localPC, BTQueryDataReplicationInfo result)
{
    local GUIController controller;
    local BTGUI_RankingsMenu popup;
    local BTClient_RankingsPanel inlinePanel;
    local UnrealPlayer player;

    if (localPC == none || localPC.Player == none) {
        return false;
    }

    controller = GUIController(localPC.Player.GUIController);
    if (controller == none) {
        return false;
    }

    popup = class'BTGUI_RankingsMenu'.static.GetMenu(localPC);
    if (popup != none && popup.RankingsPanel != none && popup.RankingsPanel.ReceiveQueryResult(result)) {
        return true;
    }

    player = UnrealPlayer(localPC);
    if (player != none) {
        inlinePanel = FindInLoginMenu(controller.FindPersistentMenuByName(player.LoginMenuClass));
    }

    return inlinePanel != none && inlinePanel.ReceiveQueryResult(result);
}

private function bool ReceiveQueryResult(BTQueryDataReplicationInfo result)
{
    if (QueryPanel == none || !QueryPanel.IsWaitingForResult(result.RequestId)) {
        return false;
    }

    QueryPanel.OnQueryReceived(result);
    return true;
}

defaultproperties
{
    PropagateVisibility=false
    OnPreDraw=InternalOnPreDraw
    OnHide=InternalOnHide

    Begin Object Class=BTGUI_SectionPanel Name=oTableFrame
        WinWidth=0.640
        WinLeft=0.000
        WinTop=0.010
        WinHeight=0.940
        HeaderHeight=0
        bAcceptsInput=false
    End Object
    TableFrame=oTableFrame

    Begin Object Class=GUITabControl Name=oRankPages
        WinWidth=0.640
        WinLeft=0.000
        WinTop=0.010
        WinHeight=0.940
        RenderWeight=0.25
        TabHeight=0.045
        bDockPanels=true
        OnChange=InternalOnRankingsTabChanged
    End Object
    Tabs=oRankPages

    Begin Object Class=BTGUI_PlayerRankingsScoreboard Name=oPlayersPanel
        OnQueryPlayer=InternalOnQueryPlayer
        OnQueryPlayerRecords=ShowPlayerRecords
    End Object
    PlayersScoreboard=oPlayersPanel

    Begin Object Class=BTGUI_RecordRankingsScoreboard Name=oRecordsPanel
        OnQueryPlayer=InternalOnQueryPlayer
        OnQueryPlayerRecord=InternalOnQueryPlayerRecord
        OnQueryMap=InternalOnQueryMap
    End Object
    RecordsScoreboard=oRecordsPanel

    Begin Object Class=BTGUI_RecentRecordsScoreboard Name=oRecentRecordsPanel
        OnViewMapRecords=InternalOnQueryMapRecords
        OnViewPlayerRecords=ShowPlayerRecords
    End Object
    RecentRecordsScoreboard=oRecentRecordsPanel

    Begin Object Class=BTGUI_QueryPanel Name=oQueryPanel
        WinWidth=0.350
        WinHeight=0.940
        WinTop=0.010
        WinLeft=0.650
        OnQueryPlayerRecords=ShowPlayerRecords
        OnQueryMapRecords=InternalOnQueryMapRecords
    End Object
    QueryPanel=oQueryPanel
}
