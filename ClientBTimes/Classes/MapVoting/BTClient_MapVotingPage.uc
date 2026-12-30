//=============================================================================
// Copyright 2007-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTClient_MapVotingPage extends MapVotingPage;

var automated GUIButton b_Random;
var automated GUIEditBox MapNameFilter;
var automated BTClient_MapPanel MapPanel;

var automated BTGUI_ComboBox ComboGameType;
var private automated BTGUI_MapVoteCategoryListBox CategoryTabs;
var private automated BTGUI_SectionPanel WindowBackground, CategoryFrame, MapsFrame, DetailsFrame, VotesFrame;
var private automated GUILabel CategoryProgressLabel;
var private automated GUIImage CategoryProgressTrack, CategoryProgressFill;
var private automated GUILabel MapCountLabel, EmptyMapsLabel, EmptyVotesLabel;
var private automated GUIButton PlayButton, ViewRecordsButton;
var private automated BTGUI_OutlineActionIcon ViewRecordsIcon;
var private bool bLocalMaps, bBrowserReady, bUpdatingCatalogControls;
var private int PreferredVoteModeIndex, LastItemUpdateSerial, CategoryModeIndex;
var private byte SelectedCategoryId;
var private float CategoryProgress;

function SetDefaultPosition()
{
    if (bPositioned) {
        class'BTGUI_WindowLayout'.static.Restore(self);
    }
    super.SetDefaultPosition();
}

function SaveCurrentPosition()
{
    class'BTGUI_WindowLayout'.static.Save(self);
}

// Removed i_FrameBG access
function InitComponent( GUIController MyController, GUIComponent MyOwner )
{
    local PlayerController player;

    super(PopupPageBase).InitComponent( MyController, MyOwner );
    player = PlayerOwner();
    if (player != none) {
        bLocalMaps = player.Level.NetMode == NM_Standalone;
        if (bLocalMaps) {
            WindowName = "Choose Map";
        } else {
            MVRI = VotingReplicationInfo(player.VoteReplicationInfo);
        }
    }
    t_WindowTitle.SetCaption("BestTimes " $ WindowName);
    ViewRecordsIcon.TargetButton = ViewRecordsButton;
    if ( bMoveAllowed )
    {
        t_WindowTitle.bAcceptsInput = true;
        t_WindowTitle.MouseCursorIndex = HeaderMouseCursorIndex;
    }
    AddSystemMenu();
    class'BTStaticUtils'.static.ApplyCompactScrollBars(self, MyController);

    // Turn pause off if currently paused (stops replication)
    if (!bLocalMaps && player != none && player.Level.Pauser != none) {
        player.SetPause(false);
    }
}

// Removed i_FrameBG access
function bool AlignFrame(Canvas C)
{
    return bInit;
}

function AddSystemMenu()
{
    b_ExitButton = BTGUI_WindowHeader(t_WindowTitle).CreateCloseButton(self);
    b_ExitButton.OnClick = XButtonClicked;
    b_ExitButton.OnPreDraw = SystemMenuPreDraw;
}

function bool SystemMenuPreDraw(canvas Canvas)
{
    BackgroundColor = class'BTClient_Config'.static.FindSavedData().CTable;
    BTGUI_WindowHeader(t_WindowTitle).PositionCloseButton();
    return true;
}

function Free()
{
    local BTClient_VRI voteRI;

    voteRI = BTClient_VRI(MVRI);
    if (bBrowserReady) {
        if (voteRI != none) {
            if (!voteRI.bDeleteMe) {
                if (voteRI.Level != none) {
                    if (!voteRI.Level.bLevelChange) {
                        voteRI.OnMapVoteCatalogChanged = none;
                        voteRI.OnMapVoteScoresChanged = none;
                        voteRI.CloseMapVoteCatalog();
                    }
                }
            }
        }
    }
    bBrowserReady = false;
    MVRI = none;
    super.Free();
}

function InternalOnOpen()
{
    local BTClient_VRI voteRI;
    local BTClient_MapVoteMultiColumnList list;

    if (bBrowserReady) {
        return;
    }
    if (bLocalMaps) {
        OpenLocalMaps();
        return;
    }

    voteRI = BTClient_VRI(MVRI);
    if (voteRI == none || !voteRI.bMapVote) {
        Controller.OpenMenu("GUI2K4.GUI2K4QuestionPage");
        GUIQuestionPage(Controller.TopPage()).SetupQuestion(lmsgMapVotingDisabled, QBTN_Ok, QBTN_Ok);
        GUIQuestionPage(Controller.TopPage()).OnButtonClick = OnOkButtonClick;
        return;
    }

    voteRI.GetMapVoteSelection(PreferredVoteModeIndex, SelectedCategoryId);
    t_WindowTitle.SetCaption("BestTimes " $ WindowName @ "(" $ lmsgMode[voteRI.Mode] $ ")");
    ConfigureBrowser(false);
    list = BTClient_MapVoteMultiColumnList(lb_MapListBox.List);
    list.SortColumn = 0;
    list.SortDescending = false;
    list.OnDblClick = MapListDblClick;
    list.bDropSource = true;
    InternalOnVoteScoresChanged();
    lb_VoteCountListBox.List.OnDblClick = MapListDblClick;
    lb_VoteCountListBox.List.bDropTarget = true;

    ComboGameType.OnChange = GameTypeChanged;
    CategoryTabs.OnChange = CategoryChanged;
    voteRI.OnMapVoteCatalogChanged = InternalOnCatalogChanged;
    voteRI.OnMapVoteScoresChanged = InternalOnVoteScoresChanged;
    InternalOnCatalogChanged();
    voteRI.OpenMapVoteCatalog(GetVoteModeIndex(), SelectedCategoryId);
}

private function InternalOnCatalogChanged()
{
    local int itemUpdateSerial;
    local bool bRefreshCachedItems;

    if (!bBrowserReady || bLocalMaps) {
        return;
    }

    itemUpdateSerial = BTClient_VRI(MVRI).MapVoteItemUpdateSerial;
    bRefreshCachedItems = itemUpdateSerial != LastItemUpdateSerial;
    LastItemUpdateSerial = itemUpdateSerial;
    UpdateCatalogControls();
    RefreshMapRows(false, bRefreshCachedItems);
    if (bRefreshCachedItems) {
        InternalOnVoteScoresChanged();
    }
}

private function InternalOnVoteScoresChanged()
{
    local MapVoteCountMultiColumnList voteList;

    voteList = MapVoteCountMultiColumnList(lb_VoteCountListBox.List);
    voteList.Clear();
    voteList.LoadList(MVRI);
    voteList.SortList();
}

private function UpdateCatalogControls()
{
    local int i, selection, modeIndex;
    local byte resolvedCategoryId;
    local array<BTClient_VRI.MapVoteCategory> categories;
    local BTGUI_MapVoteCategoryList tabList;

    bUpdatingCatalogControls = true;
    if (ComboGameType.ItemCount() == 0 && MVRI.GameConfig.Length > 0
        && MVRI.GameConfig.Length >= MVRI.GameConfigCount) {
        for (i = 0; i < MVRI.GameConfig.Length; ++i) {
            ComboGameType.AddItem(MVRI.GameConfig[i].GameName, none, string(i));
        }
        ComboGameType.AddItem("All Game Modes", none, string(MVRI.GameConfig.Length));
        ComboGameType.List.SortList();
        modeIndex = PreferredVoteModeIndex;
        if (modeIndex < 0 || modeIndex > MVRI.GameConfig.Length) {
            modeIndex = Clamp(MVRI.CurrentGameConfig, 0, MVRI.GameConfig.Length - 1);
        }
        selection = ComboGameType.FindExtra(string(modeIndex), true);
        ComboGameType.SetIndex(Max(0, selection));
        ComboGameType.EnableMe();
    }

    modeIndex = GetVoteModeIndex();
    tabList = BTGUI_MapVoteCategoryList(CategoryTabs.List);
    if (BTClient_VRI(MVRI).GetMapVoteCategories(modeIndex, categories)) {
        resolvedCategoryId = tabList.SetCategories(categories, SelectedCategoryId);
        if (resolvedCategoryId != SelectedCategoryId) {
            SelectedCategoryId = resolvedCategoryId;
            BTClient_VRI(MVRI).OpenMapVoteCatalog(modeIndex, SelectedCategoryId);
        }
    } else if (modeIndex != CategoryModeIndex) {
        tabList.SetCategories(categories, SelectedCategoryId);
    }
    CategoryModeIndex = modeIndex;
    UpdateCategoryProgress();
    bUpdatingCatalogControls = false;
}

private function UpdateCategoryProgress()
{
    local BTClient_VRI.MapVoteCategory category;

    CategoryProgress = 0.0;
    if (BTGUI_MapVoteCategoryList(CategoryTabs.List).GetSelectedCategory(category)) {
        CategoryProgressLabel.Caption = string(category.Completed) $ "/" $ string(category.Count) @ "completed";
        if (category.Count > 0) {
            CategoryProgress = FClamp(float(category.Completed)/float(category.Count), 0.0, 1.0);
        }
        CategoryProgressTrack.SetVisibility(true);
    } else {
        CategoryProgressLabel.Caption = "Loading categories...";
        CategoryProgressTrack.SetVisibility(false);
    }
    CategoryProgressFill.SetVisibility(CategoryProgress > 0.0);
}

private function OpenLocalMaps()
{
    local PlayerController player;
    local BTClient_MutatorReplicationInfo MRI;
    local BTClient_MapVoteMultiColumnList list;
    local array<BTClient_VRI.MapVoteItem> maps;
    local string mapPrefix, currentMap;
    local int separator;

    player = PlayerOwner();
    foreach player.DynamicActors(class'BTClient_MutatorReplicationInfo', MRI) {
        break;
    }

    if (player.Level.Game != none) {
        mapPrefix = player.Level.Game.MapPrefix;
        AddInstalledMaps(player, MRI, mapPrefix, maps);
        currentMap = player.Level.GetURLMap();
        separator = InStr(currentMap, "-");
        if (separator > 0 && !(Left(currentMap, separator) ~= mapPrefix)) {
            AddInstalledMaps(player, MRI, Left(currentMap, separator), maps);
        }
    }

    ConfigureBrowser(true);
    lb_MapListBox.ContextMenu.ContextItems[0] = PlayButton.Caption;

    list = BTClient_MapVoteMultiColumnList(lb_MapListBox.List);
    list.OnDblClick = MapListDblClick;
    list.LoadLocalList(maps, MRI);
    InternalOnFilterChange(MapNameFilter);
}

final function ConfigureBrowser(bool bOffline)
{
    bLocalMaps = bOffline;
    bBrowserReady = true;
    lb_VoteCountListBox.SetVisibility(!bLocalMaps);
    ComboGameType.SetVisibility(!bLocalMaps);
    CategoryFrame.SetVisibility(!bLocalMaps);
    CategoryTabs.SetVisibility(!bLocalMaps);
    CategoryProgressLabel.SetVisibility(!bLocalMaps);
    VotesFrame.SetVisibility(!bLocalMaps);
    MapsFrame.SetVisibility(true);
    DetailsFrame.SetVisibility(true);
    MapCountLabel.SetVisibility(true);
    PlayButton.SetVisibility(true);
    if (!bLocalMaps) {
        PlayButton.Caption = "Vote";
        ComboGameType.DisableMe();
    }

    MapPanel.ConfigureDetailsLayout();
    LayoutBrowser();
}

function bool InternalOnPreDraw(Canvas C)
{
    if (bBrowserReady) {
        LayoutBrowser();
    }

    return super.InternalOnPreDraw(C);
}

private function LayoutBrowser()
{
    local float pageWidth, pageHeight, insetX, insetY, sectionInsetX, sectionInsetY;
    local float frameTop, frameBottom, listWidth, detailsLeft, detailsWidth;
    local float contentTop, controlHeight, listTop, bodyBottom, footerTop, footerHeight;
    local float listContentWidth, detailsContentWidth, playWidth, recordsWidth, gapY;
    local float detailsBottom, actionTop, voteTop, voteListTop;
    local float mapsLeft, modeWidth, categoryWidth, categoryFooter, progressWidth, barTop, searchWidth;

    pageWidth = ActualWidth();
    pageHeight = ActualHeight();
    if (pageWidth <= 0.0 || pageHeight <= 0.0) {
        return;
    }

    insetX = 6.0/pageWidth;
    insetY = 6.0/pageHeight;
    sectionInsetX = 7.0/pageWidth;
    sectionInsetY = 7.0/pageHeight;
    gapY = insetY;
    frameTop = FMax(t_WindowTitle.WinHeight, t_WindowTitle.ActualHeight()/pageHeight) + insetY;
    frameBottom = 1.0 - insetY;
    mapsLeft = insetX;
    if (!bLocalMaps) {
        categoryWidth = FMin(FClamp(pageWidth*0.16, 144.0, 220.0)/pageWidth, 0.24);
        mapsLeft += categoryWidth + insetX;
    }
    listWidth = (1.0 - mapsLeft - 2.0*insetX)*0.66;
    detailsLeft = mapsLeft + listWidth + insetX;
    detailsWidth = 1.0 - detailsLeft - insetX;
    detailsBottom = frameBottom;
    if (!bLocalMaps) {
        detailsBottom = frameTop + (frameBottom - frameTop)*0.67;
        voteTop = detailsBottom + gapY;
        voteListTop = voteTop + VotesFrame.HeaderHeight/pageHeight + insetY;
        VotesFrame.SetPosition(detailsLeft, voteTop, detailsWidth, frameBottom - voteTop);
        lb_VoteCountListBox.SetPosition(detailsLeft + sectionInsetX, voteListTop, detailsWidth - 2.0*sectionInsetX,
            FMax(0.0, frameBottom - sectionInsetY - voteListTop));
        EmptyVotesLabel.SetPosition(detailsLeft + sectionInsetX, (voteListTop + frameBottom)*0.5 - 12.0/pageHeight,
            detailsWidth - 2.0*sectionInsetX, 24.0/pageHeight);
        EmptyVotesLabel.SetVisibility(lb_VoteCountListBox.List.ItemCount == 0);
    }
    MapsFrame.SetPosition(mapsLeft, frameTop, listWidth, frameBottom - frameTop);
    DetailsFrame.SetPosition(detailsLeft, frameTop, detailsWidth, detailsBottom - frameTop);

    contentTop = frameTop + MapsFrame.HeaderHeight/pageHeight + insetY;
    controlHeight = FClamp(pageHeight*0.038, 26.0, 40.0)/pageHeight;
    listTop = contentTop + controlHeight + gapY;
    footerHeight = FClamp((frameBottom - contentTop)*pageHeight*0.038, 26.0, 40.0)/pageHeight;
    footerTop = frameBottom - sectionInsetY - footerHeight;
    bodyBottom = footerTop - gapY;
    listContentWidth = listWidth - 2.0*sectionInsetX;
    detailsContentWidth = detailsWidth - 2.0*sectionInsetX;

    searchWidth = listContentWidth;
    if (!bLocalMaps) {
        modeWidth = listContentWidth*0.30;
        searchWidth -= modeWidth + insetX;
        ComboGameType.SetPosition(mapsLeft + sectionInsetX + insetX + searchWidth, contentTop, modeWidth, controlHeight);

        progressWidth = categoryWidth - 2.0*sectionInsetX;
        barTop = frameBottom - sectionInsetY - 5.0/pageHeight;
        categoryFooter = barTop - controlHeight;
        CategoryFrame.SetPosition(insetX, frameTop, categoryWidth, frameBottom - frameTop);
        CategoryTabs.SetPosition(insetX + sectionInsetX, contentTop, progressWidth, FMax(0.0, categoryFooter - gapY - contentTop));
        CategoryProgressLabel.SetPosition(insetX + sectionInsetX, categoryFooter, progressWidth, controlHeight);
        CategoryProgressTrack.SetPosition(insetX + sectionInsetX, barTop, progressWidth, 5.0/pageHeight);
        CategoryProgressFill.SetPosition(insetX + sectionInsetX, barTop, progressWidth*CategoryProgress, 5.0/pageHeight);
    }
    MapNameFilter.SetPosition(mapsLeft + sectionInsetX, contentTop, searchWidth, controlHeight);
    lb_MapListBox.SetPosition(mapsLeft + sectionInsetX, listTop, listContentWidth, FMax(0.0, bodyBottom - listTop));
    EmptyMapsLabel.SetPosition(mapsLeft + sectionInsetX, (listTop + bodyBottom - controlHeight)*0.5, listContentWidth, controlHeight);
    MapCountLabel.SetPosition(mapsLeft + sectionInsetX, footerTop, listContentWidth, footerHeight);

    actionTop = detailsBottom - sectionInsetY - footerHeight;
    MapPanel.SetPosition(detailsLeft + sectionInsetX, contentTop, detailsContentWidth, FMax(0.0, actionTop - gapY - contentTop));
    playWidth = (detailsContentWidth - 2.0*insetX)*0.33;
    recordsWidth = (detailsContentWidth - 2.0*insetX)*0.42;
    PlayButton.SetPosition(detailsLeft + sectionInsetX, actionTop, playWidth, footerHeight);
    ViewRecordsButton.SetPosition(detailsLeft + sectionInsetX + insetX + playWidth, actionTop, recordsWidth, footerHeight);
    b_Random.SetPosition(detailsLeft + sectionInsetX + 2.0*insetX + playWidth + recordsWidth, actionTop,
        detailsContentWidth - 2.0*insetX - playWidth - recordsWidth, footerHeight);
}

private function AddInstalledMaps(
    PlayerController player,
    BTClient_MutatorReplicationInfo MRI,
    string prefix,
    out array<BTClient_VRI.MapVoteItem> maps)
{
    local BTClient_VRI.MapVoteItem mapEntry, emptyEntry;
    local string firstMap, mapFile, nextMap;
    local int extension, i;

    firstMap = player.GetMapName(prefix, "", 0);
    mapFile = firstMap;
    while (mapFile != "") {
        mapEntry = emptyEntry;
        mapEntry.MapName = mapFile;
        extension = InStr(Caps(mapFile), ".UT2");
        if (extension != -1) {
            mapEntry.MapName = Left(mapFile, extension);
        }
        for (i = 0; i < maps.Length; ++i) {
            if (maps[i].MapName ~= mapEntry.MapName) {
                break;
            }
        }
        if (i == maps.Length && mapEntry.MapName != "") {
            mapEntry.VoteIndex = maps.Length;
            mapEntry.bEnabled = true;
            if (MRI != none) {
                MRI.OnGetLocalMapStats(mapEntry);
            }
            maps[maps.Length] = mapEntry;
        }

        nextMap = player.GetMapName(prefix, mapFile, 1);
        if (nextMap ~= firstMap || nextMap ~= mapFile) {
            break;
        }
        mapFile = nextMap;
    }
}

private function bool PlayLocalMap(string mapName)
{
    local PlayerController player;

    player = PlayerOwner();
    if (mapName == "" || player == none || player.Level.NetMode != NM_Standalone || player.Level.NextURL != "") {
        return false;
    }

    player.Level.ServerTravel(mapName, false);
    Controller.CloseAll(false, true);
    return true;
}

function bool PlaySelectedMap(GUIComponent sender)
{
    local BTClient_MapVoteMultiColumnList list;
    local BTClient_VRI.MapVoteItem mapEntry;

    if (!bLocalMaps) {
        SendVote(lb_MapListBox.List);
        return true;
    }

    list = BTClient_MapVoteMultiColumnList(lb_MapListBox.List);
    return list.GetRootMapEntry(list.GetSelectedMapIndex(), mapEntry) && PlayLocalMap(mapEntry.MapName);
}

private function int GetVoteModeIndex()
{
    local int modeIndex;

    if (MVRI == none || ComboGameType.GetIndex() < 0 || ComboGameType.GetExtra() == "") {
        return -1;
    }
    modeIndex = int(ComboGameType.GetExtra());
    if (modeIndex < 0 || modeIndex > MVRI.GameConfig.Length) {
        return -1;
    }
    return modeIndex;
}

function GameTypeChanged(GUIComponent sender)
{
    if (!bBrowserReady || bUpdatingCatalogControls || GetVoteModeIndex() < 0) {
        return;
    }

    SelectedCategoryId = 0;
    UpdateCatalogControls();
    BTClient_VRI(MVRI).OpenMapVoteCatalog(GetVoteModeIndex(), SelectedCategoryId);
    RefreshMapRows(true);
}

private function CategoryChanged(GUIComponent sender)
{
    local BTClient_VRI.MapVoteCategory category;

    if (bBrowserReady && !bUpdatingCatalogControls && GetVoteModeIndex() >= 0
        && BTGUI_MapVoteCategoryList(CategoryTabs.List).GetSelectedCategory(category)
        && category.Id != SelectedCategoryId) {
        SelectedCategoryId = category.Id;
        UpdateCategoryProgress();
        BTClient_VRI(MVRI).OpenMapVoteCatalog(GetVoteModeIndex(), SelectedCategoryId);
        RefreshMapRows(true);
    }
}

private function bool CanVoteForMap(int mapIndex)
{
    local BTClient_VRI.MapVoteItem mapEntry;
    local BTClient_VRI voteRI;
    local PlayerController player;

    voteRI = BTClient_VRI(MVRI);
    if (voteRI == none || !voteRI.GetMapVoteItem(mapIndex, mapEntry)) {
        return false;
    }
    player = PlayerOwner();
    return mapEntry.bEnabled
        || (player != none && player.PlayerReplicationInfo != none && player.PlayerReplicationInfo.bAdmin);
}

function bool RandomClicked(GUIComponent sender)
{
    local int modeIndex, i, eligibleCount, randomMapIndex;
    local BTClient_MapVoteMultiColumnList list;
    local BTClient_VRI.MapVoteItem mapEntry;

    list = BTClient_MapVoteMultiColumnList(lb_MapListBox.List);
    if (list.ItemCount == 0) {
        return false;
    }
    if (bLocalMaps) {
        randomMapIndex = list.MapVoteData[Rand(list.GetMatchingMapCount())];
        return list.GetRootMapEntry(randomMapIndex, mapEntry) && PlayLocalMap(mapEntry.MapName);
    }

    modeIndex = GetVoteModeIndex();
    if (modeIndex < 0) {
        return false;
    }

    for (i = 0; i < list.MapVoteData.Length; ++i) {
        if (CanVoteForMap(list.MapVoteData[i])) {
            ++eligibleCount;
            if (Rand(eligibleCount) == 0) {
                randomMapIndex = list.MapVoteData[i];
            }
        }
    }
    if (eligibleCount == 0) {
        PlayerOwner().ClientMessage(lmsgMapDisabled);
        return false;
    }
    return SubmitSelectedVote(randomMapIndex, modeIndex);
}

function InternalOnFilterChange(GUIComponent sender)
{
    if (bBrowserReady) {
        RefreshMapRows(true);
    }
}

private function RefreshMapRows(bool bReset, optional bool bRefreshCachedItems)
{
    local BTClient_MapVoteMultiColumnList list;
    local BTClient_VRI voteRI;
    local array<int> voteIndices;
    local int oldSelected, oldTop, row, topRow, modeIndex;
    local string oldSelectedName, oldTopName;
    local bool bRowsChanged;

    list = BTClient_MapVoteMultiColumnList(lb_MapListBox.List);
    oldSelected = list.GetSelectedMapIndex();
    oldSelectedName = list.GetSelectedMapName();
    oldTop = -1;
    if (list.Top > 0) {
        oldTop = list.GetMapIndexAtRow(list.Top);
        oldTopName = list.GetMapNameAtRow(list.Top);
    }
    list.OnChange = none;
    if (bLocalMaps) {
        list.FilterLocalList(MapNameFilter.GetText());
        bRowsChanged = true;
    } else {
        voteRI = BTClient_VRI(MVRI);
        modeIndex = GetVoteModeIndex();
        voteRI.GetMapVoteQueryIndices(modeIndex, SelectedCategoryId, voteIndices);
        bRowsChanged = list.UpdateOnlineList(voteRI, voteIndices, MapNameFilter.GetText(), bReset, bRefreshCachedItems);
    }

    if (bRowsChanged && list.ItemCount > 0) {
        row = Max(0, list.FindMapRow(oldSelected, oldSelectedName));
        topRow = Max(0, list.FindMapRow(oldTop, oldTopName));
        list.SetIndex(row);
        list.SetTopItem(topRow);
    }
    list.OnChange = MapSelectionChanged;
    if (bRowsChanged || bRefreshCachedItems || oldSelected == -1) {
        MapSelectionChanged(list);
    }
    UpdateMapListStatus(list);
}

private function UpdateMapListStatus(BTClient_MapVoteMultiColumnList list)
{
    local BTClient_VRI voteRI;
    local int modeIndex, total, received;
    local byte categoryId;
    local bool bComplete;

    EmptyMapsLabel.Caption = "No matching maps.";
    if (bLocalMaps) {
        total = list.GetLocalMapCount();
        bComplete = true;
    } else {
        voteRI = BTClient_VRI(MVRI);
        modeIndex = GetVoteModeIndex();
        categoryId = SelectedCategoryId;
        bComplete = voteRI.GetMapVoteQueryStatus(modeIndex, categoryId, received, total);
        if (!bComplete) {
            if (voteRI.GetMapVoteQueryError(modeIndex, categoryId)) {
                EmptyMapsLabel.Caption = "Unable to load maps. Reopen to retry.";
            } else if (modeIndex < 0) {
                EmptyMapsLabel.Caption = "Loading game modes...";
            } else if (total < 0) {
                EmptyMapsLabel.Caption = "Loading maps...";
            } else {
                EmptyMapsLabel.Caption = "Loading" @ received $ " / " $ total @ "maps...";
            }
        }
    }

    if (bComplete) {
        MapCountLabel.Caption = string(list.GetMatchingMapCount()) $ " / " $ total @ "MAPS";
    } else if (total >= 0) {
        MapCountLabel.Caption = string(list.GetMatchingMapCount()) @ "SHOWN  |" @ EmptyMapsLabel.Caption;
    } else {
        MapCountLabel.Caption = EmptyMapsLabel.Caption;
    }

    EmptyMapsLabel.SetVisibility(list.ItemCount == 0);
    if (bComplete && list.ItemCount > 0) {
        b_Random.EnableMe();
    } else {
        b_Random.DisableMe();
    }
}

function MapSelectionChanged(GUIComponent sender)
{
    local string mapName;
    local BTClient_MapVoteMultiColumnList list;
    local BTClient_VRI.MapVoteItem sublevel, hub;

    list = BTClient_MapVoteMultiColumnList(lb_MapListBox.List);
    mapName = list.GetSelectedMapName();
    if (list.IsSelectedSublevel() && list.GetSelectedMapEntry(sublevel) && list.GetRootMapEntry(sublevel.VoteIndex, hub)) {
        MapPanel.ShowMapDetails(hub.MapName, mapName, sublevel.DisplayName);
    } else {
        MapPanel.OnMapSelected(sender, mapName);
    }
    if (mapName != "" && (bLocalMaps || CanVoteForMap(list.GetSelectedMapIndex()))) {
        PlayButton.EnableMe();
    } else {
        PlayButton.DisableMe();
    }
    if (mapName != "" && Left(mapName, 1) != "*") {
        ViewRecordsButton.EnableMe();
    } else {
        ViewRecordsButton.DisableMe();
    }
}

final function bool GetEditableMapTierItem(int voteIndex, out BTClient_VRI.MapVoteItem item)
{
    local PlayerController player;
    local BTClient_VRI voteRI;

    voteRI = BTClient_VRI(MVRI);
    if (bLocalMaps || voteRI == none) {
        return false;
    }
    player = PlayerOwner();
    return player != none && player.PlayerReplicationInfo != none && player.PlayerReplicationInfo.bAdmin
        && voteRI.GetMapVoteItem(voteIndex, item) && !class'BTClient_VRI'.static.IsMapVoteOption(item.MapName);
}

final function OpenMapTierEditor(int voteIndex, string mapName)
{
    local BTClient_VRI.MapVoteItem item;
    local BTGUI_MapTierDialog dialog;

    if (!GetEditableMapTierItem(voteIndex, item) || item.MapName != mapName
        || !Controller.OpenMenu(string(class'BTGUI_MapTierDialog'))) {
        return;
    }
    dialog = BTGUI_MapTierDialog(Controller.TopPage());
    if (dialog != none) {
        dialog.Setup(BTClient_VRI(MVRI), item);
    }
}

function bool ViewSelectedMapRecords(GUIComponent sender)
{
    local BTGUI_RankingsMenu rankings;
    local string mapName;

    mapName = BTClient_MapVoteMultiColumnList(lb_MapListBox.List).GetSelectedMapName();
    if (mapName == "" || Left(mapName, 1) == "*" || !Controller.OpenMenu(string(class'BTGUI_RankingsMenu'))) {
        return false;
    }

    rankings = BTGUI_RankingsMenu(Controller.ActivePage);
    if (rankings != none) {
        rankings.ShowMapRecords(mapName);
    }
    return true;
}

function bool AlignBK(Canvas C)
{
    return false;
}

function bool MapListDblClick(GUIComponent sender)
{
    local BTClient_MapVoteMultiColumnList list;

    list = BTClient_MapVoteMultiColumnList(sender);
    if (list == none || !list.IsHubDisclosureClick()) {
        SendVote(sender);
    }
    return true;
}

function SendVote(GUIComponent sender)
{
    local int mapIndex, modeIndex;
    local MapVoteCountMultiColumnList voteList;

    if (bLocalMaps) {
        PlaySelectedMap(sender);
        return;
    }

    if (MVRI == none) {
        return;
    }
    if (sender == lb_VoteCountListBox.List || sender == lb_VoteCountListBox) {
        voteList = MapVoteCountMultiColumnList(lb_VoteCountListBox.List);
        if (voteList.Index < 0 || voteList.Index >= voteList.ItemCount) {
            return;
        }
        mapIndex = voteList.GetSelectedMapIndex();
        modeIndex = voteList.GetSelectedGameConfigIndex();
    } else {
        mapIndex = BTClient_MapVoteMultiColumnList(lb_MapListBox.List).GetSelectedMapIndex();
        modeIndex = GetVoteModeIndex();
    }
    SubmitSelectedVote(mapIndex, modeIndex);
}

private function bool SubmitSelectedVote(int mapIndex, int modeIndex)
{
    local BTClient_VRI voteRI;
    local BTGUI_MapVoteModeDialog dialog;
    local array<int> modes;

    if (mapIndex < 0 || modeIndex < 0 || modeIndex > MVRI.GameConfig.Length) {
        return false;
    }
    if (!CanVoteForMap(mapIndex)) {
        PlayerOwner().ClientMessage(lmsgMapDisabled);
        return false;
    }

    voteRI = BTClient_VRI(MVRI);
    if (modeIndex == MVRI.GameConfig.Length) {
        voteRI.GetMatchingVoteModes(mapIndex, modes);
        if (modes.Length == 0) {
            PlayerOwner().ClientMessage("No game mode is available for this map.");
            return false;
        }
        if (modes.Length > 1) {
            if (!Controller.OpenMenu(string(class'BTGUI_MapVoteModeDialog'))) {
                return false;
            }
            dialog = BTGUI_MapVoteModeDialog(Controller.TopPage());
            dialog.Setup(voteRI, mapIndex, modes);
            return true;
        }
        modeIndex = modes[0];
    }
    voteRI.SendNamedMapVote(mapIndex, modeIndex);
    return true;
}

defaultproperties
{
    bDrawFocusedLast=false
    Begin Object Class=BTGUI_SectionPanel Name=oWindowBackground
        HeaderHeight=0
        bUseGradient=true
        bDrawBorder=false
        BodyTint=(R=6,G=24,B=43,A=255)
        GradientTint=(R=14,G=43,B=64,A=255)
        WinLeft=0.0
        WinTop=0.0
        WinWidth=1.0
        WinHeight=1.0
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.05
    End Object
    WindowBackground=oWindowBackground

    CategoryModeIndex=-1
    i_FrameBG=none
    Background=Texture'BTScoreBoardBG'
    BackgroundRStyle=MSTY_Normal

    WinLeft=0.05
    WinTop=0.1
    WinWidth=0.9
    WinHeight=0.8
    DefaultLeft=0.05
    DefaultTop=0.10
    DefaultWidth=0.90
    DefaultHeight=0.80
    MinPageHeight=0.55
    MinPageWidth=0.70
    bAcceptsInput=true
    bMoveAllowed=true
    bResizeWidthAllowed=true
    bResizeHeightAllowed=true

    Begin Object Class=BTClient_MapVoteMultiColumnListBox Name=MapListBox
        WinWidth=1.0
        WinHeight=0.64
        WinLeft=0.0
        WinTop=0.060000
        bVisibleWhenEmpty=true
        bScaleToParent=True
        bBoundToParent=True
        FontScale=FNS_Small
        begin object class=BTClient_MultiColumnListHeader name=oHeader
            // BarStyleName=""
        end object
        Header=oHeader
    End Object
    lb_MapListBox=MapListBox

    begin object class=BTClient_MapPanel name=oMapInfo
        WinWidth=0.560000
        WinHeight=0.260500
        WinLeft=0.0
        WinTop=0.730000
        bScaleToParent=True
        bBoundToParent=True
    end object
    MapPanel=oMapInfo

    Begin Object Class=BTClient_MapVoteCountMultiColumnListBox Name=VoteCountListBox
        WinWidth=0.430000
        WinHeight=0.260500
        WinLeft=0.570000
        WinTop=0.73
        bVisibleWhenEmpty=true
        bScaleToParent=True
        bBoundToParent=True
        FontScale=FNS_Small
        HeaderColumnPerc(0)=0.30
        HeaderColumnPerc(1)=0.55
        HeaderColumnPerc(2)=0.15
        ColumnHeadings(0)="Mode"
        ColumnHeadings(1)="Map"
        ColumnHeadings(2)="Votes"
        begin object class=BTClient_MultiColumnListHeader name=oHeaderTwo
            FontScale=FNS_Small
        end object
        Header=oHeaderTwo
    End Object
    lb_VoteCountListBox=VoteCountListBox

    begin object Class=BTGUI_SearchEditBox name=oMapNameFilter
        WinTop=0.69
        WinHeight=0.035000
        WinWidth=0.565
        WinLeft=0.0
        bScaleToParent=True
        bBoundToParent=True
        OnChange=InternalOnFilterChange
        StyleName="BTEditBox"
    end object
    MapNameFilter=oMapNameFilter

    Begin Object class=BTGUI_ComboBox Name=GameTypeCombo
        WinWidth=0.245000
        WinHeight=0.035000
        WinLeft=0.650000
        WinTop=0.690000
        bScaleToParent=true
        bBoundToParent=true
        bIgnoreChangeWhenTyping=true
        bReadOnly=true
        FontScale=FNS_Small
        RenderWeight=0.90
        Hint="Game mode to vote for"
    End Object
    ComboGameType=GameTypeCombo
    co_Gametype=none

    Begin Object Class=BTGUI_SectionPanel Name=oCategoryFrame
        Caption="DIFFICULTY"
        bScaleToParent=true
        bBoundToParent=true
        bVisible=false
    End Object
    CategoryFrame=oCategoryFrame

    Begin Object Class=BTGUI_MapVoteCategoryListBox Name=oCategoryTabs
        bScaleToParent=true
        bBoundToParent=true
        bVisible=false
    End Object
    CategoryTabs=oCategoryTabs

    Begin Object Class=GUILabel Name=oCategoryProgressLabel
        TextAlign=TXTA_Left
        TextFont="UT2SmallFont"
        TextColor=(R=183,G=199,B=213,A=255)
        bScaleToParent=true
        bBoundToParent=true
        bVisible=false
    End Object
    CategoryProgressLabel=oCategoryProgressLabel

    Begin Object Class=GUIImage Name=oCategoryProgressTrack
        Image=Texture'Engine.WhiteTexture'
        ImageColor=(R=24,G=57,B=80,A=255)
        ImageStyle=ISTY_Stretched
        ImageRenderStyle=MSTY_Normal
        bScaleToParent=true
        bBoundToParent=true
        bVisible=false
        RenderWeight=0.4
    End Object
    CategoryProgressTrack=oCategoryProgressTrack

    Begin Object Class=GUIImage Name=oCategoryProgressFill
        Image=Texture'Engine.WhiteTexture'
        ImageColor=(R=44,G=203,B=144,A=255)
        ImageStyle=ISTY_Stretched
        ImageRenderStyle=MSTY_Normal
        bScaleToParent=true
        bBoundToParent=true
        bVisible=false
        RenderWeight=0.5
    End Object
    CategoryProgressFill=oCategoryProgressFill

    Begin Object class=GUIButton Name=oRandomButton
        WinWidth=0.100000
        WinHeight=0.035000
        WinLeft=0.90000
        WinTop=0.690000
        Caption="Random"
        FontScale=FNS_Small
        bScaleToParent=True
        bBoundToParent=true
        OnClick=RandomClicked
        StyleName="BTButton"
    End Object
    b_Random=oRandomButton

    Begin Object Class=GUILabel Name=oLocalMapCount
        WinLeft=0.027
        WinTop=0.909
        WinWidth=0.606
        WinHeight=0.047
        bScaleToParent=true
        bBoundToParent=true
        bVisible=false
        TextAlign=TXTA_Left
        TextFont="UT2SmallFont"
        TextColor=(R=218,G=231,B=244,A=255)
    End Object
    MapCountLabel=oLocalMapCount

    Begin Object Class=GUILabel Name=oLocalEmptyLabel
        Caption="No matching maps."
        WinLeft=0.027
        WinTop=0.49
        WinWidth=0.60
        WinHeight=0.052
        bScaleToParent=true
        bBoundToParent=true
        bVisible=false
        TextAlign=TXTA_Center
        TextFont="UT2SmallFont"
        TextColor=(R=181,G=204,B=221,A=255)
        RenderWeight=0.9
    End Object
    EmptyMapsLabel=oLocalEmptyLabel

    Begin Object Class=BTGUI_SectionPanel Name=oLocalMapListFrame
        Caption="MAPS"
        WinLeft=0.015
        WinTop=0.066
        WinWidth=0.63
        WinHeight=0.902
        bScaleToParent=true
        bBoundToParent=true
        bVisible=false
    End Object
    MapsFrame=oLocalMapListFrame

    Begin Object Class=BTGUI_SectionPanel Name=oLocalMapDetailsFrame
        Caption="MAP DETAILS"
        WinLeft=0.663
        WinTop=0.066
        WinWidth=0.322
        WinHeight=0.902
        bScaleToParent=true
        bBoundToParent=true
        bVisible=false
    End Object
    DetailsFrame=oLocalMapDetailsFrame

    Begin Object Class=BTGUI_SectionPanel Name=oVotesFrame
        Caption="LIVE VOTES"
        bScaleToParent=true
        bBoundToParent=true
        bVisible=false
    End Object
    VotesFrame=oVotesFrame

    Begin Object Class=GUILabel Name=oEmptyVotes
        Caption="No votes yet."
        TextAlign=TXTA_Center
        TextFont="UT2SmallFont"
        TextColor=(R=181,G=204,B=221,A=255)
        RenderWeight=0.9
        bScaleToParent=true
        bBoundToParent=true
        bVisible=false
    End Object
    EmptyVotesLabel=oEmptyVotes

    Begin Object Class=GUIButton Name=oPlayMap
        Caption="Play Map"
        FontScale=FNS_Small
        WinLeft=0.675
        WinTop=0.904
        WinWidth=0.181
        WinHeight=0.052
        bScaleToParent=true
        bBoundToParent=true
        bVisible=false
        StyleName="BTSecondaryButton"
        OnClick=PlaySelectedMap
    End Object
    PlayButton=oPlayMap

    Begin Object Class=GUIButton Name=oViewMapRecords
        Caption="Records"
        WinLeft=0.57
        WinTop=0.94
        WinWidth=0.43
        WinHeight=0.05
        bScaleToParent=true
        bBoundToParent=true
        StyleName="BTButton"
        FontScale=FNS_Small
        OnClick=ViewSelectedMapRecords
    End Object
    ViewRecordsButton=oViewMapRecords

    Begin Object Class=BTGUI_OutlineActionIcon Name=oViewRecordsIcon
        ActionIcon=OAI_RankedRecords
    End Object
    ViewRecordsIcon=oViewRecordsIcon

    f_Chat=none
    i_MapCountListBackground=none
    i_MapListBackground=none

    Begin Object Class=BTGUI_WindowHeader Name=TitleBar
        WinLeft=0.0
        WinWidth=1.0
        WinTop=0.0
        WinHeight=0.038
        RenderWeight=0.1
        FontScale=FNS_Large
        Justification=TXTA_Left
        TextIndent=4
        bUseTextHeight=false
        bAcceptsInput=True
        bBoundToParent=true
        bScaleToParent=true
        OnMousePressed=FloatingMousePressed
        OnMouseRelease=FloatingMouseRelease
        ScalingType=SCALE_X
        StyleName="BTHeader"
    End Object
    t_WindowTitle=TitleBar
}
