// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_QueryPanel extends GUIPanel;

var private automated BTGUI_QueryDataPanel EmptyDataPanel;
var private BTGUI_QueryDataPanel DataPanel;
var automated GUILabel StatusLabel;
var private string CurrentQuery;
var private int PendingRequestId;
var private bool bShowQueryStatus, bWaitingForQuery;

delegate OnQueryReceived( BTQueryDataReplicationInfo queryRI );
delegate OnQueryPlayerRecords(string playerId);
delegate OnQueryMapRecords(string mapId);

event Free()
{
    KillTimer();
    bWaitingForQuery = false;
    PendingRequestId = 0;
    bShowQueryStatus = false;
    CurrentQuery = "";
    if (StatusLabel != none) {
        StatusLabel.Caption = "";
    }
    DataPanel = none;
    super.Free();
}

event InitComponent(GUIController myController, GUIComponent myOwner)
{
    super.InitComponent(myController, myOwner);
    DataPanel = EmptyDataPanel;
    DataPanel.SetVisibility(bVisible);
    SetQueryStatus("Select a row to view its details.");
}

function bool InternalOnPreDrawLayout(Canvas C)
{
    local float x, y, width, statusHeight, statusTop, dataTop;

    x = ActualLeft();
    y = ActualTop();
    width = ActualWidth();
    statusHeight = FClamp(C.SizeY * 0.027, 20, 30);
    statusTop = ActualTop() + ActualHeight() - statusHeight - 8;
    dataTop = y;
    if (width < 90 || statusTop - dataTop < 12) {
        return false;
    }

    StatusLabel.SetPosition(x + 8, statusTop, width - 16, statusHeight, true);
    if (DataPanel != none) {
        DataPanel.SetPosition(x, dataTop, width, statusTop - dataTop - 8, true);
    }

    return false;
}

event SetVisibility(bool bIsVisible)
{
    super.SetVisibility(bIsVisible);
    if (DataPanel != none) {
        DataPanel.SetVisibility(bIsVisible);
    }
    if (StatusLabel != none) {
        StatusLabel.SetVisibility(bIsVisible && bShowQueryStatus);
    }
}

private function SetQueryStatus(string message)
{
    bShowQueryStatus = true;
    if (StatusLabel != none) {
        StatusLabel.Caption = message;
        StatusLabel.SetVisibility(bVisible);
    }
}

private function ClearQueryStatus()
{
    bShowQueryStatus = false;
    if (StatusLabel != none) {
        StatusLabel.Caption = "";
        StatusLabel.SetVisibility(false);
    }
}

function DoQuery( string query )
{
    local BTClient_ClientReplication CRI;

    if (bWaitingForQuery && CurrentQuery == query) {
        return;
    }

    CurrentQuery = query;
    KillTimer();
    bWaitingForQuery = false;
    PendingRequestId = 0;
    CRI = class'BTClient_ClientReplication'.static.GetRep( PlayerOwner() );
    if( CRI == none )
    {
        SetQueryStatus("Details service is not ready.");
        return;
    }
    if (query == "") {
        SetQueryStatus("Select a row to view its details.");
        return;
    }

    ++CRI.DetailsQuerySerial;
    if (CRI.DetailsQuerySerial <= 0) {
        CRI.DetailsQuerySerial = 1;
    }
    PendingRequestId = CRI.DetailsQuerySerial;
    bWaitingForQuery = true;
    SetQueryStatus("Loading details...");
    SetTimer(10.0, false);
    CRI.ServerPerformQuery(query, PendingRequestId);
}

function InternalOnQueryTimeout(GUIComponent sender)
{
    if (bWaitingForQuery) {
        bWaitingForQuery = false;
        SetQueryStatus("Details request timed out. Select a row to try again.");
    }
}

final function bool IsWaitingForResult(int requestId)
{
    return bWaitingForQuery && PendingRequestId == requestId;
}

function InternalOnQueryReceived( BTQueryDataReplicationInfo queryRI )
{
    if (queryRI == none) {
        return;
    }
    if (!IsWaitingForResult(queryRI.RequestId)) {
        queryRI.Abandon();
        return;
    }

    KillTimer();
    bWaitingForQuery = false;
    if (queryRI.ErrorText != "") {
        SetQueryStatus(queryRI.ErrorText);
        queryRI.Abandon();
        return;
    }
    if (queryRI.DataPanelClass == none) {
        SetQueryStatus("Details are unavailable for this query.");
        queryRI.Abandon();
        return;
    }

    SwitchDataPanel(queryRI);
}

function InternalOnQueryRequest( string newQuery )
{
    SetQuery(newQuery);
}

final function SwitchDataPanel( BTQueryDataReplicationInfo queryRI )
{
    local BTGUI_QueryDataPanel newDataPanel, oldDataPanel;

    oldDataPanel = DataPanel;
    if (oldDataPanel == none) {
        SetQueryStatus("Unable to display details.");
        queryRI.Abandon();
        return;
    }

    newDataPanel = BTGUI_QueryDataPanel(AddComponent(string(queryRI.DataPanelClass)));
    if (newDataPanel == none) {
        SetQueryStatus("Unable to display details.");
        queryRI.Abandon();
        return;
    }

    newDataPanel.SetVisibility(false);
    newDataPanel.WinWidth = oldDataPanel.WinWidth;
    newDataPanel.WinHeight = oldDataPanel.WinHeight;
    newDataPanel.WinTop = oldDataPanel.WinTop;
    newDataPanel.WinLeft = oldDataPanel.WinLeft;
    newDataPanel.bScaleToParent = oldDataPanel.bScaleToParent;
    newDataPanel.bBoundToParent = oldDataPanel.bBoundToParent;
    newDataPanel.OnQueryRequest = InternalOnQueryRequest;
    newDataPanel.OnQueryPlayerRecords = InternalOnQueryPlayerRecords;
    newDataPanel.OnQueryMapRecords = InternalOnQueryMapRecords;
    newDataPanel.ApplyData(queryRI);

    oldDataPanel.SetVisibility(false);
    DataPanel = newDataPanel;
    DataPanel.SetVisibility(bVisible);
    oldDataPanel.Free();
    RemoveComponent(oldDataPanel);

    ClearQueryStatus();

    // Pending record queries deliver version targets after the initial rows.
    if (BTRecordReplicationInfo(queryRI) == none || !BTRecordReplicationInfo(queryRI).bTargetsPending)
        queryRI.Abandon();
}

private function InternalOnQueryPlayerRecords(string playerId)
{
    OnQueryPlayerRecords(playerId);
}

private function InternalOnQueryMapRecords(string mapId)
{
    OnQueryMapRecords(mapId);
}

final function string GetQuery()
{
    return CurrentQuery;
}

final function SetQuery( coerce string query )
{
    DoQuery(query);
}

defaultproperties
{
    OnQueryReceived=InternalOnQueryReceived
    OnTimer=InternalOnQueryTimeout
    OnPreDraw=InternalOnPreDrawLayout

    Begin Object class=BTGUI_QueryDataPanel name=oQueryDataPanel
        WinWidth=1.0
        WinHeight=1.0
        WinTop=0.0
        WinLeft=0.0
        bScaleToParent=True
        bBoundToParent=True
    End Object
    EmptyDataPanel=oQueryDataPanel

    Begin Object Class=GUILabel Name=oStatusLabel
        Caption="Select a row to view its details."
        TextColor=(R=177,G=198,B=216,A=255)
        TextAlign=TXTA_Left
        FontScale=FNS_Small
        TextFont="UT2SmallFont"
        bMultiLine=false
        bTransparent=true
        WinWidth=0.98
        WinHeight=0.045
        WinTop=0.945
        WinLeft=0.01
        bScaleToParent=true
        bBoundToParent=true
    End Object
    StatusLabel=oStatusLabel
}
