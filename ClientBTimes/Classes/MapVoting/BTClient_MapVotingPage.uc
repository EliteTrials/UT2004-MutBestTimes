//=============================================================================
// Copyright 2007-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTClient_MapVotingPage extends MapVotingPage;

var automated GUIButton b_Random;
var automated GUIEditBox MapNameFilter;
var automated BTClient_MapPanel MapPanel;

var automated BTGUI_ComboBox ComboGameType;
var private automated BTGUI_SectionPanel MapsFrame, DetailsFrame, VotesFrame;
var private automated GUILabel MapCountLabel, EmptyMapsLabel, EmptyVotesLabel;
var private automated GUIButton PlayButton, ViewRecordsButton;
var private automated BTGUI_OutlineActionIcon ViewRecordsIcon;
var private bool bLocalMaps, bBrowserReady;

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
    t_WindowTitle.SetCaption(WindowName);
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
    b_ExitButton = GUIButton(t_WindowTitle.AddComponent( "XInterface.GUIButton" ));
    b_ExitButton.Style = Controller.GetStyle( "BTCloseButton", t_WindowTitle.FontScale );
    b_ExitButton.OnClick = XButtonClicked;
    b_ExitButton.bNeverFocus=true;
    b_ExitButton.FocusInstead = t_WindowTitle;
    b_ExitButton.RenderWeight=1.0;
    b_ExitButton.bScaleToParent=false;
    b_ExitButton.bAutoShrink=false;
    b_ExitButton.OnPreDraw = SystemMenuPreDraw;
    b_ExitButton.Caption = "X";

    // Do not want OnClick() called from MousePressed()
    b_ExitButton.bRepeatClick = False;
}

function bool SystemMenuPreDraw(canvas Canvas)
{
    BackgroundColor = class'BTClient_Config'.static.FindSavedData().CTable;
    b_ExitButton.SetPosition(t_WindowTitle.ActualLeft() + t_WindowTitle.ActualWidth() - t_WindowTitle.ActualHeight(),
        t_WindowTitle.ActualTop(), t_WindowTitle.ActualHeight(), t_WindowTitle.ActualHeight(), true);
    return true;
}

function Free()
{
    if (BTClient_VRI(MVRI) != none && bBrowserReady) {
        BTClient_VRI(MVRI).OnReceiveMapInfo = none;
    }
    bBrowserReady = false;
    super.Free();
}

function InternalOnReceiveMapInfo(VotingHandler.MapVoteMapList mapInfo)
{
    local BTClient_MapVoteMultiColumnList list;
    local int modeIndex;

    modeIndex = GetVoteModeIndex();
    if (!bBrowserReady || modeIndex < 0) {
        return;
    }
    list = BTClient_MapVoteMultiColumnList(lb_MapListBox.List);
    list.AddOnlineMap(MVRI.MapList.Length - 1, modeIndex);
    if (MapPanel.SelectedMapName == "" && list.ItemCount > 0) {
        if (list.Index < 0) {
            list.SetIndex(0);
        }
        MapSelectionChanged(list);
    }
    UpdateMapListStatus(list);
}

// >> Ugly copy from MapVotingPage, necessary to add a few specific modifications to it!.
function InternalOnOpen()
{
    local int i, d;
    local BTClient_MapVoteMultiColumnList list;

    if (bBrowserReady) {
        return;
    }

    if (bLocalMaps) {
        OpenLocalMaps();
        return;
    }

    if( MVRI == none || (MVRI != none && !MVRI.bMapVote) )
    {
        Controller.OpenMenu("GUI2K4.GUI2K4QuestionPage");
        GUIQuestionPage(Controller.TopPage()).SetupQuestion(lmsgMapVotingDisabled, QBTN_Ok, QBTN_Ok);
        GUIQuestionPage(Controller.TopPage()).OnButtonClick = OnOkButtonClick;
        return;
    }

    if( MVRI.GameConfig.Length == 0 || MVRI.GameConfig.Length < MVRI.GameConfigCount )
    {
        Controller.OpenMenu("GUI2K4.GUI2K4QuestionPage");
        GUIQuestionPage( Controller.TopPage() ).SetupQuestion( lmsgReplicationNotFinished, QBTN_Ok, QBTN_Ok );
        GUIQuestionPage( Controller.TopPage() ).OnButtonClick = OnOkButtonClick;
        return;
    }

    for( i=0; i<MVRI.GameConfig.Length; i++ )
        ComboGameType.AddItem( MVRI.GameConfig[i].GameName, none, string(i));
    ComboGameType.List.SortList();

    // set starting gametype to current
    d = ComboGameType.List.FindExtra(string(MVRI.CurrentGameConfig));
    ComboGameType.SetIndex(Max(0, d));

    t_WindowTitle.Caption = t_WindowTitle.Caption@"("$lmsgMode[MVRI.Mode]$")";

    ConfigureBrowser(false);
    list = BTClient_MapVoteMultiColumnList(lb_MapListBox.List);
    list.VRI = MVRI;
    list.SortColumn = 1;
    list.SortDescending = false;
    MapVoteCountMultiColumnList(lb_VoteCountListBox.List).LoadList(MVRI);

    lb_VoteCountListBox.List.OnDblClick = MapListDblClick;
    lb_VoteCountListBox.List.bDropTarget = True;

    list.OnDblClick = MapListDblClick;
    list.bDropSource = true;
    ComboGameType.OnChange = GameTypeChanged;
    if (BTClient_VRI(MVRI) != none) {
        BTClient_VRI(MVRI).OnReceiveMapInfo = InternalOnReceiveMapInfo;
    }
    InternalOnFilterChange(MapNameFilter);
}

private function OpenLocalMaps()
{
    local PlayerController player;
    local BTClient_MutatorReplicationInfo MRI;
    local BTClient_MapVoteMultiColumnList list;
    local array<VotingHandler.MapVoteMapList> maps;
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
    list.LoadLocalList(maps);
    InternalOnFilterChange(MapNameFilter);
}

final function ConfigureBrowser(bool bOffline)
{
    bLocalMaps = bOffline;
    bBrowserReady = true;
    lb_VoteCountListBox.SetVisibility(!bLocalMaps);
    ComboGameType.SetVisibility(!bLocalMaps);
    VotesFrame.SetVisibility(!bLocalMaps);
    MapsFrame.SetVisibility(true);
    DetailsFrame.SetVisibility(true);
    MapCountLabel.SetVisibility(true);
    PlayButton.SetVisibility(true);
    if (!bLocalMaps) {
        PlayButton.Caption = "Vote";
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
    local float pageWidth, pageHeight, insetX, insetY;
    local float frameTop, frameBottom, listWidth, detailsLeft, detailsWidth;
    local float contentTop, controlHeight, listTop, bodyBottom, footerTop, footerHeight;
    local float listContentWidth, detailsContentWidth, playWidth, recordsWidth, gapY;
    local float detailsBottom, actionTop, voteTop, voteListTop, modeWidth;

    pageWidth = ActualWidth();
    pageHeight = ActualHeight();
    if (pageWidth <= 0.0 || pageHeight <= 0.0) {
        return;
    }

    insetX = FClamp(pageWidth*0.012, 8.0, 16.0)/pageWidth;
    insetY = insetX*pageWidth/pageHeight;
    gapY = insetY*0.75;
    frameTop = FMax(t_WindowTitle.WinHeight, t_WindowTitle.ActualHeight()/pageHeight) + insetY;
    frameBottom = 1.0 - insetY;
    listWidth = (1.0 - 3.0*insetX)*0.66;
    detailsLeft = listWidth + 2.0*insetX;
    detailsWidth = 1.0 - detailsLeft - insetX;
    detailsBottom = frameBottom;
    modeWidth = 0.0;
    if (!bLocalMaps) {
        detailsBottom = frameTop + (frameBottom - frameTop)*0.67;
        modeWidth = listWidth*0.30;
        voteTop = detailsBottom + gapY;
        voteListTop = voteTop + VotesFrame.HeaderHeight/pageHeight + insetY;
        VotesFrame.SetPosition(detailsLeft, voteTop, detailsWidth, frameBottom - voteTop);
        lb_VoteCountListBox.SetPosition(detailsLeft + insetX, voteListTop, detailsWidth - 2.0*insetX,
            FMax(0.0, frameBottom - insetY - voteListTop));
        EmptyVotesLabel.SetPosition(detailsLeft + insetX, (voteListTop + frameBottom)*0.5 - 12.0/pageHeight,
            detailsWidth - 2.0*insetX, 24.0/pageHeight);
        EmptyVotesLabel.SetVisibility(lb_VoteCountListBox.List.ItemCount == 0);
    }
    MapsFrame.SetPosition(insetX, frameTop, listWidth, frameBottom - frameTop);
    DetailsFrame.SetPosition(detailsLeft, frameTop, detailsWidth, detailsBottom - frameTop);

    contentTop = frameTop + MapsFrame.HeaderHeight/pageHeight + insetY;
    controlHeight = FClamp(pageHeight*0.038, 26.0, 40.0)/pageHeight;
    listTop = contentTop + controlHeight + gapY;
    footerHeight = FClamp((frameBottom - contentTop)*pageHeight*0.038, 26.0, 40.0)/pageHeight;
    footerTop = frameBottom - 0.05;
    bodyBottom = footerTop - gapY*0.5;
    listContentWidth = listWidth - 2.0*insetX;
    detailsContentWidth = detailsWidth - 2.0*insetX;

    MapNameFilter.SetPosition(2.0*insetX, contentTop, listContentWidth - modeWidth, controlHeight);
    if (!bLocalMaps) {
        ComboGameType.SetPosition(listWidth - modeWidth + insetX*2.0, contentTop, modeWidth - insetX*2.0, controlHeight);
    }
    lb_MapListBox.SetPosition(2.0*insetX, listTop, listContentWidth, FMax(0.0, bodyBottom - listTop));
    EmptyMapsLabel.SetPosition(2.0*insetX, (listTop + bodyBottom - controlHeight)*0.5, listContentWidth, controlHeight);
    MapCountLabel.SetPosition(2.0*insetX, footerTop, listContentWidth, 0.045);

    actionTop = detailsBottom - insetY - footerHeight;
    MapPanel.SetPosition(detailsLeft + insetX, contentTop, detailsContentWidth, FMax(0.0, actionTop - gapY - contentTop));
    playWidth = (detailsContentWidth - 2.0*insetX)*0.33;
    recordsWidth = (detailsContentWidth - 2.0*insetX)*0.42;
    PlayButton.SetPosition(detailsLeft + insetX, actionTop, playWidth, footerHeight);
    ViewRecordsButton.SetPosition(detailsLeft + 2.0*insetX + playWidth, actionTop, recordsWidth, footerHeight);
    b_Random.SetPosition(detailsLeft + 3.0*insetX + playWidth + recordsWidth, actionTop,
        detailsContentWidth - 2.0*insetX - playWidth - recordsWidth, footerHeight);
}

private function AddInstalledMaps(PlayerController player, BTClient_MutatorReplicationInfo MRI,
    string prefix, out array<VotingHandler.MapVoteMapList> maps)
{
    local VotingHandler.MapVoteMapList mapEntry;
    local string firstMap, mapFile, nextMap;
    local int extension, i;

    firstMap = player.GetMapName(prefix, "", 0);
    mapFile = firstMap;
    while (mapFile != "") {
        mapEntry.MapName = mapFile;
        extension = InStr(Caps(mapFile), ".UT2");
        if (extension != -1) {
            mapEntry.MapName = Left(mapFile, extension);
        }
        for (i = 0; i < maps.Length; ++i) {
            if (class'BTClient_MapVoteMultiColumnList'.static.ParseMapName(maps[i].MapName) ~= mapEntry.MapName) {
                break;
            }
        }
        if (i == maps.Length && mapEntry.MapName != "") {
            mapEntry.PlayCount = 0;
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
    if (!bLocalMaps) {
        SendVote(lb_MapListBox.List);
        return true;
    }

    return PlayLocalMap(BTClient_MapVoteMultiColumnList(lb_MapListBox.List).GetSelectedMapName());
}

private function int GetVoteModeIndex()
{
    local int modeIndex;

    if (MVRI == none || ComboGameType.GetIndex() < 0 || ComboGameType.GetExtra() == "") {
        return -1;
    }
    modeIndex = int(ComboGameType.GetExtra());
    if (modeIndex < 0 || modeIndex >= MVRI.GameConfig.Length) {
        return -1;
    }
    return modeIndex;
}

function GameTypeChanged(GUIComponent sender)
{
    InternalOnFilterChange(sender);
}

private function bool CanVoteForMap(int mapIndex)
{
    local PlayerController player;

    if (MVRI == none || mapIndex < 0 || mapIndex >= MVRI.MapList.Length) {
        return false;
    }
    player = PlayerOwner();
    return MVRI.MapList[mapIndex].bEnabled
        || (player != none && player.PlayerReplicationInfo != none && player.PlayerReplicationInfo.bAdmin);
}

function bool RandomClicked(GUIComponent sender)
{
    local int modeIndex, i, eligibleCount, randomMapIndex;
    local BTClient_MapVoteMultiColumnList list;

    list = BTClient_MapVoteMultiColumnList(lb_MapListBox.List);
    if (list.ItemCount == 0) {
        return false;
    }
    if (bLocalMaps) {
        return PlayLocalMap(list.GetMapNameAtRow(Rand(list.ItemCount)));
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
    MVRI.SendMapVote(randomMapIndex, modeIndex);
    return true;
}

function InternalOnFilterChange(GUIComponent sender)
{
    local BTClient_MapVoteMultiColumnList list;
    local int row, modeIndex;

    if (!bBrowserReady) {
        return;
    }
    if (!bLocalMaps) {
        modeIndex = GetVoteModeIndex();
        if (modeIndex < 0) {
            return;
        }
    }
    list = BTClient_MapVoteMultiColumnList(lb_MapListBox.List);
    list.OnChange = none;
    list.OnFilterVotingList(sender, MapNameFilter.GetText(), modeIndex);
    if (list.ItemCount > 0) {
        row = Max(0, list.FindMapRow(MapPanel.SelectedMapName));
        list.SetIndex(row);
        if (row > 0) {
            list.SetTopItem(row);
        }
    }
    list.OnChange = MapSelectionChanged;
    MapSelectionChanged(list);
    UpdateMapListStatus(list);
}

private function UpdateMapListStatus(BTClient_MapVoteMultiColumnList list)
{
    MapCountLabel.Caption = string(list.ItemCount) $ " / " $ list.GetSourceMapCount() @ "MAPS";
    EmptyMapsLabel.Caption = "No matching maps.";
    if (!bLocalMaps && MVRI != none && MVRI.MapList.Length < MVRI.MapCount) {
        MapCountLabel.Caption @= "| Receiving maps...";
        EmptyMapsLabel.Caption = "Receiving maps...";
    }
    EmptyMapsLabel.SetVisibility(list.ItemCount == 0);
    if (list.ItemCount > 0) {
        b_Random.EnableMe();
    } else {
        b_Random.DisableMe();
    }
}

function MapSelectionChanged(GUIComponent sender)
{
    local string mapName;
    local BTClient_MapVoteMultiColumnList list;

    list = BTClient_MapVoteMultiColumnList(lb_MapListBox.List);
    mapName = list.GetSelectedMapName();
    MapPanel.OnMapSelected(sender, mapName);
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
    if (sender == lb_VoteCountListBox.List) {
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
    if (mapIndex < 0 || modeIndex < 0 || modeIndex >= MVRI.GameConfig.Length) {
        return;
    }
    if (CanVoteForMap(mapIndex)) {
        MVRI.SendMapVote(mapIndex, modeIndex);
    } else {
        PlayerOwner().ClientMessage(lmsgMapDisabled);
    }
}

defaultproperties
{
    i_FrameBG=none
    Background=Texture'BTScoreBoardBG'
    BackgroundRStyle=MSTY_Normal

    WinLeft=0.05
    WinTop=0.1
    WinWidth=0.9
    WinHeight=0.8
    MinPageHeight=0.4
    MinPageWidth=0.8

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
        Hint="Game mode to vote for"
    End Object
    ComboGameType=GameTypeCombo
    co_Gametype=none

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
        StyleName="BTButton"
        OnClick=PlaySelectedMap
    End Object
    PlayButton=oPlayMap

    Begin Object Class=GUIButton Name=oViewMapRecords
        Caption="View Records"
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

    Begin Object Class=GUIHeader Name=TitleBar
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
        bNeverFocus=False
        bBoundToParent=true
        bScaleToParent=true
        OnMousePressed=FloatingMousePressed
        OnMouseRelease=FloatingMouseRelease
        ScalingType=SCALE_X
        StyleName="BTHeader"
    End Object
    t_WindowTitle=TitleBar
}
