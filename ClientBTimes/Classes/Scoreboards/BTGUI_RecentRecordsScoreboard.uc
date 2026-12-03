// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_RecentRecordsScoreboard extends BTGUI_RankingsBase;

var private automated BTGUI_RecentRecordsListBox RecordsListBox;
var private automated moCheckBox TopOnly;
var private automated BTGUI_Footer Footer;
var private BTGUI_RecentRecordsList RecordsList;
var private BTClient_ClientReplication Client;

delegate OnViewMapRecords(string mapName);

event InitComponent(GUIController myController, GUIComponent myOwner)
{
    super.InitComponent(myController, myOwner);
    TopOnly.MyCheckBox.StyleName = "BTCheckBox";
    TopOnly.MyCheckBox.Style = myController.GetStyle("BTCheckBox", TopOnly.MyCheckBox.FontScale);
    RecordsList = BTGUI_RecentRecordsList(RecordsListBox.List);
    if (RecordsListBox.ContextMenu != none) {
        RecordsListBox.ContextMenu.OnSelect = InternalOnContext;
    }
    if (RecordsList != none) {
        RecordsList.OnDblClick = InternalOnRowAction;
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
    Client.SetRecentRecordsSubscribed(true);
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

private function InternalOnRecentRecordsChanged(
    optional BTClient_ClientReplication.sRecentRecordRow row,
    optional bool bLive)
{
    if (Client != none) {
        RecordsList.RefreshRows();
        UpdateStatus();
    }
}

private function InternalOnTopOnlyChanged(GUIComponent sender)
{
    RecordsList.SetTopOnly(TopOnly.IsChecked());
    UpdateStatus();
}

private function InternalOnContext(GUIContextMenu sender, int clickIndex)
{
    local BTClient_ClientReplication.sRecentRecordRow row;

    if (RecordsList == none || !RecordsList.GetSelectedRecord(row)) {
        return;
    }

    switch (clickIndex) {
        case 0:
            if (PlayerOwner() != none) {
                PlayerOwner().ConsoleCommand("VoteMap" @ row.MapName);
            }
            break;
        case 1:
            OnViewMapRecords(row.MapName);
            break;
    }
}

private function bool InternalOnRowAction(GUIComponent sender)
{
    local BTClient_ClientReplication.sRecentRecordRow row;

    if (RecordsList != none && RecordsList.GetSelectedRecord(row)) {
        OnViewMapRecords(row.MapName);
    }

    return false;
}

private function UpdateStatus()
{
    local string status;

    if (Client != none && !Client.bRecentRecordsLoaded) {
        status = "Loading recent records...";
    } else if (RecordsList.ItemCount == 0) {
        if (TopOnly.IsChecked()) {
            status = "No recent #1 records.";
        } else {
            status = "No recent records.";
        }
    }

    SetEmptyListText(status);
    if (status != "") {
        Footer.SetText(status);
    } else if (RecordsList.ItemCount == 1) {
        Footer.SetText("1 recent record");
    } else {
        Footer.SetText(string(RecordsList.ItemCount) @ "recent records");
    }
}

function bool InternalOnPreDrawLayout(Canvas C)
{
    local bool bHandled;

    bHandled = super.InternalOnPreDrawLayout(C);
    LayoutStatusFooter(RecordsListBox, Footer);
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
