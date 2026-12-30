// Copyright 2018-2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_LevelSelectionPanel extends BTGUI_TabBase
    dependson(BTClient_ClientReplication);

var private automated BTGUI_SectionPanel ListBackground, DetailsBackground;
var private automated BTGUI_LevelItemsListBox LevelsListBox;
var private automated GUILabel CountLabel, EmptyLabel;
var private automated GUIEditBox SearchBox;
var private automated BTGUI_ComboBox StatusFilter;
var private automated GUIImage DetailsCanvas;
var private automated BTGUI_OutlineActionIcon PlayActionIcon, ResumeActionIcon, RecordsActionIcon, HubActionIcon, ResetActionIcon, SetCheckpointActionIcon;
var private automated GUIButton ResetButton, PlayButton, ResumeButton, RecordsButton, HubButton, RespawnButton, SetCheckpointButton;
var private automated BTGUI_PersonalGhostToggle GhostToggle;

var private array<BTClient_ClientReplication.sLevelMenuEntry> Levels, IncomingLevels;
var private BTClient_ClientReplication CRI;
var private BTLevelTeleporter PreviewCamera;
var private vector PreviewLocation;
var private int SelectedLevel, CurrentMapIndex, HoveredLevelItem;
var private bool bBrowsing, bLoading, bLoadFailed, bInTrial, bSpectating;
var private bool bDrawingEntrancePreview;
var private int PendingLoadId, PendingSelectionId;
var private float LoadDeadline, NextLoadAttempt, SelectionDeadline, LevelHoverStartedAt;
var private string SelectionStatus;

event InitComponent(GUIController controller, GUIComponent owner)
{
    local GUIVertImageList list;

    super.InitComponent(controller, owner);

    PlayActionIcon.TargetButton = PlayButton;
    ResumeActionIcon.TargetButton = ResumeButton;
    RecordsActionIcon.TargetButton = RecordsButton;
    HubActionIcon.TargetButton = HubButton;
    ResetActionIcon.TargetButton = RespawnButton;
    SetCheckpointActionIcon.TargetButton = SetCheckpointButton;

    class'BTStaticUtils'.static.ApplyCompactScrollBar(LevelsListBox.MyScrollBar, controller);
    list = LevelsListBox.List;
    list.OnDrawItem = InternalOnDrawLevel;
    list.OnChange = InternalOnLevelChanged;
    list.OnDblClick = InternalOnLevelDoubleClick;
    list.OnKeyEvent = InternalOnLevelKeyEvent;
    list.bDrawSelectionBorder = false;
    HoveredLevelItem = -1;

    StatusFilter.AddItem("All Levels");
    StatusFilter.AddItem("Available");
    StatusFilter.AddItem("Completed");
    StatusFilter.AddItem("Locked");
    StatusFilter.SetText("All Levels");
    StatusFilter.OnChange = InternalOnFilterChanged;
    SearchBox.OnChange = InternalOnFilterChanged;
    ListBackground.WinWidth = TrialTabListWidth;
    DetailsBackground.WinLeft = TrialTabDetailsLeft;
    DetailsBackground.WinWidth = 1.0 - TrialTabDetailsLeft;
    if (BTGUI_LevelMenu(owner) != none) {
        ListBackground.WinTop = 0.0;
        ListBackground.WinHeight = 1.0;
        DetailsBackground.WinTop = 0.0;
        DetailsBackground.WinHeight = 1.0;
    } else {
        ListBackground.WinTop = TrialTabFrameTop;
        ListBackground.WinHeight = TrialTabFrameBottom - TrialTabFrameTop;
        DetailsBackground.WinTop = ListBackground.WinTop;
        DetailsBackground.WinHeight = ListBackground.WinHeight;
    }
}

function bool InternalOnPreDrawLayout(Canvas C)
{
    local float inset, gap, controlHeight, footerHeight, x, y, width, footerTop, gridTop, gridHeight;
    local float sectionBottom, detailsBottom, filterWidth, resetWidth, detailsTop, actionsTop;
    local int columns, rows;

    inset = FClamp(ActualWidth() * 0.012, 8, 16);
    gap = FClamp(inset * 0.75, 6, 12);
    controlHeight = FClamp(C.SizeY * 0.038, 26, 40);
    footerHeight = FClamp(ActualHeight() * 0.038, 26, 40);

    x = DetailsBackground.ActualLeft() + inset;
    width = DetailsBackground.ActualWidth() - inset * 2;
    if (width > 0.0) {
        detailsTop = DetailsBackground.ActualTop() + DetailsBackground.HeaderHeight + inset;
        detailsBottom = DetailsBackground.ActualTop() + DetailsBackground.ActualHeight() - inset;
        actionsTop = LayoutActions(x, detailsBottom, width, footerHeight, gap);
        DetailsCanvas.SetPosition(x, detailsTop, width, FMax(0, actionsTop - gap - detailsTop), true);
    }

    x = ListBackground.ActualLeft() + inset;
    y = ListBackground.ActualTop() + ListBackground.HeaderHeight + inset;
    width = ListBackground.ActualWidth() - inset * 2;
    sectionBottom = ListBackground.ActualTop() + ListBackground.ActualHeight() - inset;
    footerTop = sectionBottom - footerHeight;
    gridTop = y + controlHeight + gap;
    gridHeight = footerTop - gap - gridTop;
    if (width < 180 || gridHeight < 44) {
        return false;
    }

    filterWidth = FClamp(width * 0.39, 92, 190);
    SearchBox.SetPosition(x, y, width - gap - filterWidth, controlHeight, true);
    StatusFilter.SetPosition(x + width - filterWidth, y, filterWidth, controlHeight, true);

    columns = 1;
    if (width >= 420) {
        columns = 2;
    }
    rows = Max(1, int(gridHeight / FClamp(C.SizeY * 0.083, 54, 90) + 0.5));
    LevelsListBox.SetGridSize(columns, rows);
    LevelsListBox.SetPosition(x - LevelsListBox.HorzBorder * 0.5, gridTop - LevelsListBox.VertBorder * 0.5,
        width + LevelsListBox.HorzBorder, gridHeight + LevelsListBox.VertBorder, true);

    if (ResetButton.bVisible) {
        resetWidth = FClamp(width * 0.22, 64, 112);
        ResetButton.SetPosition(x + width - resetWidth, footerTop, resetWidth, footerHeight, true);
        resetWidth += gap;
    }
    CountLabel.SetPosition(ListBackground.ActualLeft() + ActualWidth()*0.015,
        ListBackground.ActualTop() + ListBackground.ActualHeight() - ActualHeight()*0.05,
        width - resetWidth, ActualHeight()*0.045, true);
    EmptyLabel.SetPosition(x, gridTop + (gridHeight - controlHeight) * 0.5, width, controlHeight, true);
    UpdateHoveredLevelItem();

    return false;
}

private function UpdateHoveredLevelItem()
{
    local GUIVertImageList list;
    local int hoverPosition, hoveredItem;

    list = LevelsListBox.List;
    hoveredItem = -1;
    if (list.IsInClientBounds() && list.ItemsPerPage > 0) {
        hoverPosition = list.CalculateIndex(true);
        if (hoverPosition >= 0 && hoverPosition < list.Elements.Length) {
            hoveredItem = list.Elements[hoverPosition].Item;
        }
    }
    if (hoveredItem != HoveredLevelItem) {
        HoveredLevelItem = hoveredItem;
        LevelHoverStartedAt = PlayerOwner().Level.TimeSeconds;
    }
}

private function float LayoutActions(float X, float bottom, float width, float height, float gap)
{
    local GUIButton actions[3];
    local int i, count;
    local float top, primaryWidth, buttonWidth, ghostWidth;
    local GUIButton primaryAction;

    top = bottom;
    if (RespawnButton.bVisible && SetCheckpointButton.bVisible) {
        top -= height;
        ghostWidth = 0.0;
        if (GhostToggle.bVisible) {
            ghostWidth = FMin(GhostToggle.GetPreferredWidth(height), width*0.25);
        }
        primaryWidth = width - gap;
        if (ghostWidth > 0.0) {
            primaryWidth -= ghostWidth + gap;
        }
        primaryWidth *= 0.5;
        RespawnButton.SetPosition(X, top, primaryWidth, height, true);
        SetCheckpointButton.SetPosition(X + primaryWidth + gap, top, primaryWidth, height, true);
        if (ghostWidth > 0.0) {
            GhostToggle.SetPosition(X + width - ghostWidth, top, ghostWidth, height, true);
        }
    } else if (PlayButton.bVisible || RespawnButton.bVisible) {
        primaryAction = RespawnButton;
        if (PlayButton.bVisible) {
            primaryAction = PlayButton;
        }
        top -= height;
        primaryWidth = width;
        if (GhostToggle.bVisible) {
            ghostWidth = FMin(GhostToggle.GetPreferredWidth(height), width*0.5);
            primaryWidth -= ghostWidth + gap;
            GhostToggle.SetPosition(X + primaryWidth + gap, top, ghostWidth, height, true);
        }
        primaryAction.SetPosition(X, top, primaryWidth, height, true);
    }

    if (ResumeButton.bVisible) {
        actions[count++] = ResumeButton;
    }
    if (RecordsButton.bVisible) {
        actions[count++] = RecordsButton;
    }
    if (HubButton.bVisible) {
        actions[count++] = HubButton;
    }
    if (count == 3 && width < 340.0) {
        top -= height + gap;
        ResumeButton.SetPosition(X, top, width, height, true);
        actions[0] = RecordsButton;
        actions[1] = HubButton;
        count = 2;
    }
    if (count > 0) {
        if (top != bottom) {
            top -= gap;
        }
        top -= height;
        buttonWidth = (width - gap*(count - 1)) / count;
        for (i = 0; i < count; ++i) {
            actions[i].SetPosition(X + i*(buttonWidth + gap), top, buttonWidth, height, true);
        }
    }

    return top;
}

event Opened(GUIComponent sender)
{
    super.Opened(sender);
    if (bVisible) {
        StartBrowsing();
    }
}

event SetVisibility(bool bIsVisible)
{
    super.SetVisibility(bIsVisible);
    if (bIsVisible) {
        StartBrowsing();
    } else {
        StopBrowsing();
    }
}

private function StartBrowsing()
{
    if (bBrowsing || Controller == none || PageOwner == none || Controller.ActivePage != PageOwner) {
        return;
    }

    bBrowsing = true;
    StartLoading();
    SetTimer(0.25, true);
}

event Closed(GUIComponent sender, bool bCancelled)
{
    StopBrowsing();
    Levels.Length = 0;
    SelectedLevel = -1;
    CurrentMapIndex = -1;
    RebuildLevelsList();
    super.Closed(sender, bCancelled);
}

event Free()
{
    StopBrowsing();
    super.Free();
}

function LevelChanged()
{
    StopBrowsing();
    super.LevelChanged();
}

private function StopBrowsing()
{
    if (!bBrowsing) {
        return;
    }

    bBrowsing = false;
    bLoading = false;
    bLoadFailed = false;
    KillTimer();
    if (CRI != none && CRI.LevelMenuView == self) {
        CRI.OnLevelMenuReady = none;
        CRI.OnLevelSelectionResult = none;
        CRI.LevelMenuView = none;
    }
    CRI = none;
    PreviewCamera = none;
    SelectionStatus = "";
    bInTrial = false;
    bSpectating = false;
    PendingLoadId = 0;
    PendingSelectionId = 0;
    IncomingLevels.Length = 0;
}

private function StartLoading()
{
    local PlayerController player;

    bLoading = true;
    bLoadFailed = false;
    PendingLoadId = 0;
    NextLoadAttempt = 0;
    IncomingLevels.Length = 0;
    player = PlayerOwner();
    if (player == none) {
        FinishLoading(false);
        return;
    }

    LoadDeadline = player.Level.TimeSeconds + 8.0;
    UpdateListStatus();
    UpdateActions();
    RequestLevelsWhenReady();
}

private function RequestLevelsWhenReady()
{
    local PlayerController player;

    player = PlayerOwner();
    if (player == none || player.PlayerReplicationInfo == none) {
        return;
    }
    if (CRI == none) {
        CRI = class'BTClient_ClientReplication'.static.GetRep(player);
    }
    if (CRI == none || CRI.MRI == none || CRI.PlayerId <= 0) {
        return;
    }

    CRI.OnLevelMenuReady = InternalOnLevelsReady;
    CRI.OnLevelSelectionResult = InternalOnSelectionResult;
    CRI.LevelMenuView = self;
    if (CRI.CachedLevelMenuEntries.Length > 0) {
        ApplyCachedLevels();
        RebuildLevelsList();
    }
    PendingLoadId = ++CRI.LevelMenuRequestSerial;
    CRI.ServerRequestLevelMenu(PendingLoadId);
}

function InternalOnTimer(GUIComponent sender)
{
    local PlayerController player;
    local float now;

    player = PlayerOwner();
    if (player == none || !bVisible || Controller.ActivePage != PageOwner) {
        return;
    }

    now = player.Level.TimeSeconds;
    if (CRI != none && CRI.LevelMenuView != self && !bLoadFailed && (!bLoading || PendingLoadId != 0)) {
        PendingSelectionId = 0;
        SelectionStatus = "";
        StartLoading();
    }
    if (bLoading) {
        if (now >= LoadDeadline) {
            FinishLoading(false);
        } else if (PendingLoadId == 0 && now >= NextLoadAttempt) {
            RequestLevelsWhenReady();
        }
    }

    if (PendingSelectionId != 0 && now >= SelectionDeadline) {
        InternalOnSelectionResult(PendingSelectionId, "The server did not respond. Try again.");
    }

    RefreshCurrentLevel();
    RefreshLevelRecordData();
    RefreshPreviewCamera();
    UpdateActions();
}

private function InsertLevelEntry(BTClient_ClientReplication.sLevelMenuEntry entry)
{
    local int i;

    entry.Title = class'BTStaticUtils'.static.FormatTrialLevelTitle(entry.Title);
    entry.Prerequisite = class'BTStaticUtils'.static.FormatTrialLevelTitle(entry.Prerequisite);
    for (i = 0; i < IncomingLevels.Length; ++i) {
        if (IncomingLevels[i].MapIndex == entry.MapIndex) {
            return;
        }
        if (StrCmp(Locs(entry.Title), Locs(IncomingLevels[i].Title)) < 0) {
            IncomingLevels.Insert(i, 1);
            break;
        }
    }
    IncomingLevels[i] = entry;
}

private function InternalOnLevelsReady(int requestId, bool bReceived)
{
    if (!bLoading || requestId != PendingLoadId) {
        return;
    }

    if (!bReceived) {
        PendingLoadId = 0;
        IncomingLevels.Length = 0;
        NextLoadAttempt = PlayerOwner().Level.TimeSeconds + 0.5;
        return;
    }

    FinishLoading(true);
}

private function ApplyCachedLevels()
{
    local int i, selectedMapIndex;

    selectedMapIndex = -1;
    if (SelectedLevel >= 0 && SelectedLevel < Levels.Length) {
        selectedMapIndex = Levels[SelectedLevel].MapIndex;
    }

    IncomingLevels.Length = 0;
    for (i = 0; i < CRI.CachedLevelMenuEntries.Length; ++i) {
        InsertLevelEntry(CRI.CachedLevelMenuEntries[i]);
    }
    Levels = IncomingLevels;
    SelectedLevel = -1;
    for (i = 0; i < Levels.Length; ++i) {
        if (Levels[i].MapIndex == selectedMapIndex) {
            SelectedLevel = i;
            break;
        }
    }
    IncomingLevels.Length = 0;
    RefreshCurrentLevel();
    RefreshLevelRecordData();
}

private function RefreshLevelRecordData()
{
    local BTClient_LevelReplication levelRep;
    local int i;

    if (CRI == none || CRI.MRI == none) {
        return;
    }

    for (levelRep = CRI.MRI.BaseLevel; levelRep != none; levelRep = levelRep.NextLevel) {
        for (i = 0; i < Levels.Length; ++i) {
            if (Levels[i].MapIndex == levelRep.MapIndex) {
                Levels[i].RecordCount = levelRep.NumRecords;
                Levels[i].TopTime = levelRep.TopTime;
                Levels[i].TopHolders = levelRep.TopRanks;
                if (CRI.PersonalLevelRecords.MapIndex == levelRep.MapIndex) {
                    Levels[i].PersonalRank = CRI.PersonalLevelRecords.PersonalBest.Rank;
                    Levels[i].PersonalTime = CRI.PersonalLevelRecords.PersonalBest.RecordTime;
                }
                break;
            }
        }
    }
}

private function FinishLoading(bool bReceived)
{
    PendingLoadId = 0;
    bLoading = false;
    bLoadFailed = !bReceived;
    if (bReceived) {
        ApplyCachedLevels();
    }
    RefreshCurrentLevel();
    RebuildLevelsList();
}

private function RefreshCurrentLevel()
{
    local BTClient_LevelReplication activeLevel;

    CurrentMapIndex = -1;
    bInTrial = false;
    if (CRI == none || CRI.MRI == none) {
        return;
    }

    activeLevel = CRI.MRI.MapLevel;
    if (CRI.PlayingLevel != none) {
        activeLevel = CRI.PlayingLevel;
        bInTrial = CRI.MRI.MapLevel == none;
    }
    if (activeLevel != none) {
        CurrentMapIndex = activeLevel.MapIndex;
    }
}

private function RebuildLevelsList()
{
    local GUIVertImageList list;
    local int i, selectedRow, currentRow, firstAvailable, firstUnfinished, completedCount;
    local bool bNotify;
    local string search, filter;

    list = LevelsListBox.List;
    bNotify = list.bNotify;
    list.bNotify = false;
    list.Clear();
    search = Locs(SearchBox.GetText());
    filter = StatusFilter.GetText();
    selectedRow = -1;
    currentRow = -1;
    firstAvailable = -1;
    firstUnfinished = -1;

    for (i = 0; i < Levels.Length; ++i) {
        if (Levels[i].PersonalRank > 0) {
            ++completedCount;
        }
        if (!MatchesFilter(Levels[i], search, filter)) {
            continue;
        }

        if (i == SelectedLevel) {
            selectedRow = list.ItemCount;
        }
        if (Levels[i].MapIndex == CurrentMapIndex) {
            currentRow = list.ItemCount;
        }
        if (Levels[i].bCanEnter && !Levels[i].bLocked) {
            if (firstAvailable == -1) {
                firstAvailable = list.ItemCount;
            }
            if (firstUnfinished == -1 && Levels[i].PersonalRank == 0) {
                firstUnfinished = list.ItemCount;
            }
        }
        list.Add(Texture'AchievementCategoryMapChallenges', i);
    }

    if (list.ItemCount > 0) {
        if (selectedRow != -1) {
            list.SetIndex(selectedRow);
        } else if (currentRow != -1) {
            list.SetIndex(currentRow);
        } else if (firstUnfinished != -1) {
            list.SetIndex(firstUnfinished);
        } else {
            list.SetIndex(Max(0, firstAvailable));
        }
    }
    list.bNotify = bNotify;

    CountLabel.Caption = string(list.ItemCount) $ " / " $ Levels.Length @ "levels";
    if (Levels.Length > 0) {
        CountLabel.Caption $= " | " $ completedCount @ "completed";
    }
    UpdateListStatus();
    InternalOnLevelChanged(list);
}

private function bool MatchesFilter(BTClient_ClientReplication.sLevelMenuEntry entry, string search, string filter)
{
    if (search != "" && InStr(Locs(entry.Title), search) == -1 && InStr(Locs(entry.RecordName), search) == -1) {
        return false;
    }

    switch (filter) {
        case "Available":
            return entry.bCanEnter && !entry.bLocked;

        case "Completed":
            return entry.PersonalRank > 0;

        case "Locked":
            return entry.bLocked;
    }

    return true;
}

private function UpdateListStatus()
{
    local bool bHasFilters;

    bHasFilters = SearchBox.GetText() != "" || StatusFilter.GetText() != "All Levels";
    ResetButton.Caption = "Clear";
    if (bLoadFailed) {
        ResetButton.Caption = "Retry";
    }
    ResetButton.SetVisibility(bLoadFailed || bHasFilters);
    EmptyLabel.SetVisibility(LevelsListBox.List.ItemCount == 0);
    if (bLoading && Levels.Length == 0) {
        EmptyLabel.Caption = "Loading levels...";
    } else if (bLoadFailed) {
        EmptyLabel.Caption = "Could not load levels from the server.";
    } else if (Levels.Length == 0) {
        EmptyLabel.Caption = "No levels on this map.";
    } else {
        EmptyLabel.Caption = "No matching levels.";
    }
}

function InternalOnFilterChanged(GUIComponent sender)
{
    RebuildLevelsList();
}

function bool InternalOnReset(GUIComponent sender)
{
    if (bLoadFailed) {
        StartLoading();
    } else {
        SearchBox.OnChange = none;
        StatusFilter.OnChange = none;
        SearchBox.SetText("");
        StatusFilter.SetText("All Levels");
        SearchBox.OnChange = InternalOnFilterChanged;
        StatusFilter.OnChange = InternalOnFilterChanged;
        RebuildLevelsList();
        SearchBox.SetFocus(none);
    }

    return true;
}

function InternalOnLevelChanged(GUIComponent sender)
{
    local int levelIndex;

    levelIndex = LevelsListBox.List.GetItem();
    if (levelIndex != SelectedLevel) {
        SelectedLevel = levelIndex;
        PreviewCamera = none;
        if (PendingSelectionId == 0) {
            SelectionStatus = "";
        }
    }
    if (SelectedLevel >= 0 && SelectedLevel < Levels.Length) {
        LevelsListBox.List.SetHint(Levels[SelectedLevel].Title);
    } else {
        LevelsListBox.List.SetHint("");
    }

    RefreshPreviewCamera();
    UpdateActions();
}

private function RefreshPreviewCamera()
{
    local BTClient_LevelReplication levelRep;
    local int mapIndex;

    if ((PreviewCamera != none && !PreviewCamera.bDeleteMe) || CRI == none || CRI.MRI == none
        || SelectedLevel < 0 || SelectedLevel >= Levels.Length) {
        return;
    }

    mapIndex = Levels[SelectedLevel].MapIndex;
    for (levelRep = CRI.MRI.BaseLevel; levelRep != none; levelRep = levelRep.NextLevel) {
        if (levelRep.MapIndex == mapIndex) {
            PreviewCamera = levelRep.MyTeleporter;
            if (PreviewCamera != none && !PreviewCamera.bDeleteMe) {
                PreviewLocation = GetPreviewLocation(PreviewCamera);
            }
            return;
        }
    }
}

private function vector GetPreviewLocation(Actor camera)
{
    local vector location, candidate, hitLocation, hitNormal;

    location = camera.Location;
    candidate = location + vect(0, 0, 40);
    if (camera.Trace(hitLocation, hitNormal, candidate, location, false) == none) {
        location = candidate;
    }

    // Move ahead of the spawn point when there is space.
    candidate = location + vector(camera.Rotation) * 56;
    if (camera.Trace(hitLocation, hitNormal, candidate, location, false) == none) {
        location = candidate;
    }

    return location;
}

private function UpdateActions()
{
    local bool bHasSelection, bCanChangeLevel, bShowPlay, bShowRecords, bShowResume, bShowRespawn, bShowSetCheckpoint, bShowGhost;
    local PlayerController player;
    local PlayerReplicationInfo PRI;

    player = PlayerOwner();
    if (player != none) {
        PRI = player.PlayerReplicationInfo;
    }
    bSpectating = PRI != none && PRI.bOnlySpectator;
    bCanChangeLevel = bBrowsing && CRI != none && PendingSelectionId == 0 && (!bLoading || Levels.Length > 0);
    bHasSelection = SelectedLevel >= 0 && SelectedLevel < Levels.Length;

    if (bHasSelection) {
        bShowPlay = PRI != none && !bSpectating && Levels[SelectedLevel].bCanEnter
            && !Levels[SelectedLevel].bLocked && Levels[SelectedLevel].MapIndex != CurrentMapIndex;
        bShowRecords = Levels[SelectedLevel].RecordName != "";
        bShowRespawn = !bSpectating && player != none && player.Pawn != none && player.Pawn.Health > 0
            && Levels[SelectedLevel].MapIndex == CurrentMapIndex;
        bShowSetCheckpoint = bShowRespawn && CRI != none && CRI.MRI != none
            && CRI.MRI.bCheckpointPlacementEnabled && CRI.MRI.RecordState != RS_QuickStart;
        bShowGhost = (bShowPlay || bShowRespawn) && Levels[SelectedLevel].bHasPersonalGhost;
        if (PRI != none && !bSpectating && !Levels[SelectedLevel].bLocked) {
            if (Levels[SelectedLevel].MapIndex == CurrentMapIndex) {
                bShowResume = CRI != none && CRI.bCanResumeCheckpoint;
            } else {
                bShowResume = bShowPlay && Levels[SelectedLevel].bCanResumeCheckpoint;
            }
        }
    }

    SetActionState(PlayButton, bShowPlay, bCanChangeLevel);
    SetActionState(RespawnButton, bShowRespawn, bCanChangeLevel);
    SetActionState(SetCheckpointButton, bShowSetCheckpoint, bCanChangeLevel);
    SetActionState(GhostToggle, bShowGhost, bCanChangeLevel);
    SetActionState(ResumeButton, bShowResume,
        bCanChangeLevel && player != none && player.Pawn != none && player.Pawn.Health > 0);
    SetActionState(RecordsButton, bShowRecords, PendingSelectionId == 0);
    SetActionState(HubButton, bInTrial && !bSpectating, bCanChangeLevel && PRI != none);
}

private function SetActionState(GUIButton button, bool bShow, bool bEnabled)
{
    if (button.bVisible != bShow) {
        button.SetVisibility(bShow);
    }
    if (bShow && bEnabled) {
        button.EnableMe();
    } else {
        button.DisableMe();
    }
}

function bool InternalOnPlayLevel(GUIComponent sender)
{
    RefreshCurrentLevel();
    UpdateActions();
    if (PlayButton.bVisible && PlayButton.MenuState != MSAT_Disabled) {
        SelectTrialLevel(Levels[SelectedLevel].MapIndex, "Entering level...");
    }

    return true;
}

function bool InternalOnResumeLevel(GUIComponent sender)
{
    RefreshCurrentLevel();
    UpdateActions();
    if (ResumeButton.bVisible && ResumeButton.MenuState != MSAT_Disabled) {
        SelectTrialLevel(Levels[SelectedLevel].MapIndex, "Resuming checkpoint...", true);
    }

    return true;
}

function bool InternalOnReturnToHub(GUIComponent sender)
{
    RefreshCurrentLevel();
    UpdateActions();
    if (HubButton.bVisible && HubButton.MenuState != MSAT_Disabled) {
        SelectTrialLevel(-1, "Returning to the hub...");
    }

    return true;
}

private function bool InternalOnRespawn(GUIComponent sender)
{
    RefreshCurrentLevel();
    UpdateActions();
    if (RespawnButton.bVisible && RespawnButton.MenuState != MSAT_Disabled) {
        SelectTrialLevel(CurrentMapIndex, "Resetting level...", false, true);
    }
    return true;
}

private function bool InternalOnSetCheckpoint(GUIComponent sender)
{
    RefreshCurrentLevel();
    UpdateActions();
    if (SetCheckpointButton.bVisible && SetCheckpointButton.MenuState != MSAT_Disabled) {
        Controller.CloseAll(false, true);
        PlayerOwner().ConsoleCommand("SetClientSpawn");
    }
    return true;
}

private function SelectTrialLevel(int mapIndex, string message, optional bool bResumeCheckpoint, optional bool bReset)
{
    SelectionStatus = message;
    PendingSelectionId = ++CRI.LevelMenuRequestSerial;
    SelectionDeadline = PlayerOwner().Level.TimeSeconds + 8.0;
    UpdateActions();
    CRI.ServerSelectTrialLevel(PendingSelectionId, mapIndex, bResumeCheckpoint,
        GhostToggle.bVisible && GhostToggle.bRacePersonalBest, bReset);
}

private function InternalOnSelectionResult(int requestId, string errorText)
{
    if (requestId != PendingSelectionId) {
        return;
    }

    PendingSelectionId = 0;
    SelectionStatus = errorText;
    if (errorText == "" && Controller != none) {
        Controller.CloseAll(false, true);
        return;
    }

    UpdateActions();
}

function bool InternalOnLevelDoubleClick(GUIComponent sender)
{
    local int row;

    row = LevelsListBox.List.CalculateIndex(true);
    if (row >= 0 && LevelsListBox.List.IsInClientBounds()) {
        LevelsListBox.List.SetIndex(row);
        return InternalOnPlayLevel(sender);
    }

    return false;
}

function bool InternalOnLevelKeyEvent(out byte key, out byte keyState, float delta)
{
    if (keyState == 1 && EInputKey(key) == IK_Enter) {
        return InternalOnPlayLevel(LevelsListBox.List);
    }

    return LevelsListBox.List.InternalOnKeyEvent(key, keyState, delta);
}

function bool InternalOnViewRecords(GUIComponent sender)
{
    local BTGUI_RankingsMenu rankings;
    local BTClient_RankingsPanel inlineRankings;
    local string recordName;

    if (SelectedLevel < 0 || SelectedLevel >= Levels.Length || PendingSelectionId != 0) {
        return false;
    }

    recordName = Levels[SelectedLevel].RecordName;
    if (recordName == "") {
        return false;
    }

    inlineRankings = class'BTClient_RankingsPanel'.static.FindInLoginMenu(PageOwner);
    if (inlineRankings != none
        && GUITabControl(inlineRankings.MenuOwner).ActivateTabByPanel(inlineRankings, false)) {
        SelectionStatus = "";
        inlineRankings.ShowMapRecords(recordName);
        return true;
    }
    if (!Controller.OpenMenu(string(class'BTGUI_RankingsMenu'))) {
        SelectionStatus = "Could not open the leaderboard.";
        return true;
    }
    rankings = BTGUI_RankingsMenu(Controller.ActivePage);
    if (rankings != none) {
        SelectionStatus = "";
        rankings.ShowMapRecords(recordName);
    }

    return true;
}

private function string GetLevelStatus(BTClient_ClientReplication.sLevelMenuEntry entry, out Color tint)
{
    if (entry.MapIndex == CurrentMapIndex) {
        tint = class'BTStaticUtils'.default.LabelAccentColor;
        if (bInTrial) {
            return "Playing";
        }
        return "Current level";
    }
    if (entry.bLocked) {
        tint = #0xEAB67AFF;
        return "Locked";
    }
    if (entry.PersonalRank > 0) {
        tint = #0x7CE9BCFF;
        return "Completed";
    }
    if (entry.bCanEnter) {
        tint = #0xB3CFDFFF;
        return "Available";
    }

    tint = #0x8DA6B9FF;
    return "Unavailable";
}

private function DrawBlock(Canvas C, float X, float Y, float W, float H, Color tint)
{
    C.DrawColor = tint;
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);
}

private function DrawOutline(Canvas C, float X, float Y, float W, float H, Color tint)
{
    DrawBlock(C, X, Y, W, 1, tint);
    DrawBlock(C, X, Y + H - 1, W, 1, tint);
    DrawBlock(C, X, Y + 1, 1, H - 2, tint);
    DrawBlock(C, X + W - 1, Y + 1, 1, H - 2, tint);
}

private function DrawLine(
    Canvas C,
    float X,
    float Y,
    float W,
    string text,
    Color tint,
    optional bool bShortenPersonalBest)
{
    text = class'BTStaticUtils'.static.FitMessageText(C, text, W,, bShortenPersonalBest);
    C.DrawColor = tint;
    C.SetPos(X, Y);
    C.DrawTextClipped(text);
}

private function Font GetLabelFont(Canvas C)
{
    local GUIFont menuFont;

    menuFont = Controller.GetMenuFont("UT2SmallFont");
    if (menuFont != none) {
        return menuFont.GetFont(int(C.SizeX * 0.8));
    }

    return Font'UT2003Fonts.jFontSmallText800x600';
}

function InternalOnDrawLevel(Canvas C, int item, float X, float Y, float W, float H, bool bSelected, bool bPending)
{
    local GUIVertImageList list;
    local int visibleRow;
    local Texture icon;
    local float iconSize, textX, textY, availableWidth, statusWidth, titleHeight, labelHeight;
    local float timeWidth, timeHeight, timeLabelWidth, timeBlockWidth, textWidth, textHeight;
    local float hoverAge, bracketStretch;
    local float oldOrgX, oldOrgY, oldClipX, oldClipY, oldCurX, oldCurY, oldCurYL;
    local byte oldStyle;
    local Color oldColor, outlineColor, statusColor;
    local Font oldFont, titleFont, labelFont;
    local bool bOldCenter, bHovered;
    local string statusText, timeText;

    list = LevelsListBox.List;
    if (item < 0 || item >= Levels.Length || list.NoVisibleCols <= 0) {
        return;
    }
    visibleRow = list.FindItem(item) - list.Top;
    if (visibleRow < 0 || visibleRow >= list.NoVisibleCols * list.NoVisibleRows) {
        return;
    }

    X = list.ClientBounds[0] + (visibleRow % list.NoVisibleCols) * list.ItemWidth + list.HorzBorder * 0.5;
    Y = list.ClientBounds[1] + (visibleRow / list.NoVisibleCols) * list.ItemHeight + list.VertBorder * 0.5;
    W = FMin(list.ItemWidth - list.HorzBorder, list.ClientBounds[2] - X);
    H = FMin(list.ItemHeight - list.VertBorder, list.ClientBounds[3] - Y);
    if (W < 64 || H < 36) {
        return;
    }
    bHovered = (item == HoveredLevelItem);
    hoverAge = PlayerOwner().Level.TimeSeconds - LevelHoverStartedAt;

    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldCurYL = C.CurYL;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    oldFont = C.Font;
    bOldCenter = C.bCenter;

    C.SetOrigin(int(X), int(Y));
    C.SetClip(W, H);
    C.Style = 1;
    C.bCenter = false;
    statusText = GetLevelStatus(Levels[item], statusColor);
    outlineColor = #0x2A526EFF;
    if (Levels[item].MapIndex == CurrentMapIndex) {
        outlineColor = statusColor;
    }
    DrawBlock(C, 0, 0, W, H, #0x0B2237FF);
    if (bHovered) {
        class'BTStaticUtils'.static.DrawSelectionHoverFill(C, W, H);
    }
    DrawOutline(C, 0, 0, W, H, outlineColor);

    icon = Texture'AchievementCategoryMapChallenges';
    iconSize = FMin(46, FMin(H - 12, W * 0.20));
    C.Style = 5;
    C.DrawColor = class'HUD'.default.WhiteColor;
    if (Levels[item].bLocked) {
        C.DrawColor = #0x9FB6C8B0;
    }
    C.SetPos(10, (H - iconSize) * 0.5);
    C.DrawTileClipped(icon, iconSize, iconSize, 0, 0, icon.USize, icon.VSize);

    C.Style = 1;
    titleFont = class'UT2MidGameFont'.static.GetMidGameFont(C.SizeX);
    labelFont = GetLabelFont(C);
    C.Font = titleFont;
    C.StrLen("Ag", textWidth, titleHeight);
    C.Font = labelFont;
    C.StrLen(statusText, statusWidth, labelHeight);

    textX = 18 + iconSize;
    textY = FMax(3, (H - titleHeight - labelHeight - 4) * 0.5);
    availableWidth = W - textX - 10;
    if (Levels[item].RecordCount > 0) {
        timeText = class'BTClient_Interaction'.static.FormatTimeCompact(Levels[item].TopTime);
        class'BTClient_Interaction'.static.MenuRecordTimeTextSize(C, timeText, timeWidth, timeHeight, 1.0);
        C.StrLen("Top time", timeLabelWidth, textHeight);
        timeBlockWidth = FMax(timeLabelWidth, timeWidth);
        if (FMax(statusWidth, 56) + timeBlockWidth + 16 <= availableWidth) {
            DrawLine(C, W - timeLabelWidth - 10, textY + (titleHeight - textHeight) * 0.5,
                timeLabelWidth + 1, "Top time", #0x9FB6C8FF);
            class'BTClient_Interaction'.static.DrawMenuRecordTimeText(
                C, W - timeWidth - 10, textY + titleHeight + 4 + (labelHeight - timeHeight) * 0.5,
                timeText, class'BTStaticUtils'.default.RacingBestTimeColor, timeWidth + 1, 1.0);
            availableWidth -= timeBlockWidth + 16;
        }
    }
    C.Font = titleFont;
    DrawLine(C, textX, textY, availableWidth, Levels[item].Title, #0xF1F6FCFF);
    C.Font = labelFont;
    DrawLine(C, textX, textY + titleHeight + 4, availableWidth, statusText, statusColor);

    if (bSelected || bPending || bHovered) {
        bracketStretch = 0.0;
        if (bHovered) {
            bracketStretch = class'BTStaticUtils'.static.GetSelectionHoverStretch(hoverAge);
        }
        class'BTStaticUtils'.static.DrawSelectionBrackets(C, W, H, bracketStretch);
    }

    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.CurYL = oldCurYL;
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    C.Font = oldFont;
    C.bCenter = bOldCenter;
}

function bool InternalOnDrawDetails(Canvas C)
{
    local BTClient_ClientReplication.sLevelMenuEntry entry;
    local float width, height, y, columnWidth, cardHeight, titleHeight, labelHeight, valueHeight, textWidth;
    local float oldOrgX, oldOrgY, oldClipX, oldClipY, oldCurX, oldCurY, oldCurYL;
    local byte oldStyle;
    local Color oldColor, statusColor;
    local Font oldFont, labelFont;
    local bool bOldCenter;
    local string statusText, message, rankText, holderText;

    width = DetailsCanvas.ActualWidth();
    height = DetailsCanvas.ActualHeight();
    if (bDrawingEntrancePreview || width < 80 || height < 100) {
        return true;
    }

    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldCurYL = C.CurYL;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    oldFont = C.Font;
    bOldCenter = C.bCenter;

    C.SetOrigin(DetailsCanvas.ActualLeft(), DetailsCanvas.ActualTop());
    C.SetClip(width, height);
    C.Style = 1;
    C.bCenter = false;
    labelFont = GetLabelFont(C);
    C.Font = labelFont;
    C.StrLen("Ag", textWidth, labelHeight);
    message = SelectionStatus;
    if (SelectedLevel >= 0 && SelectedLevel < Levels.Length) {
        entry = Levels[SelectedLevel];
        statusText = GetLevelStatus(entry, statusColor);
        C.Font = class'UT2MidGameFont'.static.GetMidGameFont(C.SizeX);
        C.StrLen("Ag", textWidth, titleHeight);
        DrawLine(C, 0, 0, width, entry.Title, #0xF1F6FCFF);
        C.Font = labelFont;
        DrawLine(C, 0, titleHeight + 4, width, statusText, statusColor);

        y = titleHeight + labelHeight + 16;
        columnWidth = (width - 10) * 0.5;
        class'BTClient_Interaction'.static.MenuRecordTimeTextSize(C, "00.000", textWidth, valueHeight, 1.0);
        valueHeight = FMax(valueHeight, labelHeight);
        cardHeight = labelHeight * 2 + valueHeight + 24;
        holderText = entry.TopHolders;
        if (entry.RecordCount > 0 && class'GUIComponent'.static.StripColorCodes(holderText) == "") {
            holderText = "Record set";
        }
        if (entry.PersonalRank > 0) {
            rankText = "Rank" @ entry.PersonalRank @ "of" @ entry.RecordCount;
        } else if (entry.RecordCount == 1) {
            rankText = "1 recorded time";
        } else if (entry.RecordCount > 1) {
            rankText = entry.RecordCount @ "recorded times";
        }
        DrawTimeCard(C, 0, y, columnWidth, labelHeight, valueHeight,
            "Top Time", entry.TopTime, entry.RecordCount > 0, holderText, false);
        DrawTimeCard(C, columnWidth + 10, y, columnWidth, labelHeight, valueHeight,
            class'BTStaticUtils'.default.PersonalBestLabel, entry.PersonalTime, entry.PersonalRank > 0, rankText, true);
        y += cardHeight + 12;

        if (message == "" && entry.bLocked) {
            if (entry.Prerequisite != "") {
                message = "Complete" @ entry.Prerequisite @ "to unlock.";
            } else {
                message = "Complete the required level to unlock.";
            }
        } else if (message == "" && !entry.bCanEnter && entry.MapIndex != CurrentMapIndex) {
            message = "This level cannot be entered from the menu.";
        } else if (message == "" && bSpectating && entry.bCanEnter && entry.MapIndex != CurrentMapIndex) {
            message = "Join the match to play this level.";
        }
        if (message != "") {
            y += DrawDetailsMessage(C, message, width, y, labelHeight) + 10;
        }
        DrawEntrancePreview(C, width, y, height - y, labelHeight);
    } else {
        if (message == "") {
            message = "Select a level.";
        }
        DrawDetailsMessage(C, message, width, height * 0.45, labelHeight);
    }

    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.CurYL = oldCurYL;
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    C.Font = oldFont;
    C.bCenter = bOldCenter;

    return true;
}

private function DrawEntrancePreview(Canvas C, float width, float Y, float availableHeight, float labelHeight)
{
    local int imageWidth, imageHeight, imageX, imageY;
    local float frameHeight, captionHeight;
    local float originX, originY, clipX, clipY;

    captionHeight = labelHeight + 10;
    if (availableHeight < captionHeight + 28) {
        return;
    }

    if (PreviewCamera != none && !PreviewCamera.bDeleteMe && Controller.ActivePage == PageOwner) {
        imageHeight = int(FMin((width - 2)*9.0/16.0, availableHeight - captionHeight - 2));
        imageWidth = int(imageHeight*16.0/9.0);
        imageX = int(C.OrgX + (width - imageWidth) * 0.5);
        imageY = int(C.OrgY + Y + 1);
        frameHeight = imageHeight + captionHeight + 2;
        DrawBentoCardBackground(C, width, Y, frameHeight);

        // Flush the GUI batch before DrawPortal changes the viewport.
        C.Clear(false, false);
        originX = C.OrgX;
        originY = C.OrgY;
        clipX = C.ClipX;
        clipY = C.ClipY;
        C.SetOrigin(0, 0);
        C.SetClip(C.SizeX, C.SizeY);
        bDrawingEntrancePreview = true;
        C.DrawPortal(imageX, imageY, imageWidth, imageHeight, PreviewCamera, PreviewLocation, PreviewCamera.Rotation, 90, true);
        bDrawingEntrancePreview = false;
        C.SetOrigin(originX, originY);
        C.SetClip(clipX, clipY);

        DrawLine(C, 8, Y + imageHeight + 6, width - 16, "Entrance preview", #0xDBE8F1FF);
    } else {
        frameHeight = captionHeight + 16;
        DrawBentoCardBackground(C, width, Y, frameHeight);
        DrawLine(C, 8, Y + (frameHeight - labelHeight) * 0.5, width - 16,
            "Entrance preview unavailable", #0x9FB6C8FF);
    }
    DrawOutline(C, 0, Y, width, frameHeight, #0x2A526EFF);
}

private function DrawBentoCardBackground(Canvas C, float width, float Y, float height)
{
    DrawBlock(C, 0, Y, width, height, #0x0B2237FF);
    C.DrawColor = class'HUD'.default.WhiteColor;
    C.SetPos(1, Y + 1);
    C.DrawTileClipped(Texture'BentoFeaturedGradient', width - 2, height - 2, 0, 0, 256, 64);
}

private function DrawTimeCard(
    Canvas C, float X, float Y, float W, float labelHeight, float valueHeight,
    string title, float time, bool bHasTime, string note, bool bPersonalBest
)
{
    local float cardHeight, contentRight, valueY, timeWidth, timeHeight, resolutionScale;
    local float labelWidth, labelY, textHeight;
    local string timeText;
    local Color labelColor, timeColor;

    cardHeight = labelHeight*2 + valueHeight + 24;
    contentRight = class'BTStaticUtils'.static.DrawMetricCardBase(C, X, Y, W, cardHeight);
    valueY = Y + labelHeight + 12;
    labelColor = class'BTStaticUtils'.default.LabelAccentColor;
    timeColor = class'BTStaticUtils'.default.RacingBestTimeColor;
    if (bPersonalBest) {
        labelColor = class'BTStaticUtils'.default.PersonalBestColor;
        timeColor = labelColor;
    }
    labelY = Y + 8.0;
    DrawLine(C, X + 8, labelY, W - 16, title, labelColor, bPersonalBest);
    if (bHasTime) {
        timeText = class'BTClient_Interaction'.static.FormatTimeCompact(time);
        resolutionScale = 1.0;
        class'BTClient_Interaction'.static.MenuRecordTimeTextSize(C, timeText, timeWidth, timeHeight, resolutionScale);
        if (timeWidth > W - 16) {
            resolutionScale = 0.8;
            class'BTClient_Interaction'.static.MenuRecordTimeTextSize(C, timeText, timeWidth, timeHeight, resolutionScale);
        }
        C.StrLen(title, labelWidth, textHeight);
        timeWidth = FMin(timeWidth, contentRight - X - 8.0);
        if (labelWidth + timeWidth + 10.0 <= contentRight - X - 8.0) {
            labelY += (labelHeight - timeHeight)*0.5;
        } else {
            labelY = valueY + (valueHeight - timeHeight)*0.5;
        }
        class'BTClient_Interaction'.static.DrawMenuRecordTimeText(
            C, contentRight - timeWidth, labelY, timeText, timeColor, timeWidth, resolutionScale);
    } else {
        DrawLine(C, X + 8, valueY + (valueHeight - labelHeight) * 0.5, contentRight - X - 16,
            "No time yet", class'BTStaticUtils'.default.StatCardNoteColor);
    }
    DrawLine(C, X + 8, valueY + valueHeight + 4, contentRight - X - 16, note,
        class'BTStaticUtils'.default.StatCardNoteColor);
}

private function float DrawDetailsMessage(Canvas C, string message, float width, float Y, float labelHeight)
{
    local array<string> lines;
    local int i;

    C.WrapStringToArray(message, lines, width);
    for (i = 0; i < Min(lines.Length, 2); ++i) {
        DrawLine(C, 0, Y + i * (labelHeight + 2), width, lines[i], #0xB8CCDBFF);
    }

    return i * (labelHeight + 2);
}

#include classes/BTColorHashUtil.uci

defaultproperties
{
    WinWidth=0.700000
    WinHeight=1.000000
    WinLeft=0.100000
    WinTop=0.100000

    PropagateVisibility=false
    SelectedLevel=-1
    CurrentMapIndex=-1
    OnTimer=InternalOnTimer
    OnPreDraw=InternalOnPreDrawLayout

    Begin Object Class=BTGUI_SectionPanel Name=oListBackground
        Caption="LEVELS"
        WinLeft=0.000
        RenderWeight=0.05
    End Object
    ListBackground=oListBackground

    Begin Object Class=BTGUI_SectionPanel Name=oDetailsBackground
        Caption="LEVEL DETAILS"
        RenderWeight=0.05
    End Object
    DetailsBackground=oDetailsBackground

    Begin Object Class=BTGUI_SearchEditBox Name=oSearchBox
        StyleName="BTEditBox"
        BorderOffsets(0)=8
        BorderOffsets(1)=3
        BorderOffsets(2)=6
        BorderOffsets(3)=3
        Hint="Search by level name or map name."
        FontScale=FNS_Small
        WinLeft=0.125
        WinTop=0.123
        WinWidth=0.238
        WinHeight=0.058
        TabOrder=1
    End Object
    SearchBox=oSearchBox

    Begin Object Class=BTGUI_ComboBox Name=oStatusFilter
        FontScale=FNS_Small
        Hint="Filter by access or completion."
        bReadOnly=true
        MaxVisibleItems=4
        WinLeft=0.375
        WinTop=0.123
        WinWidth=0.190
        WinHeight=0.058
        TabOrder=2
        RenderWeight=0.90
    End Object
    StatusFilter=oStatusFilter

    Begin Object Class=BTGUI_LevelItemsListBox Name=oLevelsListBox
        WinLeft=0.010
        WinTop=0.199
        WinWidth=0.558
        WinHeight=0.646
        TabOrder=0
        RenderWeight=0.30
    End Object
    LevelsListBox=oLevelsListBox

    Begin Object Class=GUILabel Name=oEmptyLabel
        Caption="Loading levels..."
        TextColor=(R=181,G=204,B=221,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Center
        WinLeft=0.035
        WinTop=0.44
        WinWidth=0.53
        WinHeight=0.08
        RenderWeight=0.40
    End Object
    EmptyLabel=oEmptyLabel

    Begin Object Class=GUILabel Name=oCountLabel
        Caption=""
        TextColor=(R=181,G=204,B=221,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Left
        WinLeft=0.033
        WinTop=0.876
        WinWidth=0.385
        WinHeight=0.052
    End Object
    CountLabel=oCountLabel

    Begin Object Class=GUIButton Name=oResetButton
        Caption="Clear"
        Hint="Clear the search and filter."
        StyleName="BTButton"
        FontScale=FNS_Small
        bAutoShrink=false
        bVisible=false
        WinLeft=0.410
        WinTop=0.870
        WinWidth=0.155
        WinHeight=0.058
        TabOrder=3
        OnClick=InternalOnReset
    End Object
    ResetButton=oResetButton

    Begin Object Class=GUIImage Name=oDetailsCanvas
        Image=none
        WinLeft=0.615
        WinTop=0.115
        WinWidth=0.353
        WinHeight=0.645
        RenderWeight=0.20
        OnDraw=InternalOnDrawDetails
    End Object
    DetailsCanvas=oDetailsCanvas

    Begin Object Class=GUIButton Name=oPlayButton
        Caption="Play Level"
        Hint="Enter the selected level. You can also double click its card or press Enter on it."
        StyleName="BTPrimaryButton"
        FontScale=FNS_Small
        bAutoShrink=false
        bVisible=false
        WinLeft=0.615
        WinTop=0.767
        WinWidth=0.353
        WinHeight=0.071
        TabOrder=4
        OnClick=InternalOnPlayLevel
    End Object
    PlayButton=oPlayButton

    Begin Object Class=GUIButton Name=oResumeButton
        Caption="Resume"
        Hint="Resume the saved checkpoint for this level."
        StyleName="BTButton"
        FontScale=FNS_Small
        bAutoShrink=false
        bVisible=false
        WinLeft=0.615
        WinTop=0.767
        WinWidth=0.353
        WinHeight=0.071
        TabOrder=7
        OnClick=InternalOnResumeLevel
    End Object
    ResumeButton=oResumeButton

    Begin Object Class=GUIButton Name=oRecordsButton
        Caption="View Records"
        Hint="Open the leaderboard for the selected level."
        StyleName="BTButton"
        FontScale=FNS_Small
        bAutoShrink=false
        bVisible=false
        WinLeft=0.615
        WinTop=0.857
        WinWidth=0.171
        WinHeight=0.071
        TabOrder=5
        OnClick=InternalOnViewRecords
    End Object
    RecordsButton=oRecordsButton

    Begin Object Class=GUIButton Name=oHubButton
        Caption="Back to Hub"
        Hint="Leave your current level and respawn in the hub."
        StyleName="BTButton"
        FontScale=FNS_Small
        bAutoShrink=false
        bVisible=false
        WinLeft=0.797
        WinTop=0.857
        WinWidth=0.171
        WinHeight=0.071
        TabOrder=6
        OnClick=InternalOnReturnToHub
    End Object
    HubButton=oHubButton

    Begin Object Class=GUIButton Name=oRespawnButton
        Caption="Reset"
        Hint="Respawn in your current level."
        StyleName="BTButton"
        FontScale=FNS_Small
        bAutoShrink=false
        bVisible=false
        TabOrder=8
        OnClick=InternalOnRespawn
    End Object
    RespawnButton=oRespawnButton

    Begin Object Class=GUIButton Name=oSetCheckpointButton
        Caption="Set Checkpoint"
        Hint="Set a checkpoint at your current position."
        StyleName="BTButton"
        FontScale=FNS_Small
        bAutoShrink=false
        bVisible=false
        TabOrder=10
        OnClick=InternalOnSetCheckpoint
    End Object
    SetCheckpointButton=oSetCheckpointButton

    Begin Object Class=BTGUI_PersonalGhostToggle Name=oGhostToggle
        WinWidth=0.0
        WinHeight=0.0
        bVisible=false
        TabOrder=9
    End Object
    GhostToggle=oGhostToggle

    Begin Object Class=BTGUI_OutlineActionIcon Name=oPlayActionIcon
        ActionIcon=OAI_Play
    End Object
    PlayActionIcon=oPlayActionIcon

    Begin Object Class=BTGUI_OutlineActionIcon Name=oResumeActionIcon
        ActionIcon=OAI_RestoreCheckpoint
    End Object
    ResumeActionIcon=oResumeActionIcon

    Begin Object Class=BTGUI_OutlineActionIcon Name=oRecordsActionIcon
        ActionIcon=OAI_RankedRecords
    End Object
    RecordsActionIcon=oRecordsActionIcon

    Begin Object Class=BTGUI_OutlineActionIcon Name=oHubActionIcon
        ActionIcon=OAI_Hub
    End Object
    HubActionIcon=oHubActionIcon

    Begin Object Class=BTGUI_OutlineActionIcon Name=oResetActionIcon
        ActionIcon=OAI_Reset
    End Object
    ResetActionIcon=oResetActionIcon

    Begin Object Class=BTGUI_OutlineActionIcon Name=oSetCheckpointActionIcon
        ActionIcon=OAI_SetCheckpoint
    End Object
    SetCheckpointActionIcon=oSetCheckpointActionIcon
}
