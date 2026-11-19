// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_QueryPanel extends GUIPanel;

var private automated BTGUI_PreviewCanvas PanelBackground;
var automated GUIEditBox QueryBox;
var private automated BTGUI_QueryDataPanel EmptyDataPanel;
var private BTGUI_QueryDataPanel DataPanel;
var automated GUILabel StatusLabel;
var private int PendingRequestId;
var private bool bShowQueryStatus, bWaitingForQuery;

delegate OnQueryReceived( BTQueryDataReplicationInfo queryRI );

event Free()
{
    KillTimer();
    bWaitingForQuery = false;
    PendingRequestId = 0;
    bShowQueryStatus = false;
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
    local float x, y, width, controlHeight, statusHeight, statusTop, dataTop;

    x = ActualLeft() + 12;
    y = ActualTop() + PanelBackground.HeaderHeight + 12;
    width = ActualWidth() - 24;
    controlHeight = FClamp(C.SizeY * 0.036, 26, 40);
    statusHeight = FClamp(C.SizeY * 0.027, 20, 30);
    statusTop = ActualTop() + ActualHeight() - statusHeight - 12;
    dataTop = y + controlHeight + 8;
    if (width < 90 || statusTop - dataTop < 12) {
        return false;
    }

    QueryBox.SetPosition(x, y, width, controlHeight, true);
    StatusLabel.SetPosition(x, statusTop, width, statusHeight, true);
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

function InternalOnQueryChange( GUIComponent sender )
{
    DoQuery(GetQuery());
}

function DoQuery( string query )
{
    local BTClient_ClientReplication CRI;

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
    newDataPanel.ApplyData(queryRI);

    oldDataPanel.SetVisibility(false);
    DataPanel = newDataPanel;
    DataPanel.SetVisibility(bVisible);
    oldDataPanel.Free();
    RemoveComponent(oldDataPanel);

    ClearQueryStatus();

    queryRI.Abandon();
}

final function string GetQuery()
{
	return QueryBox.GetText();
}

final function SetQuery( coerce string query )
{
    if (QueryBox.GetText() == query) {
        DoQuery(query);
    } else {
        QueryBox.SetText(query);
    }
}

defaultproperties
{
	OnQueryReceived=InternalOnQueryReceived
    OnTimer=InternalOnQueryTimeout
    OnPreDraw=InternalOnPreDrawLayout

    Begin Object Class=BTGUI_PreviewCanvas Name=oPanelBackground
        Caption="DETAILS"
        WinWidth=1
        WinHeight=1
        bAcceptsInput=false
    End Object
    PanelBackground=oPanelBackground

    begin object Class=BTGUI_SearchEditBox name=oQueryBox
        WinTop=0.06
        WinHeight=0.06
        WinWidth=0.94
        WinLeft=0.03
        bScaleToParent=True
        bBoundToParent=True
        OnChange=InternalOnQueryChange
        StyleName="BTEditBox"
        BorderOffsets(0)=8
        BorderOffsets(1)=3
        BorderOffsets(2)=6
        BorderOffsets(3)=3
        FontScale=FNS_Small
    end object
    QueryBox=oQueryBox

    Begin Object class=BTGUI_QueryDataPanel name=oQueryDataPanel
        WinWidth=0.94
        WinHeight=0.785
        WinTop=0.140
        WinLeft=0.03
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
        WinWidth=0.94
        WinHeight=0.045
        WinTop=0.945
        WinLeft=0.03
        bScaleToParent=true
        bBoundToParent=true
    End Object
    StatusLabel=oStatusLabel
}
