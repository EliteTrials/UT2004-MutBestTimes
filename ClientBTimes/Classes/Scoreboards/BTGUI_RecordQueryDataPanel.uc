// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_RecordQueryDataPanel extends BTGUI_QueryDataPanel;

var automated GUIButton ViewMapButton, ViewPlayerButton, ViewGhostButton, WatchGhostButton;
var private automated BTGUI_GhostLoopToggle LoopGhostToggle;
var private automated BTGUI_SectionPanel MapSectionBackground;
var private automated BTGUI_SectionPanel RecordInfoBackground;
var private automated GUIImage MapSummaryCanvas, TargetCanvas;
var private BTRecordReplicationInfo PendingTargets;
var private int TargetMs[8], RecordMs;
var private string TierName[8];
var private bool bComparable;

var private string PlayerId, MapId, RecordMapName, RecordPlayerName, RecordTimeText, RecordDateText;
var private int RecordRank;
var private Color SummaryTitleColor, SummaryAccentColor;
var private Color SummaryCardValueColor;

function bool InternalOnPreDrawLayout(Canvas C)
{
    local float x, y, width, height, buttonHeight, buttonWidth, profileWidth, rowsHeight;
    local float mapSectionHeight, infoTop, infoHeight, footerHeight, footerTop, footerInset;
    local float availableFooterHeight, rowsTop;
    local float loopWidth, watchWidth, watchLeft;
    local int actionRows;
    local bool bStackProfiles;

    x = ActualLeft();
    y = ActualTop();
    width = ActualWidth();
    height = ActualHeight();
    if (width < 80 || height < 40) {
        return false;
    }

    bStackProfiles = width < 360;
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
    y = FMin(112, FMax(0, footerTop - rowsTop - 64));
    if (y < 72) y = 0;
    TargetCanvas.SetVisibility(y > 0);
    TargetCanvas.SetPosition(x + 8, footerTop - 14 - y, width - 16, y, true);
    rowsHeight = FMin(
        InternalGetRowHeight(C) * DataRows.Length + 3,
        FMax(0.0, footerTop - rowsTop - y - 18)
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
        y += buttonHeight + 6;
        watchWidth = buttonWidth;
        watchLeft = x + footerInset;
    } else {
        profileWidth = (width - 2*footerInset - 6) * 0.5;
        ViewMapButton.SetPosition(x + footerInset, y, profileWidth, buttonHeight, true);
        ViewPlayerButton.SetPosition(x + footerInset + profileWidth + 6, y, profileWidth, buttonHeight, true);
        y += buttonHeight + 6;
        ViewGhostButton.SetPosition(x + footerInset, y, profileWidth, buttonHeight, true);
        watchWidth = profileWidth;
        watchLeft = x + footerInset + profileWidth + 6;
    }

    loopWidth = FMin(LoopGhostToggle.GetPreferredWidth(buttonHeight), watchWidth*0.36);
    WatchGhostButton.SetPosition(watchLeft, y, watchWidth - loopWidth - 6, buttonHeight, true);
    LoopGhostToggle.SetPosition(watchLeft + watchWidth - loopWidth, y, loopWidth, buttonHeight, true);

    return false;
}

private function DrawRecordSummaryText(Canvas C, float X, float Y, float W, string text)
{
    text = class'BTStaticUtils'.static.FitMessageText(C, text, W);
    C.SetPos(X, Y);
    C.DrawTextClipped(text);
}

private function DrawRecordSummaryCard(
    Canvas C, float X, float Y, float W, float H, string title, string value,
    string note, bool bRecordTime, Font labelFont, float labelHeight
)
{
    local float valueWidth, valueHeight, valueTop, valueY, noteY, resolutionScale, labelWidth, valueX;
    local float titleY, lineStep, textHeight;
    local float contentRight;

    contentRight = class'BTStaticUtils'.static.DrawMetricCardBase(C, X, Y, W, H);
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
    valueWidth = FMin(valueWidth, contentRight - X - 8.0);
    valueX = contentRight - valueWidth;
    C.Font = labelFont;
    C.StrLen(title, labelWidth, textHeight);
    lineStep = labelHeight + 5.0;
    titleY = Y + FMax(5.0, (H - labelHeight - 2.0*lineStep)*0.5);
    valueTop = titleY + lineStep;
    if (labelWidth + valueWidth + 10.0 <= contentRight - X - 16.0) {
        titleY = Y + FMax(5.0, (H - labelHeight - lineStep)*0.5);
        valueTop = titleY;
    }
    noteY = valueTop + lineStep;
    C.DrawColor = class'BTStaticUtils'.default.StatCardLabelColor;
    DrawRecordSummaryText(C, X + 8, titleY, contentRight - X - 16, title);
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
        C.DrawColor = class'BTStaticUtils'.default.StatCardNoteColor;
        DrawRecordSummaryText(C, X + 8, noteY, contentRight - X - 16, note);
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

private function ReadSpecialTargets(BTRecordReplicationInfo source)
{
    TargetMs[6] = source.ArchitectMillis;
    TargetMs[7] = source.TasMillis;
}

function bool DrawTargets(Canvas C)
{
    local int i, tier;
    local float x, y, w, h, tw, th, iconW, top;
    local Texture icon;
    local string value;
    local Font savedFont;
    local Color savedColor;
    local byte savedStyle;
    local bool savedCenter;

    if (PendingTargets != none && !PendingTargets.bTargetsPending) {
        ReadSpecialTargets(PendingTargets);
        PendingTargets.Abandon();
        PendingTargets = none;
    }
    w = int((TargetCanvas.ActualWidth() - 6) / 2);
    h = int(TargetCanvas.ActualHeight() / 4) - 3;
    if (h < 14 || w < 70) return true;
    savedFont = C.Font;
    savedColor = C.DrawColor;
    savedStyle = C.Style;
    savedCenter = C.bCenter;
    C.bCenter = false;
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    iconW = FMin(38, h * 1.8);
    for (i = 0; i < 8; ++i) {
        tier = i;
        if (i < 6) tier = 5-i;
        if (tier == 7 && TargetMs[tier] <= 0) continue;
        x = TargetCanvas.ActualLeft() + (i % 2)*(w+6);
        y = TargetCanvas.ActualTop() + (i / 2)*(h+3);
        C.Style = 1;
        C.DrawColor = class'Canvas'.static.MakeColor(12,16,20,255);
        C.SetPos(x,y);
        C.DrawTileClipped(Texture'Engine.WhiteTexture',w,h,0,0,1,1);
        if (tier == 7) icon = Texture'MedalTAS';
        else icon = class'BTClient_Resources'.default.MedalIcons[tier+1];
        C.Style = 5;
        C.DrawColor = class'Canvas'.static.MakeColor(255,255,255,255);
        C.SetPos(x+3,y+(h-iconW/2)/2);
        C.DrawTileClipped(icon,iconW,iconW/2,0,0,icon.USize,icon.VSize);
        value = "-";
        if (TargetMs[tier] > 0)
            value = class'BTClient_Interaction'.static.FormatTimeCompact(float(TargetMs[tier])/1000);
        C.StrLen(value,tw,th);
        top = y + (h-th)/2;
        C.DrawColor = SummaryTitleColor;
        if (w > iconW+tw+24)
            DrawRecordSummaryText(C,x+iconW+7,top,w-iconW-tw-16,TierName[tier]);
        C.DrawColor = SummaryCardValueColor;
        if (tier == 7 && bComparable && RecordMs <= TargetMs[tier])
            C.DrawColor = class'Canvas'.static.MakeColor(76,240,191,255);
        C.SetPos(x+w-tw-5,top);
        C.DrawTextClipped(value);
    }
    C.Style = savedStyle;
    C.Font = savedFont;
    C.DrawColor = savedColor;
    C.bCenter = savedCenter;
    return true;
}

function ApplyData( BTQueryDataReplicationInfo queryRI )
{
    local BTRecordReplicationInfo myQueryRI;
    local int i;

    myQueryRI = BTRecordReplicationInfo(queryRI);

    if (myQueryRI == none)
        return;

    for (i = 0; i < 6; ++i) TargetMs[i] = myQueryRI.Targets[i];
    ReadSpecialTargets(myQueryRI);
    if (myQueryRI.bTargetsPending) PendingTargets = myQueryRI;
    RecordMs = Round(myQueryRI.RecordTime * 1000);
    bComparable = myQueryRI.bComparable;
    RecordMapName = myQueryRI.MapName;
    RecordPlayerName = myQueryRI.PlayerName;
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
        LoopGhostToggle.EnableMe();
    } else {
        ViewGhostButton.DisableMe();
        WatchGhostButton.DisableMe();
        LoopGhostToggle.DisableMe();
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

    TierName(0)="Sapphire"
    TierName(1)="Iron"
    TierName(2)="Copper"
    TierName(3)="Bronze"
    TierName(4)="Silver"
    TierName(5)="Gold"
    TierName(6)="Architect"
    TierName(7)="TAS"
    Begin Object Class=GUIImage Name=oTargetCanvas
        Image=none
        RenderWeight=0.25
        OnDraw=DrawTargets
        bAcceptsInput=false
    End Object
    TargetCanvas=oTargetCanvas

    SummaryTitleColor=(R=241,G=246,B=252,A=255)
    SummaryAccentColor=(R=112,G=211,B=227,A=255)
    SummaryCardValueColor=(R=255,G=209,B=104,A=255)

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
        StyleName="BTSecondaryButton"
        Caption="Race Ghost"
        OnClick=InternalOnClick
    end object
    ViewGhostButton=oViewGhostButton

    Begin Object Class=GUIButton Name=oWatchGhostButton
        FontScale=FNS_Small
        StyleName="BTSecondaryButton"
        Caption="Watch Ghost"
        OnClick=InternalOnClick
    End Object
    WatchGhostButton=oWatchGhostButton

    Begin Object Class=BTGUI_GhostLoopToggle Name=oLoopGhostToggle
        FontScale=FNS_Small
    End Object
    LoopGhostToggle=oLoopGhostToggle
}
