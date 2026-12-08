// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_RecordQueryDataPanel extends BTGUI_QueryDataPanel;

var automated GUIButton ViewMapButton, ViewPlayerButton, ViewGhostButton, WatchGhostButton;
var private automated BTGUI_SectionPanel MapSectionBackground;
var private automated BTGUI_SectionPanel RecordInfoBackground;
var private automated GUIImage MapSummaryCanvas;

var private string PlayerId, MapId, RecordMapName, RecordPlayerName, RecordTimeText, RecordDateText;
var private int RecordRank;
var private Color SummaryTitleColor, SummaryAccentColor;
var private Color SummaryCardBackgroundColor, SummaryCardBorderColor;
var private Color SummaryCardLabelColor, SummaryCardValueColor, SummaryCardNoteColor;

function bool InternalOnPreDrawLayout(Canvas C)
{
    local float x, y, width, height, buttonHeight, buttonWidth, profileWidth, rowsHeight;
    local float mapSectionHeight, infoTop, infoHeight, footerHeight, footerTop, footerInset;
    local float availableFooterHeight, rowsTop;
    local int actionRows;
    local bool bStackProfiles;

    x = ActualLeft();
    y = ActualTop();
    width = ActualWidth();
    height = ActualHeight();
    if (width < 80 || height < 40) {
        return false;
    }

    bStackProfiles = width < 260;
    actionRows = 2 + 2*int(bStackProfiles);
    footerInset = 8;
    mapSectionHeight = FMin(FClamp(C.SizeY * 0.18 + 18, 162, 194), height * 0.42);
    MapSectionBackground.SetPosition(x, y, width, mapSectionHeight, true);
    MapSummaryCanvas.SetPosition(
        x + 8, y + MapSectionBackground.HeaderHeight + 6, width - 16,
        mapSectionHeight - MapSectionBackground.HeaderHeight - 12, true
    );
    y += mapSectionHeight + 8;

    availableFooterHeight = height - mapSectionHeight - 8;
    buttonHeight = FMin(
        FClamp(C.SizeY * 0.036, 24, 38),
        FMax(16, (availableFooterHeight - 2*footerInset - (actionRows - 1)*6) / actionRows)
    );
    footerHeight = actionRows * buttonHeight + (actionRows - 1)*6 + 2*footerInset;
    footerTop = ActualTop() + height - footerHeight;

    infoTop = y;
    infoHeight = FMax(0.0, footerTop - infoTop - 8);
    RecordInfoBackground.SetPosition(x, infoTop, width, infoHeight, true);
    rowsTop = infoTop + RecordInfoBackground.HeaderHeight + 6;
    rowsHeight = FMin(
        InternalGetRowHeight(C) * DataRows.Length + 3,
        FMax(0.0, footerTop - rowsTop - 12)
    );
    RowsListBox.SetPosition(x + 8, rowsTop, width - 16, rowsHeight, true);
    y = footerTop + footerInset;

    if (bStackProfiles) {
        buttonWidth = width - 2*footerInset;
        ViewMapButton.SetPosition(x + footerInset, y, buttonWidth, buttonHeight, true);
        y += buttonHeight + 6;
        ViewPlayerButton.SetPosition(x + footerInset, y, buttonWidth, buttonHeight, true);
        y += buttonHeight + 6;
        ViewGhostButton.SetPosition(x + footerInset, y, buttonWidth, buttonHeight, true);
        WatchGhostButton.SetPosition(x + footerInset, y + buttonHeight + 6, buttonWidth, buttonHeight, true);
    } else {
        profileWidth = (width - 2*footerInset - 6) * 0.5;
        ViewMapButton.SetPosition(x + footerInset, y, profileWidth, buttonHeight, true);
        ViewPlayerButton.SetPosition(x + footerInset + profileWidth + 6, y, profileWidth, buttonHeight, true);
        y += buttonHeight + 6;
        ViewGhostButton.SetPosition(x + footerInset, y, profileWidth, buttonHeight, true);
        WatchGhostButton.SetPosition(x + footerInset + profileWidth + 6, y, profileWidth, buttonHeight, true);
    }

    return false;
}

private function DrawRecordSummaryText(Canvas C, float X, float Y, float W, string text)
{
    text = class'BTStaticUtils'.static.FitMessageText(C, text, W);
    C.SetPos(X, Y);
    C.DrawTextClipped(text);
}

private function DrawRecordSummaryBlock(Canvas C, float X, float Y, float W, float H)
{
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);
}

private function DrawRecordSummaryOutline(Canvas C, float X, float Y, float W, float H)
{
    DrawRecordSummaryBlock(C, X, Y, W, 1);
    DrawRecordSummaryBlock(C, X, Y + H - 1, W, 1);
    DrawRecordSummaryBlock(C, X, Y + 1, 1, H - 2);
    DrawRecordSummaryBlock(C, X + W - 1, Y + 1, 1, H - 2);
}

private function DrawRecordSummaryCard(
    Canvas C, float X, float Y, float W, float H, string title, string value,
    string note, bool bRecordTime, Font labelFont, float labelHeight
)
{
    local float valueWidth, valueHeight, valueTop, valueY, noteY, resolutionScale, labelWidth, valueX;
    local float titleY, lineStep, textHeight;

    C.DrawColor = SummaryCardBackgroundColor;
    if (!bRecordTime) {
        C.DrawColor = class'Canvas'.static.MakeColor(25, 60, 85, 255);
    }
    DrawRecordSummaryBlock(C, X, Y, W, H);
    C.DrawColor = SummaryCardBorderColor;
    if (!bRecordTime) {
        C.DrawColor = class'Canvas'.static.MakeColor(40, 124, 155, 255);
    }
    DrawRecordSummaryOutline(C, X, Y, W, H);
    C.Font = labelFont;
    if (bRecordTime) {
        resolutionScale = 1.0;
        class'BTClient_Interaction'.static.MenuRecordTimeTextSize(C, value, valueWidth, valueHeight, resolutionScale);
        if (valueWidth > W - 16) {
            resolutionScale = 0.8;
            class'BTClient_Interaction'.static.MenuRecordTimeTextSize(C, value, valueWidth, valueHeight, resolutionScale);
        }
    } else {
        C.StrLen(value, valueWidth, valueHeight);
    }
    valueWidth = FMin(valueWidth, W - 16.0);
    valueX = X + W - 8.0 - valueWidth;
    C.Font = labelFont;
    C.StrLen(title, labelWidth, textHeight);
    lineStep = labelHeight + 5.0;
    titleY = Y + FMax(5.0, (H - labelHeight - 2.0*lineStep)*0.5);
    valueTop = titleY + lineStep;
    if (labelWidth + valueWidth + 26.0 <= W) {
        titleY = Y + FMax(5.0, (H - labelHeight - lineStep)*0.5);
        valueTop = titleY;
    }
    noteY = valueTop + lineStep;
    C.DrawColor = SummaryCardLabelColor;
    DrawRecordSummaryText(C, X + 8, titleY, W - 16, title);
    valueY = valueTop + (labelHeight - valueHeight)*0.5;
    if (bRecordTime) {
        class'BTClient_Interaction'.static.DrawMenuRecordTimeText(
            C, valueX, valueY, value, SummaryCardValueColor, valueWidth, resolutionScale
        );
    } else {
        C.DrawColor = SummaryCardValueColor;
        DrawRecordSummaryText(C, valueX, valueY, valueWidth, value);
    }

    if (noteY + labelHeight <= Y + H - 4.0) {
        C.Font = labelFont;
        C.DrawColor = SummaryCardNoteColor;
        DrawRecordSummaryText(C, X + 8, noteY, W - 16, note);
    }
}

function bool InternalOnDrawMapSummary(Canvas C)
{
    local float width, textWidth, height, titleHeight, labelHeight, cardY, cardHeight, cardWidth;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY, oldCurYL;
    local byte oldStyle;
    local Color oldDrawColor;
    local Font oldFont, titleFont, labelFont;
    local GUIFont menuFont;
    local bool oldCenter;

    width = MapSummaryCanvas.ActualWidth();
    height = MapSummaryCanvas.ActualHeight();
    if (width < 100 || height < 70) {
        return true;
    }

    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldCurYL = C.CurYL;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;
    oldFont = C.Font;
    oldCenter = C.bCenter;

    C.SetOrigin(MapSummaryCanvas.ActualLeft(), MapSummaryCanvas.ActualTop());
    C.SetClip(width, height);
    C.Style = 1;
    C.bCenter = false;
    titleFont = class'UT2MidGameFont'.static.GetMidGameFont(C.SizeX);
    menuFont = Controller.GetMenuFont("UT2SmallFont");
    if (menuFont != none) {
        labelFont = menuFont.GetFont(int(C.SizeX * 0.8));
    } else {
        labelFont = Font'UT2003Fonts.jFontSmallText800x600';
    }

    C.Font = titleFont;
    C.StrLen("Ag", textWidth, titleHeight);
    C.DrawColor = SummaryTitleColor;
    DrawRecordSummaryText(C, 8, 3, width - 16, RecordMapName);
    C.Font = labelFont;
    C.StrLen("Ag", textWidth, labelHeight);
    C.DrawColor = SummaryAccentColor;
    DrawRecordSummaryText(C, 8, titleHeight + 5, width - 16,
        "Record holder:" @ RecordPlayerName);

    cardY = titleHeight + labelHeight + 16;
    cardHeight = FMin(height - cardY - 4, labelHeight*3 + 24);
    cardY += (height - cardY - cardHeight - 4)*0.5;
    cardWidth = (width - 10) * 0.5;
    DrawRecordSummaryCard(C, 0, cardY, cardWidth, cardHeight, "Rank",
        "#"$string(RecordRank), "Map position", false, labelFont, labelHeight);
    DrawRecordSummaryCard(C, cardWidth + 10, cardY, cardWidth, cardHeight,
        "Record Time", RecordTimeText, "Set "$RecordDateText, true,
        labelFont, labelHeight);

    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.CurYL = oldCurYL;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    C.Font = oldFont;
    C.bCenter = oldCenter;
    return true;
}

private static function string FormatDodgeTiming(float time)
{
    if (time == 0.0) {
        return "N/A";
    }

    return class'BTClient_Interaction'.static.FormatTimeCompact(time, true);
}

function ApplyData( BTQueryDataReplicationInfo queryRI )
{
    local BTRecordReplicationInfo myQueryRI;

    myQueryRI = BTRecordReplicationInfo(queryRI);

    if (myQueryRI == none)
        return;

    RecordMapName = myQueryRI.MapName;
    RecordPlayerName = class'GUIComponent'.static.StripColorCodes(myQueryRI.PlayerName);
    RecordRank = myQueryRI.RecordRank;
    RecordTimeText = class'BTClient_Interaction'.static.FormatTimeCompact(myQueryRI.RecordTime);
    RecordDateText = class'BTClient_Interaction'.static.UnixDateToString(myQueryRI.RecordDate);

    // Completed Objectives
    DataRows[0].Value = Formatize(myQueryRI.Completed, F_Numeric);
    DataRows[1].Value = FormatDodgeTiming(myQueryRI.AverageDodgeTiming);
    DataRows[2].Value = FormatDodgeTiming(myQueryRI.BestDodgeTiming);
    DataRows[3].Value = FormatDodgeTiming(myQueryRI.WorstDodgeTiming);
    DataRows[4].Value = Eval(myQueryRI.GhostId > 0, "Yes", "No");

    if (myQueryRI.bRequesterHasRecord)
    {
        DataRows[5].Value = class'BTClient_Interaction'.static.FormatTimeCompact(myQueryRI.RequesterRecordTime);
        DataRows[6].Value = Eval(myQueryRI.bRequesterRecordUsedCheckpoint, "Yes", "No");
    }
    else
    {
        DataRows[5].Value = "N/A";
        DataRows[6].Value = "N/A";
    }

    if (myQueryRI.GhostId > 0 && myQueryRI.bIsCurrentMap) {
        ViewGhostButton.EnableMe();
        WatchGhostButton.EnableMe();
    } else {
        ViewGhostButton.DisableMe();
        WatchGhostButton.DisableMe();
    }

    PlayerId = myQueryRI.PlayerId;
    MapId = myQueryRI.MapId;
    if( PlayerId == "" || PlayerId == "0" )
    {
        ViewPlayerButton.DisableMe();
    }
}

function bool InternalOnClick( GUIComponent sender )
{
    switch( sender )
    {
        case ViewMapButton:
            OnQueryRequest("map:"$MapId);
            return true;

        case ViewPlayerButton:
            OnQueryRequest("player:"$PlayerId);
            return true;

        case ViewGhostButton:
            PlayerOwner().ConsoleCommand("mutate recordghost" @ MapId @ PlayerId);
            Controller.CloseAll(false, true);
            return true;

        case WatchGhostButton:
            PlayerOwner().ConsoleCommand("mutate watchrecordghost" @ MapId @ PlayerId);
            Controller.CloseAll(false, true);
            return true;
    }
    return false;
}

defaultproperties
{
    OnPreDraw=InternalOnPreDrawLayout

    DataRows(0)=(Caption="Objectives Completed")
    DataRows(1)=(Caption="Average Dodge")
    DataRows(2)=(Caption="Best Dodge")
    DataRows(3)=(Caption="Worst Dodge")
    DataRows(4)=(Caption="Ghost Recorded")
    DataRows(5)=(Caption="Your Record",Format=F_Time)
    DataRows(6)=(Caption="Set Checkpoint")

    SummaryTitleColor=(R=241,G=246,B=252,A=255)
    SummaryAccentColor=(R=112,G=211,B=227,A=255)
    SummaryCardBackgroundColor=(R=27,G=37,B=47,A=255)
    SummaryCardBorderColor=(R=47,G=70,B=88,A=255)
    SummaryCardLabelColor=(R=196,G=217,B=232,A=255)
    SummaryCardValueColor=(R=255,G=209,B=104,A=255)
    SummaryCardNoteColor=(R=159,G=182,B=200,A=255)

    Begin Object Class=BTGUI_SectionPanel Name=oMapSectionBackground
        Caption="MAP"
        HeaderHeight=25
        bAcceptsInput=false
        RenderWeight=0.1
    End Object
    MapSectionBackground=oMapSectionBackground

    Begin Object Class=GUIImage Name=oMapSummaryCanvas
        Image=none
        RenderWeight=0.2
        OnDraw=InternalOnDrawMapSummary
    End Object
    MapSummaryCanvas=oMapSummaryCanvas

    Begin Object Class=BTGUI_SectionPanel Name=oRecordInfoBackground
        Caption="RECORD INFO"
        HeaderHeight=25
        bAcceptsInput=false
        RenderWeight=0.1
    End Object
    RecordInfoBackground=oRecordInfoBackground

    begin object class=GUIButton name=oViewMapButton
        WinTop=0.80
        WinHeight=0.09
        WinWidth=0.48
        WinLeft=0.01
        FontScale=FNS_Small
        StyleName="BTButton"
        Caption="Map Profile"
        OnClick=InternalOnClick
    end object
    ViewMapButton=oViewMapButton

    begin object class=GUIButton name=oViewPlayerButton
        WinTop=0.9
        WinHeight=0.09
        WinWidth=0.48
        WinLeft=0.01
        FontScale=FNS_Small
        StyleName="BTButton"
        Caption="Player Profile"
        OnClick=InternalOnClick
    end object
    ViewPlayerButton=oViewPlayerButton

    begin object class=GUIButton name=oViewGhostButton
        WinTop=0.9
        WinHeight=0.09
        WinWidth=0.48
        WinLeft=0.51
        FontScale=FNS_Small
        StyleName="BTButton"
        Caption="Race Ghost"
        OnClick=InternalOnClick
    end object
    ViewGhostButton=oViewGhostButton

    Begin Object Class=GUIButton Name=oWatchGhostButton
        FontScale=FNS_Small
        StyleName="BTButton"
        Caption="Watch Ghost"
        OnClick=InternalOnClick
    End Object
    WatchGhostButton=oWatchGhostButton
}
