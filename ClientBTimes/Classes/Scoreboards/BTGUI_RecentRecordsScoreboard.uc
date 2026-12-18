// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_RecentRecordsScoreboard extends BTGUI_RankingsBase;

var private string ContextDiscordId;

var private automated BTGUI_RecentRecordsListBox RecordsListBox;
var private automated moCheckBox TopOnly;
var private automated BTGUI_Footer Footer;
var private BTGUI_RecentRecordsList RecordsList;
var private BTClient_ClientReplication Client;
var private bool bRefreshingRows;

delegate OnViewMapRecords(string mapName);
delegate OnViewPlayerRecords(string playerId);

event InitComponent(GUIController myController, GUIComponent myOwner)
{
    super.InitComponent(myController, myOwner);
    TopOnly.MyCheckBox.StyleName = "BTCheckBox";
    TopOnly.MyCheckBox.Style = myController.GetStyle("BTCheckBox", TopOnly.MyCheckBox.FontScale);
    RecordsList = BTGUI_RecentRecordsList(RecordsListBox.List);
    if (RecordsListBox.ContextMenu != none) {
        RecordsListBox.ContextMenu.OnOpen = InternalOnOpenContext;
        RecordsListBox.ContextMenu.OnSelect = InternalOnContext;
    }
    if (RecordsList != none) {
        RecordsList.OnClick = PingRankingClick;
        RecordsList.OnDblClick = InternalOnRowAction;
        RecordsList.OnAdjustTop = InternalOnScroll;
    }
    class'BTStaticUtils'.static.ApplyCompactScrollBars(self, myController);
}

final function Connect(BTClient_ClientReplication source)
{
    if (Client == source || source == none) {
        return;
    }
    Disconnect();
    Client = source;
    Client.OnRecentRecordsChanged = InternalOnRecentRecordsChanged;
    Client.SetRecentRecordsSubscribed(true, TopOnly.IsChecked());
    RecordsList.SetSource(Client);
    UpdateStatus();
}

final function Disconnect()
{
    if (Client == none) {
        return;
    }
    Client.OnRecentRecordsChanged = none;
    Client.SetRecentRecordsSubscribed(false);
    Client = none;
    RecordsList.SetSource(none);
}

private function InternalOnRecentRecordsChanged()
{
    if (Client != none) {
        bRefreshingRows = true;
        RecordsList.RefreshRows();
        bRefreshingRows = false;
        UpdateStatus();
    }
}

private function InternalOnTopOnlyChanged(GUIComponent sender)
{
    if (Client != none) {
        Client.SetRecentRecordsSubscribed(true, TopOnly.IsChecked());
    }
    RecordsList.SetTopOnly(TopOnly.IsChecked());
    UpdateStatus();
}

private function bool InternalOnOpenContext(GUIContextMenu sender)
{
    local PlayerController player;
    local BTClient_ClientReplication.sRecentRecordRow row;

    player = PlayerOwner();
    ContextDiscordId = "";
    if (player == none || RecordsList == none || !RecordsList.GetSelectedRecord(row)) {
        return false;
    }

    sender.ContextItems[0] = Eval(player.Level.NetMode == NM_Standalone, "Play Map", "Vote for this Map");
    sender.ContextItems.Length = 1;
    sender.AddItem("View Map Records");
    if (row.PlayerId > 0) {
        sender.AddItem("View Player Records");
        ContextDiscordId = class'BTClient_ClientReplication'.static.GetOnlineDiscordId(player, row.PlayerId);
        if (ContextDiscordId != "") {
            sender.AddItem("View Discord Profile");
        }
    }
    sender.AddItem("Ping in Chat");
    return true;
}

private function InternalOnContext(GUIContextMenu sender, int clickIndex)
{
    local BTClient_ClientReplication.sRecentRecordRow row;
    local PlayerController player;
    local string status;

    if (clickIndex >= 0 && clickIndex < sender.ContextItems.Length
        && sender.ContextItems[clickIndex] == "View Discord Profile") {
        class'BTClient_DiscordLinkReplication'.static.OpenDiscordProfile(PlayerOwner(), ContextDiscordId);
        return;
    }
    if (HandleRankingPing(sender, clickIndex, RecordsList)) {
        return;
    }
    if (RecordsList == none || !RecordsList.GetSelectedRecord(row)) {
        return;
    }

    switch (clickIndex) {
        case 0:
            player = PlayerOwner();
            if (player == none) {
                break;
            }
            if (player.Level.NetMode != NM_Standalone) {
                player.ConsoleCommand("VoteMap" @ row.MapName);
            } else if (Client != none && Client.MRI != none) {
                status = Client.MRI.OnPlayLocalRecentMap(row.MapName);
                if (status == "") {
                    Controller.CloseAll(false, true);
                } else {
                    Footer.SetText(status);
                }
            }
            break;
        case 1:
            OnViewMapRecords(row.MapName);
            break;
        case 2:
            if (row.PlayerId > 0) {
                OnViewPlayerRecords(string(row.PlayerId));
            }
            break;
    }
}

private function bool InternalOnRowAction(GUIComponent sender)
{
    local BTClient_ClientReplication.sRecentRecordRow row;

    if (Controller.ShiftPressed) {
        return true;
    }
    if (RecordsList != none && RecordsList.GetSelectedRecord(row)) {
        OnViewMapRecords(row.MapName);
    }

    return false;
}

private function UpdateStatus()
{
    local string emptyReason;

    if (Client == none || Client.RecentRecordsTotal < 0) {
        emptyReason = "Loading recent records...";
        Footer.SetText(emptyReason);
    } else {
        Footer.SetText(RecordsList.ItemCount @ "/" @ Client.RecentRecordsTotal @ "recent records");
        if (RecordsList.ItemCount == 0) {
            emptyReason = Eval(TopOnly.IsChecked(), "No recent #1 records.", "No recent records.");
        }
    }
    SetEmptyListText(emptyReason);
}

private function InternalOnScroll(GUIComponent sender)
{
    if (!bRefreshingRows && Client != none && sender == RecordsList
        && RecordsList.Top > 0 && RecordsList.ItemsPerPage > 0
        && RecordsList.Top + RecordsList.ItemsPerPage >= RecordsList.ItemCount) {
        Client.RequestNextRecentRecordsPage();
    }
}

function bool InternalOnPreDrawLayout(Canvas C)
{
    local bool bHandled;

    bHandled = super.InternalOnPreDrawLayout(C);
    LayoutStatusFooter(RecordsListBox, Footer);
    if (Client != none && bVisible && Controller.ActivePage == PageOwner
        && RecordsList.ItemCount > 0 && RecordsList.ItemCount <= RecordsList.ItemsPerPage
        && RecordsList.ItemCount < Client.RecentRecordsTotal) {
        Client.RequestNextRecentRecordsPage();
    }
    return bHandled;
}

defaultproperties
{
    OnHide=Disconnect

    Begin Object Class=moCheckBox Name=oTopOnly
        WinWidth=0.36
        WinHeight=0.05
        WinLeft=0.00
        WinTop=0.01
        bScaleToParent=true
        bBoundToParent=true
        bAutoSizeCaption=true
        Caption="#1 Records Only"
        Hint="Show only records that took or tied first place."
        OnChange=InternalOnTopOnlyChanged
    End Object
    TopOnly=oTopOnly

    Begin Object Class=BTGUI_RecentRecordsListBox Name=oRecordsListBox
        WinWidth=1.0
        WinHeight=0.855
        WinLeft=0.0
        WinTop=0.07
        bVisibleWhenEmpty=true
        bScaleToParent=true
        bBoundToParent=true
        FontScale=FNS_Small
    End Object
    RecordsListBox=oRecordsListBox

    Begin Object Class=BTGUI_Footer Name=oFooter
        WinWidth=1.0
        WinHeight=0.05
        WinLeft=0.0
        WinTop=0.935
        bScaleToParent=true
        bBoundToParent=true
    End Object
    Footer=oFooter
}
