// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_QueryPanel extends GUIPanel;

var automated GUIHeader Header;
var automated GUILabel QueryLabel;
var automated GUIEditBox QueryBox;
var automated GUIImage PanelImage;
var automated BTGUI_QueryDataPanel DataPanel;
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
    SetQueryStatus("Select a row to view its details.");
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

function InternalOnQueryReceived( BTQueryDataReplicationInfo queryRI )
{
    if (queryRI == none) {
        return;
    }
    if (queryRI.RequestId != PendingRequestId || !bWaitingForQuery) {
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

    begin object class=GUILabel name=oQueryLabel
        WinTop=0.0
        WinHeight=0.06
        WinWidth=0.195
        WinLeft=0.0
        bScaleToParent=True
        bBoundToParent=True
        Caption="Search"
        TextColor=(R=255,G=255,B=255,A=255)
        TextAlign=TXTA_Center
        bTransparent=false
        FontScale=FNS_Small
        StyleName="BTLabel"
    end object
    QueryLabel=oQueryLabel

    begin object class=GUIEditBox name=oQueryBox
        WinTop=0.0
        WinHeight=0.06
        WinWidth=0.8
        WinLeft=0.2
        bScaleToParent=True
        bBoundToParent=True
        OnChange=InternalOnQueryChange
        StyleName="BTEditBox"
    end object
    QueryBox=oQueryBox

	Begin Object class=GUIHeader name=oHeader
		Caption="Details"
		WinWidth=1
		WinHeight=0.043750
		WinLeft=0
		WinTop=0.065
		RenderWeight=0.1
		FontScale=FNS_Small
		bUseTextHeight=true
		ScalingType=SCALE_X
		StyleName="BTHeader"
	End Object
	Header=oHeader

    Begin Object class=BTGUI_QueryDataPanel name=oQueryDataPanel
        WinWidth=1.0
        WinHeight=0.820
        WinTop=0.115
        WinLeft=0.0
        bScaleToParent=True
        bBoundToParent=True
    End Object
    DataPanel=oQueryDataPanel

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
