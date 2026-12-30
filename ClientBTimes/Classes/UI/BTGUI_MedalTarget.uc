class BTGUI_MedalTarget extends BTGUI_TabBase;

var private automated BTGUI_SectionPanel Frame;
var private automated BTGUI_ComboBox MedalFilter, DifficultyFilter;
var private automated GUIListBox Trials;
var private automated GUILabel Status;
var private automated GUIButton PinnedButton, PinButton, PlayButton, RefreshButton;
var private BTClient_ClientReplication Client;
var private array<BTClient_ClientReplication.sMedalTargetRow> Rows;
var private int QueryId, ActionId, Page, PageCount, Total, PendingPage, DifficultyCount;
var private int HoveredTrialIndex;
var private float LastRequest, RequestDeadline;
var private float TrialHoverStartedAt;
var private byte PendingAction;
var private int PendingPinRow;
var private bool bActive, bPinnedOnly, bQueued, bUpdatingFilters, bScrollLoadFailed;

function InitComponent(GUIController inController, GUIComponent inOwner)
{
    local int i;

    super.InitComponent(inController, inOwner);
    MedalFilter.ReadOnly(true);
    DifficultyFilter.ReadOnly(true);
    MedalFilter.AddItem("All medals",, "0");
    for (i = 1; i <= 6; ++i) {
        MedalFilter.AddItem(class'BTStaticUtils'.static.GetRecordMedalName(i),, string(i));
    }
    MedalFilter.SetIndex(0);
    DifficultyFilter.AddItem("All difficulties",, "0");
    DifficultyFilter.SetIndex(0);
    MedalFilter.OnChange = FiltersChanged;
    DifficultyFilter.OnChange = FiltersChanged;
    Trials.List.OnClick = OnPingListClick;
    Trials.List.OnDrawItem = DrawTrial;
    Trials.List.GetItemHeight = TrialHeight;
    Trials.List.bDrawSelectionBorder = false;
    Trials.List.OnChange = SelectionChanged;
    Trials.List.OnDblClick = UseAction;
    Trials.List.OnPreDraw = UpdateTrialHover;
    Trials.ContextMenu.OnSelect = OnPingMenuSelect;
    HoveredTrialIndex = -1;
    class'BTStaticUtils'.static.ApplyCompactScrollBar(Trials.MyScrollBar, inController);
    UpdateButtons();
}

function ShowPanel(bool bShow)
{
    super.ShowPanel(bShow);
    bActive = bShow;
    if (!bShow) {
        Disconnect();
        return;
    }
    Client = class'BTClient_ClientReplication'.static.GetRep(PlayerOwner());
    if (Client == none) {
        Status.Caption = "Liandri Medal Challenges are unavailable.";
        return;
    }

    Client.OnBeginMedalTargetPage = ReceivePage;
    Client.OnAddMedalTargetRow = ReceiveTrial;
    Client.OnEndMedalTargetPage = FinishPage;
    Client.OnMedalTargetActionResult = FinishAction;
    SyncDifficulties();
    RequestPage(-1);
}

event Free()
{
    Disconnect();
    super.Free();
}

private function Disconnect()
{
    KillTimer();
    if (Client != none) {
        Client.OnBeginMedalTargetPage = none;
        Client.OnAddMedalTargetRow = none;
        Client.OnEndMedalTargetPage = none;
        Client.OnMedalTargetActionResult = none;
    }
    Client = none;
    QueryId = 0;
    ActionId = 0;
    bQueued = false;
}

private function SyncDifficulties()
{
    bUpdatingFilters = true;
    while (DifficultyCount < Client.MedalTargetDifficulties.Length) {
        DifficultyFilter.AddItem(Client.MedalTargetDifficulties[DifficultyCount].Label,,
            string(Client.MedalTargetDifficulties[DifficultyCount].ID));
        ++DifficultyCount;
    }
    bUpdatingFilters = false;
}

private function RequestPage(int desiredPage)
{
    if (!bActive || Client == none) {
        return;
    }
    PendingPage = desiredPage;
    bQueued = true;
    bScrollLoadFailed = false;
    Status.Caption = Eval(desiredPage < 0, "Finding medal targets...", "Loading more trials...");
    SetTimer(0.1, true);
    UpdateButtons();
}

private function PollRequest(GUIComponent sender)
{
    local float now;

    if (Client == none || Client.bDeleteMe) {
        Disconnect();
        Status.Caption = "Liandri Medal Challenges are unavailable.";
        UpdateButtons();
        return;
    }
    now = Client.Level.TimeSeconds;
    if (bQueued && now - LastRequest >= 0.4) {
        bQueued = false;
        QueryId = ++Client.MedalTargetRequestSerial;
        LastRequest = now;
        RequestDeadline = now + 12.0;
        Client.ServerRequestMedalTarget(
            QueryId,
            PendingPage,
            byte(MedalFilter.GetExtra()),
            byte(DifficultyFilter.GetExtra()),
            bPinnedOnly);
    } else if ((QueryId != 0 || ActionId != 0) && now >= RequestDeadline) {
        bScrollLoadFailed = true;
        QueryId = 0;
        ActionId = 0;
        Status.Caption = "The request timed out. Use Refresh to try again.";
        UpdateButtons();
    }
    if (QueryId == 0 && ActionId == 0 && !bQueued) {
        KillTimer();
    }
}

private function ReceivePage(int requestId, int pageIndex, int pages, int maps)
{
    if (requestId != QueryId || bQueued) {
        return;
    }
    Page = pageIndex;
    PageCount = pages;
    Total = maps;
    if (pageIndex == 0) {
        Rows.Length = 0;
        Trials.List.Clear();
    } else {
        Rows.Length = Trials.List.ItemCount;
    }
}

private function ReceiveTrial(int requestId, BTClient_ClientReplication.sMedalTargetRow row)
{
    local int index;

    if (requestId == QueryId && !bQueued) {
        index = Rows.Length;
        Rows.Length = index + 1;
        Rows[index] = row;
    }
}

private function FinishPage(int requestId)
{
    local int i, first;

    if (requestId != QueryId || bQueued) {
        return;
    }
    QueryId = 0;
    SyncDifficulties();
    first = Trials.List.ItemCount;
    for (i = first; i < Rows.Length; ++i) {
        Trials.List.Add(Rows[i].MapName);
    }
    if (first == 0 && Rows.Length > 0) {
        Trials.List.SetIndex(0);
    }
    UpdateListStatus();
    UpdateButtons();
}

private function UpdateListStatus()
{
    if (Rows.Length > 0) {
        Status.Caption = Rows.Length @ "of" @ Total @ "trials";
    } else if (bPinnedOnly) {
        Status.Caption = "No pinned trials match these filters.";
    } else {
        Status.Caption = "No medal targets match these filters.";
    }
}

private function FiltersChanged(GUIComponent sender)
{
    if (!bUpdatingFilters) {
        RequestPage(-1);
    }
}

private function SelectionChanged(GUIComponent sender)
{
    UpdateButtons();
}

private function UpdateButtons()
{
    local int selected;
    local bool bReady;

    selected = Trials.List.Index;
    bReady = Client != none && QueryId == 0 && ActionId == 0 && !bQueued;
    bReady = bReady && selected >= 0 && selected < Rows.Length;
    SetButtonEnabled(PinButton, bReady);
    SetButtonEnabled(PlayButton, bReady);
    if (bReady) {
        PinButton.Caption = Eval(Rows[selected].bPinned, "Unpin", "Pin Trial");
        PlayButton.Caption = Eval(Rows[selected].bHere || PlayerOwner().Level.NetMode == NM_Standalone, "Play", "Vote");
        PlayButton.StyleName = Eval(PlayButton.Caption == "Play", "BTSecondaryButton", "BTButton");
        PlayButton.Style = Controller.GetStyle(PlayButton.StyleName, PlayButton.FontScale);
    }
}

private function SetButtonEnabled(GUIButton button, bool enabled)
{
    if (enabled) {
        button.EnableMe();
    } else {
        button.DisableMe();
    }
}

private function bool CheckScrollPagination(Canvas C)
{
    if (bActive && Client != none && !bQueued && QueryId == 0 && ActionId == 0 && !bScrollLoadFailed
        && Page + 1 < PageCount && Trials.List.ItemsPerPage > 0
        && Trials.List.Top + Trials.List.ItemsPerPage >= Trials.List.ItemCount) {
        RequestPage(Page + 1);
    }
    return false;
}

private function bool TogglePinnedFilter(GUIComponent sender)
{
    bPinnedOnly = !bPinnedOnly;
    PinnedButton.Caption = Eval(bPinnedOnly, "Show All Trials", "Show Pinned");
    RequestPage(-1);
    return true;
}

private function bool RefreshTargets(GUIComponent sender)
{
    RequestPage(-1);
    return true;
}

private function bool UseAction(GUIComponent sender)
{
    local int selected;

    if (sender == Trials.List && Controller.ShiftPressed) {
        return true;
    }
    selected = Trials.List.Index;
    if (Client == none || QueryId != 0 || ActionId != 0 || bQueued || selected < 0 || selected >= Rows.Length) {
        return false;
    }
    if (sender == PinButton) {
        PendingAction = 1;
        PendingPinRow = selected;
    } else {
        PendingAction = 0;
    }
    ActionId = ++Client.MedalTargetRequestSerial;
    RequestDeadline = Client.Level.TimeSeconds + 8.0;
    Status.Caption = "Working...";
    SetTimer(0.1, true);
    UpdateButtons();
    Client.ServerMedalTargetAction(ActionId, Rows[selected].MapIndex, Rows[selected].MapName, PendingAction);
    return true;
}

private function FinishAction(int requestId, string message, bool bPinned)
{
    if (requestId != ActionId) {
        return;
    }
    ActionId = 0;
    if (message != "") {
        Status.Caption = message;
        UpdateButtons();
    } else if (PendingAction == 1) {
        if (QueryId == 0 && !bQueued && PendingPinRow < Rows.Length) {
            UpdatePinRow(PendingPinRow, bPinned);
            UpdateListStatus();
        }
        UpdateButtons();
    } else {
        Controller.CloseAll(false, true);
    }
}

private function UpdatePinRow(int index, bool bPinned)
{
    local int selected, top;

    Rows[index].bPinned = bPinned;
    if (!bPinnedOnly || bPinned) {
        return;
    }

    selected = Trials.List.Index;
    top = Trials.List.Top;
    Rows.Remove(index, 1);
    Trials.List.RemoveSilent(index);
    Total = Max(0, Total - 1);

    // Follow the same selected trial, or its nearest neighbor if it was removed.
    selected = Min(selected - int(index < selected), Rows.Length - 1);
    Trials.List.SetIndex(selected);
    Trials.List.SetTopItem(top - int(index < top));
}

private function float TrialHeight(Canvas C)
{
    return FClamp(Trials.ActualHeight()*0.0825, 39.0, 58.0);
}

private function bool UpdateTrialHover(Canvas C)
{
    local int hoveredItem;

    hoveredItem = -1;
    if (Trials.List.IsInClientBounds() && Trials.List.ItemsPerPage > 0) {
        hoveredItem = Trials.List.CalculateIndex(true);
    }
    if (hoveredItem != HoveredTrialIndex) {
        HoveredTrialIndex = hoveredItem;
        TrialHoverStartedAt = PlayerOwner().Level.TimeSeconds;
    }
    return false;
}

private function DrawTrial(Canvas C, int item, float x, float y, float w, float h, bool bSelected, bool bPending)
{
    local BTClient_ClientReplication.sMedalTargetRow row;
    local GUIFont menuFont;
    local Font oldFont, rowFont, detailFont;
    local Color oldColor;
    local byte oldStyle;
    local float targetX, textWidth, textHeight, upgrade, detailY, hoverAge, bracketStretch;
    local bool bHovered, bCurrent;
    local byte hoverAlpha;
    local Color medalColor;
    local string text, medalName, upgradeText;

    if (item < 0 || item >= Rows.Length) {
        return;
    }
    row = Rows[item];
    bHovered = (item == HoveredTrialIndex);
    bCurrent = bSelected || bPending || item == Trials.List.Index;
    hoverAge = PlayerOwner().Level.TimeSeconds - TrialHoverStartedAt;
    oldFont = C.Font;
    oldColor = C.DrawColor;
    oldStyle = C.Style;
    menuFont = Controller.GetMenuFont("UT2SmallFont");
    rowFont = menuFont.GetFont(Controller.ResX);
    detailFont = menuFont.GetFont(int(Controller.ResX*0.80));
    C.Font = rowFont;
    y += 2.0;
    h -= 2.0;
    detailY = Round(y + h*0.56);
    C.Style = 1;
    C.SetPos(x, y);
    C.DrawColor = #0x10253AFF;
    if (bCurrent) {
        C.DrawColor = #0x20465BFF;
    } else if ((item & 1) != 0) {
        C.DrawColor = #0x132D43FF;
    }
    C.Style = 5;
    C.DrawTile(Texture'BTScoreBoardBG', w, h, 0, 0, 256, 256);
    C.Style = 1;
    if (bHovered) {
        hoverAlpha = byte(100.0*class'BTStaticUtils'.static.GetSelectionHoverFade(hoverAge));
        class'BTStaticUtils'.static.DrawSelectionHoverFillAtAlpha(C, x, y, w, h, hoverAlpha);
    }

    targetX = x + w*0.72;
    medalName = class'BTStaticUtils'.static.GetRecordMedalName(row.TargetTier);
    medalColor = class'BTStaticUtils'.default.RecordMedalColors[row.TargetTier];
    C.DrawColor = #0xE8F2FCFF;
    C.SetPos(x + 12, y + h*0.14);
    text = row.MapName;
    if (row.bPinned) {
        text = "* " $ text;
    }
    C.DrawTextClipped(class'BTStaticUtils'.static.FitMessageText(C, text, w*0.54 - 20));
    C.Font = detailFont;
    C.DrawColor = #0xACC6D9FF;
    C.SetPos(x + 12, detailY);
    upgrade = row.PersonalTime - row.TargetTime;
    upgradeText = "-" $ class'BTClient_Interaction'.static.FormatTimeCompact(upgrade);
    text = upgradeText @ "to";
    C.TextSize(medalName, textWidth, textHeight);
    text = class'BTStaticUtils'.static.FitMessageText(C, text, w*0.54 - 25 - textWidth);
    C.TextSize(text, textWidth, textHeight);
    C.DrawTextClipped(Repl(text, upgradeText, $class'BTClient_Interaction'.default.TimeCheckColor $ upgradeText $ $C.DrawColor));
    C.DrawColor = medalColor;
    C.SetPos(x + 17 + textWidth, detailY);
    C.DrawTextClipped(medalName);

    if (row.MedalMask != 0) {
        class'BTStaticUtils'.static.DrawRecordMedals(
            C,
            row.MedalMask,
            x + w*0.54,
            y + h*0.20,
            w*0.17 - 4,
            h*0.60,
            class'HUD'.default.WhiteColor,
            0,
            true);
    }
    C.Font = rowFont;
    text = class'BTClient_Interaction'.static.FormatTimeCompact(row.PersonalTime);
    C.TextSize(text, textWidth, textHeight);
    C.DrawColor = class'BTStaticUtils'.default.PersonalBestColor;
    C.SetPos(FMax(targetX, x + w - textWidth - 12), y + h*0.14);
    C.DrawTextClipped(text);
    C.Font = detailFont;
    text = class'BTClient_Interaction'.static.FormatTimeCompact(row.TargetTime);
    C.TextSize(text, textWidth, textHeight);
    C.DrawColor = medalColor;
    C.SetPos(FMax(targetX, x + w - textWidth - 12), detailY);
    C.DrawTextClipped(text);

    if (bCurrent || bHovered) {
        bracketStretch = 0.0;
        if (bHovered) {
            bracketStretch = class'BTStaticUtils'.static.GetSelectionHoverStretch(hoverAge);
        }
        class'BTStaticUtils'.static.DrawSelectionSideBracketsAt(C, x, y, w, h, bracketStretch);
    }
    C.Font = oldFont;
    C.DrawColor = oldColor;
    C.Style = oldStyle;
}

#include classes/BTColorHashUtil.uci
#include classes/BTStringColorUtils.uci

private function OnPingMenuSelect(GUIContextMenu sender, int index)
{
    if (index == 0) {
        PingSelection(Trials.List);
    }
}

function string GetChatPing(GUIComponent target, int index)
{
    if (target != Trials.List || index < 0 || index >= Rows.Length) {
        return "";
    }
    return "[Medal Target]" @ Rows[index].MapName @ "-" @ class'BTStaticUtils'.static.GetRecordMedalName(Rows[index].TargetTier)
        @ class'BTClient_Interaction'.static.FormatTimeCompact(Rows[index].TargetTime)
        @ "(Personal Best" @ class'BTClient_Interaction'.static.FormatTimeCompact(Rows[index].PersonalTime) $ ")";
}

defaultproperties
{
    OnTimer=PollRequest
    OnPreDraw=CheckScrollPagination
    bAcceptsInput=true
    bTabStop=true

    Begin Object Class=BTGUI_SectionPanel Name=oTargetFrame
        bFitBody=true
        Caption="LIANDRI MEDAL CHALLENGES"
        WinLeft=0.00
        WinTop=0.01
        WinWidth=1.00
        WinHeight=0.983
        bBoundToParent=true
        bScaleToParent=true
    End Object
    Frame=oTargetFrame

    Begin Object Class=BTGUI_ComboBox Name=oMedalFilter
        WinLeft=0.015
        WinTop=0.068
        WinWidth=0.26
        WinHeight=0.045
        bBoundToParent=true
        bScaleToParent=true
    End Object
    MedalFilter=oMedalFilter

    Begin Object Class=BTGUI_ComboBox Name=oDifficultyFilter
        WinLeft=0.288
        WinTop=0.068
        WinWidth=0.29
        WinHeight=0.045
        bBoundToParent=true
        bScaleToParent=true
    End Object
    DifficultyFilter=oDifficultyFilter

    Begin Object Class=BTGUI_Button Name=oPinnedButton
        Caption="Show Pinned"
        StyleName="BTButton"
        WinLeft=0.59
        WinTop=0.068
        WinWidth=0.22
        WinHeight=0.045
        bBoundToParent=true
        bScaleToParent=true
        OnClick=TogglePinnedFilter
    End Object
    PinnedButton=oPinnedButton

    Begin Object Class=BTGUI_Button Name=oRefreshButton
        Caption="Refresh"
        StyleName="BTButton"
        WinLeft=0.82
        WinTop=0.068
        WinWidth=0.15
        WinHeight=0.045
        bBoundToParent=true
        bScaleToParent=true
        OnClick=RefreshTargets
    End Object
    RefreshButton=oRefreshButton

    Begin Object Class=BTGUI_ContextMenu Name=oPingMenu
        ContextItems(0)="Ping in Chat"
        StyleName="BTContextMenu"
        SelectionStyleName="BTContextSelection"
    End Object

    Begin Object Class=GUIListBox Name=oTargetTrials
        ContextMenu=oPingMenu
        StyleName="NoBackground"
        SelectedStyleName="BTListSelection"
        bVisibleWhenEmpty=true
        WinLeft=0.015
        WinTop=0.13
        WinWidth=0.955
        WinHeight=0.74
        bBoundToParent=true
        bScaleToParent=true
    End Object
    Trials=oTargetTrials

    Begin Object Class=GUILabel Name=oTargetStatus
        Caption="Finding medal targets..."
        TextAlign=TXTA_Left
        TextFont="UT2SmallFont"
        TextColor=(R=181,G=204,B=221,A=255)
        WinLeft=0.021
        WinTop=0.88
        WinWidth=0.94
        WinHeight=0.043
        bBoundToParent=true
        bScaleToParent=true
    End Object
    Status=oTargetStatus

    Begin Object Class=BTGUI_Button Name=oTargetPin
        Caption="Pin Trial"
        StyleName="BTButton"
        WinLeft=0.686
        WinTop=0.88
        WinWidth=0.15
        WinHeight=0.047
        bBoundToParent=true
        bScaleToParent=true
        OnClick=UseAction
    End Object
    PinButton=oTargetPin

    Begin Object Class=BTGUI_Button Name=oTargetPlay
        Caption="Play"
        StyleName="BTButton"
        WinLeft=0.846
        WinTop=0.88
        WinWidth=0.124
        WinHeight=0.047
        bBoundToParent=true
        bScaleToParent=true
        OnClick=UseAction
    End Object
    PlayButton=oTargetPlay
}
