// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_CheckpointHistory extends BTGUI_ScoreboardBase;

var private automated BTGUI_SectionPanel WindowBackground;
var private automated GUIListBox Checkpoints;
var private automated GUILabel PracticeNotice, StatusLabel;
var private automated GUIButton RestoreButton, ClearButton;
var private automated BTGUI_OutlineActionIcon RestoreActionIcon, ClearActionIcon;

var private BTClient_ClientReplication Client;
var private int HistoryRequestId, ActionRequestId, HistoryRetries;
var private bool bSavedCheckpoint, bRetryHistory;

event Free()
{
    Client = none;
    super.Free();
}

function InitComponent(GUIController myController, GUIComponent myOwner)
{
    super.InitComponent(myController, myOwner);
    if (Checkpoints.List != none) {
        Checkpoints.List.Style = myController.GetStyle("BTMultiColumnList", Checkpoints.FontScale);
        Checkpoints.List.SelectedStyle = myController.GetStyle("BTListSelection", Checkpoints.FontScale);
        Checkpoints.List.OnDblClick = RestoreSelectedCheckpoint;
        class'BTStaticUtils'.static.ApplyCompactScrollBar(Checkpoints.MyScrollBar, myController);
    }
}

function bool SystemMenuPreDraw(Canvas C)
{
    BackgroundColor = class'Canvas'.static.MakeColor(7, 26, 42, 245);
    BTGUI_WindowHeader(t_WindowTitle).PositionCloseButton();
    return true;
}

private function SetPositionIfChanged(GUIComponent component, float x, float y, float width, float height)
{
    if (Abs(component.ActualLeft() - x) > 0.5 || Abs(component.ActualTop() - y) > 0.5
        || Abs(component.ActualWidth() - width) > 0.5 || Abs(component.ActualHeight() - height) > 0.5) {
        component.SetPosition(x, y, width, height, true);
    }
}

private function bool LayoutDialog(Canvas C)
{
    local float x, y, width, contentTop, contentBottom;
    local float statusHeight, buttonHeight, buttonWidth, buttonTop, statusTop;

    x = WindowBackground.ActualLeft() + 6.0;
    width = FMax(0.0, WindowBackground.ActualWidth() - 12.0);
    contentTop = t_WindowTitle.ActualTop() + t_WindowTitle.ActualHeight() + 6.0;
    contentBottom = WindowBackground.ActualTop() + WindowBackground.ActualHeight() - 6.0;
    buttonHeight = RestoreButton.ActualHeight();
    statusHeight = StatusLabel.ActualHeight();
    buttonTop = contentBottom - buttonHeight;
    statusTop = buttonTop - 6.0 - statusHeight;

    if (PracticeNotice.bVisible) {
        y = contentTop;
        SetPositionIfChanged(PracticeNotice, x, y, width, PracticeNotice.ActualHeight());
        contentTop = y + PracticeNotice.ActualHeight() + 6.0;
    }
    SetPositionIfChanged(Checkpoints, x, contentTop, width,
        FMax(0.0, statusTop - 6.0 - contentTop));
    SetPositionIfChanged(StatusLabel, x, statusTop, width, statusHeight);
    buttonWidth = FMax(0.0, (width - 6.0)*0.5);
    SetPositionIfChanged(ClearButton, x, buttonTop, buttonWidth, buttonHeight);
    SetPositionIfChanged(RestoreButton, x + buttonWidth + 6.0, buttonTop, buttonWidth, buttonHeight);
    return false;
}

event Opened(GUIComponent sender)
{
    super.Opened(sender);
    RestoreButton.DisableMe();
    ClearButton.DisableMe();
    PracticeNotice.SetVisibility(false);
    if (Checkpoints.List == none) {
        StatusLabel.Caption = "Could not initialize the checkpoint list.";
        return;
    }

    Checkpoints.List.Clear();
    bSavedCheckpoint = false;
    Client = class'BTClient_ClientReplication'.static.GetRep(PlayerOwner());
    if (Client == none) {
        StatusLabel.Caption = "Checkpoint history is unavailable.";
        return;
    }

    Client.CheckpointHistoryView = self;
    Client.OnCheckpointHistoryEntry = ReceiveCheckpoint;
    Client.OnCheckpointHistoryComplete = FinishHistory;
    Client.OnCheckpointActionResult = FinishAction;
    HistoryRetries = 0;
    RequestHistory();
}

private function RequestHistory()
{
    HistoryRequestId = ++Client.CheckpointHistoryRequestSerial;
    StatusLabel.Caption = "Loading checkpoint history...";
    SetTimer(5.0, false);
    Client.ServerRequestCheckpointHistory(HistoryRequestId);
}

event Closed(GUIComponent sender, bool bCancelled)
{
    KillTimer();
    HistoryRequestId = 0;
    ActionRequestId = 0;
    bRetryHistory = false;
    if (Client != none && Client.CheckpointHistoryView == self) {
        Client.CheckpointHistoryView = none;
        Client.OnCheckpointHistoryEntry = none;
        Client.OnCheckpointHistoryComplete = none;
        Client.OnCheckpointActionResult = none;
    }
    Client = none;
    super.Closed(sender, bCancelled);
}

private function ReceiveCheckpoint(int requestId, int snapshotId, float elapsed, bool bCurrent, string label)
{
    local string caption;

    if (HistoryRequestId == 0 || requestId != HistoryRequestId) {
        return;
    }

    if (snapshotId == 0) {
        bSavedCheckpoint = true;
    }
    caption = class'BTClient_Interaction'.static.FormatTimeCompact(elapsed) @ label;
    if (bCurrent) {
        Checkpoints.List.Add(caption @ "(Current)");
    } else {
        Checkpoints.List.Add(caption,, string(snapshotId));
    }
}

private function FinishHistory(int requestId, string errorText, bool bRetry)
{
    if (HistoryRequestId == 0 || requestId != HistoryRequestId) {
        return;
    }

    KillTimer();
    HistoryRequestId = 0;
    if (bRetry && HistoryRetries < 2) {
        ++HistoryRetries;
        bRetryHistory = true;
        SetTimer(0.6, false);
        return;
    }
    if (bRetry) {
        errorText = "Checkpoint history is temporarily unavailable. Reopen the menu to try again.";
    }
    if (errorText != "") {
        Checkpoints.List.Clear();
        StatusLabel.Caption = errorText;
    } else if (Checkpoints.ItemCount() == 0) {
        StatusLabel.Caption = "No checkpoints available here.";
    } else {
        if (bSavedCheckpoint) {
            StatusLabel.Caption = "Restore your saved checkpoint.";
        } else {
            StatusLabel.Caption = "Select an earlier checkpoint to restore.";
            PracticeNotice.SetVisibility(Checkpoints.ItemCount() > 1);
        }
        Checkpoints.List.SetIndex(0);
    }
    SelectionChanged(Checkpoints);
}

private function SelectionChanged(GUIComponent sender)
{
    local bool bCanAct;

    bCanAct = Client != none && HistoryRequestId == 0 && ActionRequestId == 0
        && Checkpoints.List != none && Checkpoints.ItemCount() > 0;
    if (bCanAct) {
        ClearButton.EnableMe();
    } else {
        ClearButton.DisableMe();
    }

    if (bCanAct && Checkpoints.List.GetExtra() != "") {
        RestoreButton.EnableMe();
    } else {
        RestoreButton.DisableMe();
    }
}

private function bool RestoreSelectedCheckpoint(GUIComponent sender)
{
    local string snapshotId;

    snapshotId = Checkpoints.List.GetExtra();
    if (snapshotId == "" || !BeginAction("Restoring checkpoint...")) {
        return false;
    }

    Client.ServerRestoreCheckpointHistory(ActionRequestId, int(snapshotId));
    return true;
}

private function bool ClearCheckpoint(GUIComponent sender)
{
    if (!BeginAction("Clearing checkpoint...")) {
        return false;
    }

    Client.ServerClearCheckpoint(ActionRequestId);
    return true;
}

private function bool BeginAction(string status)
{
    if (Client == none || HistoryRequestId != 0 || ActionRequestId != 0 || Checkpoints.ItemCount() == 0) {
        return false;
    }

    ActionRequestId = ++Client.CheckpointHistoryRequestSerial;
    StatusLabel.Caption = status;
    SelectionChanged(Checkpoints);
    SetTimer(5.0, false);
    return true;
}

private function FinishAction(int requestId, string errorText)
{
    if (ActionRequestId == 0 || requestId != ActionRequestId) {
        return;
    }

    KillTimer();
    ActionRequestId = 0;
    if (errorText != "") {
        StatusLabel.Caption = errorText;
    } else {
        Controller.CloseAll(false, true);
        return;
    }
    SelectionChanged(Checkpoints);
}

private function RequestTimedOut(GUIComponent sender)
{
    if (bRetryHistory && Client != none) {
        bRetryHistory = false;
        RequestHistory();
        return;
    }

    if (HistoryRequestId != 0) {
        Checkpoints.List.Clear();
        StatusLabel.Caption = "Checkpoint history request timed out. Reopen the menu to try again.";
    } else if (ActionRequestId != 0) {
        StatusLabel.Caption = "The server did not confirm the checkpoint action.";
    }
    HistoryRequestId = 0;
    ActionRequestId = 0;
    SelectionChanged(Checkpoints);
}

defaultproperties
{
    WindowName="BestTimes Checkpoints"
    WinLeft=0.25
    WinTop=0.25
    WinWidth=0.50
    WinHeight=0.50
    MinPageWidth=0.44
    MinPageHeight=0.42
    Background=Texture'BTScoreBoardBG'
    BackgroundRStyle=MSTY_Normal
    BackgroundColor=(R=7,G=26,B=42,A=245)
    bMoveAllowed=false
    bResizeWidthAllowed=false
    bResizeHeightAllowed=false
    bRenderWorld=true
    bPauseIfPossible=false
    bPersistent=false
    bAllowedAsLast=true
    bCaptureInput=true
    OnPreDraw=LayoutDialog
    OnTimer=RequestTimedOut

    Begin Object Class=BTGUI_SectionPanel Name=oWindowBackground
        WinLeft=0.0
        WinTop=0.0
        WinWidth=1.0
        WinHeight=1.0
        bBoundToParent=true
        bScaleToParent=true
        bUseGradient=true
        bDrawBody=true
        bDrawBorder=false
        BodyTint=(R=16,G=42,B=61,A=124)
        GradientTint=(R=16,G=42,B=61,A=124)
        HeaderHeight=0
        RenderWeight=0.05
    End Object
    WindowBackground=oWindowBackground

    Begin Object Class=GUILabel Name=oPracticeNotice
        Caption="Restoring an earlier checkpoint switches this run to practice."
        TextAlign=TXTA_Left
        TextFont="UT2SmallFont"
        TextColor=(R=218,G=231,B=244,A=255)
        FontScale=FNS_Small
        WinLeft=0.045
        WinTop=0.13
        WinWidth=0.91
        WinHeight=0.09
        bScaleToParent=true
        bBoundToParent=true
    End Object
    PracticeNotice=oPracticeNotice

    Begin Object Class=GUIListBox Name=oCheckpoints
        StyleName="BTMultiColumnList"
        SelectedStyleName="BTListSelection"
        FontScale=FNS_Small
        bVisibleWhenEmpty=true
        bScaleToParent=true
        bBoundToParent=true
        WinLeft=0.045
        WinTop=0.25
        WinWidth=0.91
        WinHeight=0.49
        TabOrder=0
        OnChange=SelectionChanged
    End Object
    Checkpoints=oCheckpoints

    Begin Object Class=GUILabel Name=oStatusLabel
        Caption=""
        TextAlign=TXTA_Left
        TextFont="UT2SmallFont"
        TextColor=(R=181,G=204,B=221,A=255)
        FontScale=FNS_Small
        WinLeft=0.045
        WinTop=0.74
        WinWidth=0.91
        WinHeight=0.08
        bScaleToParent=true
        bBoundToParent=true
    End Object
    StatusLabel=oStatusLabel

    Begin Object Class=GUIButton Name=oRestoreButton
        Caption="Restore Checkpoint"
        StyleName="BTPrimaryButton"
        FontScale=FNS_Small
        bAutoShrink=false
        bScaleToParent=true
        bBoundToParent=true
        WinLeft=0.51
        WinTop=0.83
        WinWidth=0.445
        WinHeight=0.10
        TabOrder=1
        OnClick=RestoreSelectedCheckpoint
    End Object
    RestoreButton=oRestoreButton

    Begin Object Class=GUIButton Name=oClearButton
        Caption="Clear Checkpoint"
        StyleName="BTButton"
        FontScale=FNS_Small
        bAutoShrink=false
        bScaleToParent=true
        bBoundToParent=true
        WinLeft=0.045
        WinTop=0.83
        WinWidth=0.445
        WinHeight=0.10
        TabOrder=2
        OnClick=ClearCheckpoint
    End Object
    ClearButton=oClearButton

    Begin Object Class=BTGUI_OutlineActionIcon Name=oRestoreActionIcon
        ActionIcon=OAI_RestoreCheckpoint
        TargetButton=oRestoreButton
    End Object
    RestoreActionIcon=oRestoreActionIcon

    Begin Object Class=BTGUI_OutlineActionIcon Name=oClearActionIcon
        ActionIcon=OAI_ClearCheckpoint
        TargetButton=oClearButton
    End Object
    ClearActionIcon=oClearActionIcon
}
