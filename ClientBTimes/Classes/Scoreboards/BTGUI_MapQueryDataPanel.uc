// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_MapQueryDataPanel extends BTGUI_QueryDataPanel;

var private automated BTGUI_SectionPanel MapSectionBackground, RecordInfoBackground;
var private automated GUILabel MapNameLabel, MapStatusLabel;
var private automated GUIButton ViewRecordsButton;
var private automated BTGUI_OutlineActionIcon ViewRecordsIcon;

var private string MapId;

event InitComponent(GUIController controller, GUIComponent owner)
{
    super.InitComponent(controller, owner);
    ViewRecordsIcon.TargetButton = ViewRecordsButton;
}

function bool InternalOnPreDrawLayout(Canvas C)
{
    local float x, y, width, height, mapSectionHeight, footerTop, buttonHeight;
    local float infoTop, rowsTop, rowsHeight;

    x = ActualLeft();
    y = ActualTop();
    width = ActualWidth();
    height = ActualHeight();
    if (width < 80 || height < 120) {
        return false;
    }

    mapSectionHeight = FMin(FClamp(C.SizeY * 0.115, 96, 116), height * 0.26);
    MapSectionBackground.SetPosition(x, y, width, mapSectionHeight, true);
    MapNameLabel.SetPosition(
        x + 12, y + MapSectionBackground.HeaderHeight + 5, width - 24, 25, true
    );
    MapStatusLabel.SetPosition(
        x + 12, y + MapSectionBackground.HeaderHeight + 32, width - 24, 21, true
    );

    buttonHeight = FClamp(C.SizeY * 0.038, 28, 38);
    footerTop = y + height - buttonHeight - 16;
    ViewRecordsButton.SetPosition(x + 8, footerTop + 8, width - 16, buttonHeight, true);

    infoTop = y + mapSectionHeight + 8;
    RecordInfoBackground.SetPosition(x, infoTop, width, FMax(0.0, footerTop - infoTop - 8), true);
    rowsTop = infoTop + RecordInfoBackground.HeaderHeight + 6;
    rowsHeight = FMin(
        InternalGetRowHeight(C) * DataRows.Length + 3,
        FMax(0.0, footerTop - rowsTop - 12)
    );
    RowsListBox.SetPosition(x + 8, rowsTop, width - 16, rowsHeight, true);

    return false;
}

function ApplyData(BTQueryDataReplicationInfo queryRI)
{
    local BTQueryMapDataReplicationInfo mapRI;

    super.ApplyData(queryRI);
    mapRI = BTQueryMapDataReplicationInfo(queryRI);
    if (mapRI == none) {
        return;
    }

    MapId = mapRI.MapId;
    MapNameLabel.Caption = mapRI.MapName;
    MapStatusLabel.Caption = Eval(mapRI.bIsRanked, "RANKED", "UNRANKED")
        @ "|" @ Eval(mapRI.bMapIsActive, "AVAILABLE", "UNAVAILABLE");
    if (MapId == "" || MapId == "0") {
        ViewRecordsButton.DisableMe();
    } else {
        ViewRecordsButton.EnableMe();
    }
}

function bool InternalOnClick(GUIComponent sender)
{
    if (sender == ViewRecordsButton) {
        OnQueryMapRecords(MapId);
        return true;
    }

    return false;
}

defaultproperties
{
    OnPreDraw=InternalOnPreDrawLayout

    DataRows(0)=(Caption="First Played On",Bind=RegisterDate,Format=F_Date)
    DataRows(1)=(Caption="Last Played On",Bind=LastPlayedDate,Format=F_Date)
    DataRows(2)=(Caption="Trial Rating",Bind=Rating,Format=F_Rating)
    DataRows(3)=(Caption="Mean Record Time",Bind=AverageRecordTime,Format=F_Time)
    DataRows(4)=(Caption="Played Hours",Bind=PlayHours,Format=F_Hours)
    DataRows(5)=(Caption="Completions",Bind=CompletedCount,Format=F_Numeric)
    DataRows(6)=(Caption="Record Hijacks",Bind=HijackedCount,Format=F_Numeric)
    DataRows(7)=(Caption="Failed Sessions",Bind=FailedCount,Format=F_Numeric)

    Begin Object Class=BTGUI_SectionPanel Name=oMapSectionBackground
        Caption="MAP"
        HeaderHeight=25
        bAcceptsInput=false
        RenderWeight=0.1
    End Object
    MapSectionBackground=oMapSectionBackground

    Begin Object Class=GUILabel Name=oMapNameLabel
        TextColor=(R=241,G=246,B=252,A=255)
        TextAlign=TXTA_Left
        TextFont="UT2SmallFont"
        FontScale=FNS_Medium
        bMultiLine=false
        bTransparent=true
        RenderWeight=0.2
    End Object
    MapNameLabel=oMapNameLabel

    Begin Object Class=GUILabel Name=oMapStatusLabel
        TextColor=(R=112,G=211,B=227,A=255)
        TextAlign=TXTA_Left
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        bMultiLine=false
        bTransparent=true
        RenderWeight=0.2
    End Object
    MapStatusLabel=oMapStatusLabel

    Begin Object Class=BTGUI_SectionPanel Name=oRecordInfoBackground
        Caption="MAP INFO"
        HeaderHeight=25
        bAcceptsInput=false
        RenderWeight=0.1
    End Object
    RecordInfoBackground=oRecordInfoBackground

    Begin Object Class=GUIButton Name=oViewRecordsButton
        FontScale=FNS_Small
        StyleName="BTButton"
        Caption="View Records"
        Hint="Show the leaderboard records for this map."
        OnClick=InternalOnClick
    End Object
    ViewRecordsButton=oViewRecordsButton

    Begin Object Class=BTGUI_OutlineActionIcon Name=oViewRecordsIcon
        ActionIcon=OAI_RankedRecords
    End Object
    ViewRecordsIcon=oViewRecordsIcon
}
