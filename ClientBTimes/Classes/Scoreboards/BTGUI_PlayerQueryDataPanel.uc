// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_PlayerQueryDataPanel extends BTGUI_QueryDataPanel;

var private automated BTGUI_SectionPanel PlayerSectionBackground;
var private automated BTGUI_SectionPanel RankingInfoBackground;
var private automated GUILabel PlayerNameLabel, PlayerCountryLabel;
var private automated GUIButton ViewRankedRecordsButton;
var private automated BTGUI_OutlineActionIcon ViewRankedRecordsIcon;

var private string PlayerId;

event InitComponent(GUIController controller, GUIComponent owner)
{
    super.InitComponent(controller, owner);
    ViewRankedRecordsIcon.TargetButton = ViewRankedRecordsButton;
}

function bool InternalOnPreDrawLayout(Canvas C)
{
    local float x, y, width, height, playerSectionHeight, playerHeaderHeight;
    local float footerTop, footerHeight, buttonHeight, infoTop, rowsTop, rowsHeight;

    x = ActualLeft();
    y = ActualTop();
    width = ActualWidth();
    height = ActualHeight();
    if (width < 80 || height < 120) {
        return false;
    }

    playerHeaderHeight = PlayerSectionBackground.HeaderHeight;
    playerSectionHeight = FMin(FClamp(C.SizeY * 0.115, 96, 116), height * 0.26);
    PlayerSectionBackground.SetPosition(x, y, width, playerSectionHeight, true);
    PlayerNameLabel.SetPosition(x + 12, y + playerHeaderHeight + 5, width - 24, 25, true);
    PlayerCountryLabel.SetPosition(x + 12, y + playerHeaderHeight + 32, width - 24, 21, true);

    buttonHeight = FClamp(C.SizeY * 0.038, 28, 38);
    footerHeight = buttonHeight + 16;
    footerTop = y + height - footerHeight;
    ViewRankedRecordsButton.SetPosition(
        x + 8, footerTop + 8, width - 16, buttonHeight, true
    );

    infoTop = y + playerSectionHeight + 8;
    RankingInfoBackground.SetPosition(x, infoTop, width, FMax(0.0, footerTop - infoTop - 8), true);
    rowsTop = infoTop + RankingInfoBackground.HeaderHeight + 6;
    rowsHeight = FMin(
        InternalGetRowHeight(C) * DataRows.Length + 3,
        FMax(0.0, footerTop - rowsTop - 12)
    );
    RowsListBox.SetPosition(x + 8, rowsTop, width - 16, rowsHeight, true);
    return false;
}

function ApplyData(BTQueryDataReplicationInfo queryRI)
{
    local BTPlayerProfileReplicationInfo myRI;

    super.ApplyData(queryRI);
    myRI = BTPlayerProfileReplicationInfo(queryRI);
    if (myRI == none) {
        return;
    }

    PlayerId = myRI.PlayerId;
    PlayerNameLabel.Caption = class'GUIComponent'.static.StripColorCodes(myRI.PlayerName);
    if (myRI.CountryCode == "") {
        PlayerCountryLabel.Caption = "Country unavailable";
    } else {
        PlayerCountryLabel.Caption = "Country:" @ myRI.CountryCode;
    }

    if (PlayerId == "" || PlayerId == "0") {
        ViewRankedRecordsButton.DisableMe();
    } else {
        ViewRankedRecordsButton.EnableMe();
    }
}

function bool InternalOnClick(GUIComponent sender)
{
    if (sender == ViewRankedRecordsButton) {
        OnQueryPlayerRecords(PlayerId);
        return true;
    }
    return false;
}

defaultproperties
{
    OnPreDraw=InternalOnPreDrawLayout

    DataRows(0)=(Caption="First Played On",Bind=RegisterDate,Format=F_Date)
    DataRows(1)=(Caption="Last Played On",Bind=LastPlayedDate,Format=F_Date)
    DataRows(2)=(Caption="Played Hours",Bind=PlayTime,Format=F_Hours)
    DataRows(3)=(Caption="Ranked Trial Rating",Bind=RankedELORating,Format=F_Rating)
    DataRows(4)=(Caption="Ranked Trial Rating Change",Bind=RankedELORatingChange,Format=F_RatingChange)
    DataRows(5)=(Caption="Ranked Stars",Bind=NumStars,Format=F_Numeric)
    DataRows(6)=(Caption="Ranked Records",Bind=NumRankedRecords,Format=F_Numeric)
    DataRows(7)=(Caption="Personal Bests",Bind=NumRecords,Format=F_Numeric)
    DataRows(8)=(Caption="Objectives Completed",Bind=NumObjectives,Format=F_Numeric)
    DataRows(9)=(Caption="Map Sessions",Bind=NumRounds,Format=F_Numeric)
    DataRows(10)=(Caption="Records Hijacked",Bind=NumHijacks,Format=F_Numeric)
    DataRows(11)=(Caption="Solo Completions",Bind=NumFinishes,Format=F_Numeric)
    DataRows(12)=(Caption="Accolade Points",Bind=AchievementPoints)

    Begin Object Class=BTGUI_SectionPanel Name=oPlayerSectionBackground
        Caption="PLAYER"
        HeaderHeight=25
        bAcceptsInput=false
        RenderWeight=0.1
    End Object
    PlayerSectionBackground=oPlayerSectionBackground

    Begin Object Class=GUILabel Name=oPlayerNameLabel
        TextColor=(R=241,G=246,B=252,A=255)
        TextAlign=TXTA_Left
        TextFont="UT2SmallFont"
        FontScale=FNS_Medium
        bMultiLine=false
        bTransparent=true
        RenderWeight=0.2
    End Object
    PlayerNameLabel=oPlayerNameLabel

    Begin Object Class=GUILabel Name=oPlayerCountryLabel
        TextColor=(R=112,G=211,B=227,A=255)
        TextAlign=TXTA_Left
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        bMultiLine=false
        bTransparent=true
        RenderWeight=0.2
    End Object
    PlayerCountryLabel=oPlayerCountryLabel

    Begin Object Class=BTGUI_SectionPanel Name=oRankingInfoBackground
        Caption="RANKING INFO"
        HeaderHeight=25
        bAcceptsInput=false
        RenderWeight=0.1
    End Object
    RankingInfoBackground=oRankingInfoBackground

    Begin Object Class=GUIButton Name=oViewRankedRecordsButton
        FontScale=FNS_Small
        StyleName="BTButton"
        Caption="View Records"
        OnClick=InternalOnClick
    End Object
    ViewRankedRecordsButton=oViewRankedRecordsButton

    Begin Object Class=BTGUI_OutlineActionIcon Name=oViewRankedRecordsIcon
        ActionIcon=OAI_RankedRecords
    End Object
    ViewRankedRecordsIcon=oViewRankedRecordsIcon
}
