// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_RecordRankingsScoreboard extends BTGUI_RankingsBase;

// Player's records or records from a map.
var private automated BTGUI_ComboBox SourceCombo;

var private BTGUI_ComboBox RankingsCombo;
var private automated BTGUI_ComboBox MapsQueryCombo;
var private automated BTGUI_ComboBox PlayersQueryCombo;

var private automated BTGUI_RecordRankingsMultiColumnListBox RankingsListBox;
var private automated BTGUI_Footer Footer;
var private bool bWaitingForReplication;
var private string LastSourceType;

delegate OnQueryPlayerRecord( coerce string mapId, coerce string playerId );
delegate OnQueryMap( coerce string mapId );

event Free()
{
    super.Free();
    RankingsCombo = none;
    LastSourceType = "";
}

event InitComponent( GUIController myController, GUIComponent myOwner )
{
	super.InitComponent( myController, myOwner );
    RankingsListBox.List.OnAdjustTop = InternalOnScroll;
    RankingsListBox.ContextMenu.OnSelect = InternalOnContext;
    RankingsListBox.List.OnChange = InternalOnRowSelectionChanged;
    RankingsListBox.List.OnClick = PingRankingClick;
    RankingsListBox.List.OnDblClick = InternalOnRowAction;

    if (SourceCombo.ItemCount() == 0) {
        SourceCombo.OnChange = none;
        SourceCombo.AddItem("Map");
        SourceCombo.AddItem("Player");
        SourceCombo.OnChange = InternalOnChangeSource;
    }
}

function Connect(BTClient_ClientReplication CRI)
{
    if (CRI.RecordsPRI != none) {
        RepReady(CRI.RecordsPRI);
    } else {
        RequestReplicationChannels(CRI);
    }
}

function Disconnect(BTClient_ClientReplication CRI)
{
    if (CRI.RecordsPRI != none) {
        CRI.RecordsPRI.OnRecordRankReceived = none;
        CRI.RecordsPRI.OnRecordRankUpdated = none;
        CRI.RecordsPRI.OnRecordRanksDone = none;
        CRI.RecordsPRI.OnRecordRanksCleared = none;
    }
    bWaitingForReplication = false;
}

function ShowPanel(bool bShow)
{
    super.ShowPanel(bShow);

    PlayersQueryCombo.SetVisibility( false );
    MapsQueryCombo.SetVisibility( false );
    if( RankingsCombo != none )
    {
        RankingsCombo.SetVisibility(bShow);
    }
}

private function RequestReplicationChannels(BTClient_ClientReplication CRI)
{
    bWaitingForReplication = true;
    SourceCombo.DisableMe();
    Footer.SetText("Connecting to records...");
    SetEmptyListText("Connecting to records...");
    CRI.ServerRequestRecordRanks(-1);
}

function RepReady(BTGUI_ScoreboardReplicationInfo repSource)
{
    local BTGUI_RecordRankingsReplicationInfo recordsPRI;
    local GUIMultiColumnList list;
    local bool bNotify;
    local int i;

    recordsPRI = BTGUI_RecordRankingsReplicationInfo(repSource);
    if (recordsPRI == none) {
        return;
    }

    recordsPRI.OnRecordRankReceived = InternalOnRecordRankReceived;
    recordsPRI.OnRecordRankUpdated = InternalOnRecordRankUpdated;
    recordsPRI.OnRecordRanksDone = InternalOnRecordRanksDone;
    recordsPRI.OnRecordRanksCleared = InternalOnRecordRanksCleared;
    bWaitingForReplication = false;
    CacheLevels();
    SyncRecordQuery(recordsPRI);

    list = RankingsListBox.List;
    if (list.ItemCount != recordsPRI.RecordRanks.Length) {
        bNotify = list.bNotify;
        list.bNotify = false;
        list.Clear();
        for (i = 0; i < recordsPRI.RecordRanks.Length; ++i) {
            list.AddedItem(i);
        }
        list.bNotify = bNotify;
    }
    list.NeedsSorting = true;
    UpdateRecordRanksStatus(recordsPRI);
    if (RunPendingRecordsQuery(recordsPRI)) {
        return;
    }

    if (recordsPRI.RecordRanks.Length == 0 || !RankingsListBox.MyScrollBar.bVisible) {
        QueryNextRecordRanks();
    }
}

private function CacheLevels()
{
    local BTClient_ClientReplication CRI;
    local BTClient_LevelReplication myLevel;
    local string mapName;

    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    if (CRI == none || CRI.MRI == none) {
        return;
    }
    MapsQueryCombo.OnChange = none;
    for( myLevel = CRI.MRI.BaseLevel; myLevel != none; myLevel = myLevel.NextLevel )
    {
        if( myLevel.GetLevelName() == "" )
        {
            Warn( "Tried to cache a level with an unitialized LevelName" @ myLevel.GetFullName( string(CRI.Outer.Name) ) );
            continue;
        }

        mapName = myLevel.GetFullName(string(CRI.Level.Outer.Name));
        if (MapsQueryCombo.FindIndex(mapName) == -1) {
            MapsQueryCombo.AddItem(mapName,, "map");
        }
    }
    MapsQueryCombo.OnChange = InternalOnChangeQuery;
}

private function QueryNextRecordRanks(optional bool bReset)
{
    local BTClient_ClientReplication CRI;
    local BTGUI_RecordRankingsReplicationInfo source;

    CRI = GetCRI(PlayerOwner().PlayerReplicationInfo);
    if (CRI == none || CRI.RecordsPRI == none || RankingsCombo == none) {
        Footer.SetText("Records service is not ready.");
        SetEmptyListText("Records service is not ready.");
        return;
    }

    source = CRI.RecordsPRI;
    if (source.bPagePending || (source.bAllRanksReceived && !bReset)) {
        return;
    }
    if (bReset) {
        source.RecordsQuery = RankingsCombo.GetText();
        RankingsListBox.List.SetIndex(0);
    }

    source.QueryNextRecordRanks(bReset);
    UpdateRecordRanksStatus(source);
}

private function string GetResultNoun(string source)
{
    if (source ~= "Levels")
        return "levels";

    return "records";
}

protected function InternalOnChangeSource(GUIComponent sender)
{
    local BTClient_ClientReplication CRI;
    local string source, query;

    CRI = GetCRI(PlayerOwner().PlayerReplicationInfo);
    if (CRI == none || CRI.RecordsPRI == none) {
        return;
    }
    if (CRI.RecordsPRI.bPagePending) {
        SyncRecordQuery(CRI.RecordsPRI);
        return;
    }

    source = SourceCombo.GetText();
    if (source == "Player") {
        query = PlayersQueryCombo.GetText();
        if (query == "") {
            query = string(CRI.PlayerId);
        }
    } else {
        query = MapsQueryCombo.GetText();
        if (query == "") {
            query = string(CRI.Level.Outer.Name);
        }
    }

    QueryRecords(source, query);
}

private function UpdateSourceType(string source)
{
    if (LastSourceType == source) {
        return;
    }

    LastSourceType = source;
    RankingsListBox.List.InitColumnPerc = class'BTGUI_RecordRankingsMultiColumnList'.default.InitColumnPerc;
    switch (source)
    {
        case "Map":
            RankingsCombo = MapsQueryCombo;
            RankingsListBox.List.ColumnHeadings = class'BTGUI_RecordRankingsMultiColumnListBox'.default.ColumnHeadings;
            RankingsListBox.List.SortColumn = 3; // Time
            RankingsListBox.List.SortDescending = false;
            RankingsListBox.List.ColumnHeadings[2] = "Player";
            break;

        case "Player":
            RankingsCombo = PlayersQueryCombo;
            RankingsListBox.List.ColumnHeadings = class'BTGUI_RecordRankingsMultiColumnListBox'.default.ColumnHeadings;
            RankingsListBox.List.SortColumn = 1; // Rating
            RankingsListBox.List.SortDescending = false;
            RankingsListBox.List.ColumnHeadings[2] = "Map";
            break;

        case "Levels":
            RankingsCombo = MapsQueryCombo;
            RankingsListBox.List.ColumnHeadings = class'BTGUI_RecordRankingsMultiColumnListBox'.default.ColumnHeadings;
            RankingsListBox.List.SortColumn = 0; // #MapId
            RankingsListBox.List.SortDescending = false;
            RankingsListBox.List.ColumnHeadings[1] = "Rating";
            RankingsListBox.List.ColumnHeadings[2] = "Level";
            RankingsListBox.List.ColumnHeadings[3] = "Average Time";
            RankingsListBox.List.InitColumnPerc[2] = 0.445;
            RankingsListBox.List.InitColumnPerc[3] = 0.205;
            break;
    }
    RankingsListBox.HeaderColumnPerc = RankingsListBox.List.InitColumnPerc;
    // Let the list initialize its columns after its parent has laid it out.
    RankingsListBox.List.bInit = true;
}

private function ChangeRankingSource(BTGUI_RecordRankingsReplicationInfo recordsPRI, string source)
{
    if (RankingsCombo != none) {
        RankingsCombo.SetVisibility(false);
    }

    UpdateSourceType(source);
    recordsPRI.RecordsSource = source;

    SourceCombo.OnChange = none;
    SourceCombo.SetText(source);
    SourceCombo.OnChange = InternalOnChangeSource;
    RankingsCombo.SetVisibility(bVisible);
}

function QueryPlayerRecords(string playerId)
{
    QueryRecords("Player", playerId);
}

function QueryMapRecords(string mapName)
{
    QueryRecords("Map", mapName);
}

private function bool RunPendingRecordsQuery(BTGUI_RecordRankingsReplicationInfo recordsPRI)
{
    local BTClient_ClientReplication CRI;
    local string source, query;

    CRI = recordsPRI.CRI;
    if (CRI == none || CRI.PendingRecordsQuery == "" || recordsPRI.bPagePending) {
        return false;
    }

    source = CRI.PendingRecordsSource;
    query = CRI.PendingRecordsQuery;
    CRI.PendingRecordsSource = "";
    CRI.PendingRecordsQuery = "";
    QueryRecords(source, query);

    return true;
}

private function QueryRecords(string source, string query)
{
    local BTClient_ClientReplication CRI;

    if (query == "") {
        return;
    }

    CRI = GetCRI(PlayerOwner().PlayerReplicationInfo);
    if (CRI == none) {
        return;
    }

    if (CRI.RecordsPRI == none || bWaitingForReplication || CRI.RecordsPRI.bPagePending) {
        CRI.PendingRecordsSource = source;
        CRI.PendingRecordsQuery = query;
        if (CRI.RecordsPRI == none && !bWaitingForReplication) {
            RequestReplicationChannels(CRI);
        }
        return;
    }

    ChangeRankingSource(CRI.RecordsPRI, source);
    RankingsCombo.OnChange = none;
    RankingsCombo.SetText(query);
    RankingsCombo.OnChange = InternalOnChangeQuery;
    InternalOnChangeQuery(RankingsCombo);
}

protected function InternalOnChangeQuery(GUIComponent sender)
{
    local BTClient_ClientReplication CRI;

    CRI = GetCRI(PlayerOwner().PlayerReplicationInfo);
    if (CRI == none || CRI.RecordsPRI == none || CRI.RecordsPRI.bPagePending) {
        return;
    }

    RankingsListBox.List.Clear();
    CRI.RecordsPRI.RecordRanks.Length = 0;
    QueryNextRecordRanks(true);
}

protected function InternalOnRecordRankReceived(int index, BTGUI_RecordRankingsReplicationInfo source)
{
    if (LastSourceType != source.RecordsSource) {
        SyncRecordQuery(source);
    }
    RankingsListBox.List.AddedItem(index);
    UpdateRecordRanksStatus(source, true);
}

protected function InternalOnRecordRankUpdated(
    int index,
    BTGUI_RecordRankingsReplicationInfo source,
    optional bool bRemoved)
{
    if (bRemoved) {
        if (index < RankingsListBox.List.ItemCount) {
            RankingsListBox.List.RemovedItem(index);
        }
        UpdateRecordRanksStatus(source, true);
    } else {
        RankingsListBox.List.UpdatedItem(index);
    }
}

private function SyncRecordQuery(BTGUI_RecordRankingsReplicationInfo source)
{
    local string sourceLabel;

    UpdateSourceType(source.RecordsSource);
    sourceLabel = source.RecordsSource;
    if (sourceLabel == "Levels") {
        sourceLabel = "Map";
    }
    SourceCombo.OnChange = none;
    SourceCombo.SetText(sourceLabel);
    SourceCombo.OnChange = InternalOnChangeSource;

    MapsQueryCombo.SetVisibility(bVisible && RankingsCombo == MapsQueryCombo);
    PlayersQueryCombo.SetVisibility(bVisible && RankingsCombo == PlayersQueryCombo);
    RankingsCombo.OnChange = none;
    if (source.RecordsQuery != "" && RankingsCombo.FindIndex(source.RecordsQuery) == -1) {
        RankingsCombo.AddItem(source.RecordsQuery);
    }
    RankingsCombo.SetText(source.RecordsQuery);
    RankingsCombo.OnChange = InternalOnChangeQuery;
}

private function UpdateRecordRanksStatus(BTGUI_RecordRankingsReplicationInfo source, optional bool bKeepControls)
{
    local int resultCount;
    local string status, emptyReason;

    resultCount = source.RecordRanks.Length;
    if (source.TotalRecords >= 0) {
        status = resultCount @ "/" @ source.TotalRecords @ GetResultNoun(source.RecordsSource);
    } else {
        status = "Loading records...";
    }
    if (source.RatingStatus != "") {
        status $= "   |   " $ source.RatingStatus;
    }
    if (resultCount == 0) {
        if (source.bAllRanksReceived) {
            emptyReason = source.EmptyReason;
            if (emptyReason == "") {
                emptyReason = "No results for this query.";
            }
        } else {
            emptyReason = "Loading records...";
        }
    }
    Footer.SetText(status);
    SetEmptyListText(emptyReason);
    if (!bKeepControls) {
        if (source.bPagePending) {
            SourceCombo.DisableMe();
            RankingsCombo.DisableMe();
        } else {
            SourceCombo.EnableMe();
            RankingsCombo.EnableMe();
        }
    }
}

protected function InternalOnRecordRanksDone(BTGUI_RecordRankingsReplicationInfo source, bool bAll)
{
    SyncRecordQuery(source);
    UpdateRecordRanksStatus(source);
    if (RunPendingRecordsQuery(source)) {
        return;
    }

    RankingsListBox.List.NeedsSorting = true;
}

protected function InternalOnRecordRanksCleared(BTGUI_RecordRankingsReplicationInfo source)
{
    RankingsListBox.List.Clear();
    QueryNextRecordRanks(true);
}

protected function InternalOnScroll(GUIComponent sender)
{
    local GUIListBase list;

    list = RankingsListBox.List;
    if (sender == list && list.Top > 0 && list.ItemsPerPage > 0
        && list.Top + list.ItemsPerPage >= list.ItemCount) {
        QueryNextRecordRanks();
    }
}

protected function InternalOnContext( GUIContextMenu sender, int clickIndex )
{
    local BTClient_ClientReplication CRI;
    local int itemIndex;

    if (clickIndex >= 0 && clickIndex < sender.ContextItems.Length) {
        if (sender.ContextItems[clickIndex] == "View Discord Profile") {
            class'BTClient_DiscordLinkReplication'.static.OpenDiscordProfile(PlayerOwner(), RankingsListBox.ContextDiscordId);
            return;
        }
        if (sender.ContextItems[clickIndex] == RankingsListBox.EraseRecordName) {
            ErasePlayerRecord(RankingsListBox.List.CurrentListId());
            return;
        }
    }
    if (HandleRankingPing(sender, clickIndex, RankingsListBox.List)) {
        return;
    }
    CRI = GetCRI(PlayerOwner().PlayerReplicationInfo);
    itemIndex = RankingsListBox.List.CurrentListId();
    if (!IsValidRecordIndex(CRI, itemIndex)) {
        return;
    }

    if (CRI.RecordsPRI.RecordsSource == "Levels") {
        if (clickIndex == 0) {
            ViewMap(itemIndex);
        }
        return;
    }

    switch( clickIndex )
    {
        // Record
        case 0:
            ViewPlayerRecord( RankingsListBox.List.CurrentListId() );
            break;

        // Player
        case 1:
            ViewPlayer( RankingsListBox.List.CurrentListId() );
            break;

    }
}

protected function InternalOnRowSelectionChanged(GUIComponent sender)
{
    local BTClient_ClientReplication CRI;
    local int itemIndex;

    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    itemIndex = RankingsListBox.List.CurrentListId();
    if (!IsValidRecordIndex(CRI, itemIndex)) {
        return;
    }

    if( CRI.RecordsPRI.RecordsSource == "Levels" )
    {
        ViewMap(itemIndex);
        return;
    }

    ViewPlayerRecord(itemIndex);
}

protected function bool InternalOnRowAction(GUIComponent sender)
{
    local BTClient_ClientReplication CRI;
    local int itemIndex;

    if (Controller.ShiftPressed) {
        return true;
    }
    CRI = GetCRI(PlayerOwner().PlayerReplicationInfo);
    itemIndex = RankingsListBox.List.CurrentListId();
    if (!IsValidRecordIndex(CRI, itemIndex) || CRI.RecordsPRI.bPagePending) {
        return false;
    }

    switch (CRI.RecordsPRI.RecordsSource) {
        case "Levels":
            QueryMapRecords(string(CRI.RecordsPRI.RecordRanks[itemIndex].RankId));
            break;
        case "Player":
            QueryMapRecords(CRI.RecordsPRI.RecordRanks[itemIndex].Name);
            break;
        case "Map":
            QueryPlayerRecords(string(CRI.RecordsPRI.RecordRanks[itemIndex].PlayerId));
            break;
        default:
            ViewPlayer(itemIndex);
            break;
    }

    return false;
}

private function ViewMap(int itemIndex)
{
    local BTClient_ClientReplication CRI;
    local string mapId;

    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    if (!IsValidRecordIndex(CRI, itemIndex)) {
        return;
    }
    mapId = GetItemMapId(itemIndex);
    if (mapId == "" || mapId == "0") {
        return;
    }
    OnQueryMap(mapId);
}

private function ViewPlayerRecord( int itemIndex )
{
    local BTClient_ClientReplication CRI;

    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    if (!IsValidRecordIndex(CRI, itemIndex)
        || CRI.RecordsPRI.RecordRanks[itemIndex].PlayerId <= 0) {
        return;
    }
    OnQueryPlayerRecord( GetItemMapId( itemIndex ), CRI.RecordsPRI.RecordRanks[itemIndex].PlayerId );
}

private function ViewPlayer( int itemIndex )
{
    local BTClient_ClientReplication CRI;

    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    if (!IsValidRecordIndex(CRI, itemIndex)
        || CRI.RecordsPRI.RecordRanks[itemIndex].PlayerId <= 0) {
        return;
    }
    OnQueryPlayer( CRI.RecordsPRI.RecordRanks[itemIndex].PlayerId );
}

private function ErasePlayerRecord( int itemIndex )
{
    local BTClient_ClientReplication CRI;
    local string playerId, mapId;

    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    if (!IsValidRecordIndex(CRI, itemIndex)
        || CRI.RecordsPRI.RecordsSource == "Levels"
        || CRI.RecordsPRI.RecordRanks[itemIndex].PlayerId <= 0) {
        return;
    }
    playerId = string(CRI.RecordsPRI.RecordRanks[itemIndex].PlayerId);
    mapId = GetItemMapId( itemIndex );
    if (mapId == "" || mapId == "0") {
        return;
    }
    PlayerOwner().ConsoleCommand( "BT ErasePlayerRecord" @ playerId @ mapId );
}

private function bool IsValidRecordIndex(BTClient_ClientReplication CRI, int itemIndex)
{
    return CRI != none && CRI.RecordsPRI != none
        && itemIndex >= 0 && itemIndex < CRI.RecordsPRI.RecordRanks.Length;
}

final function string GetItemMapId( int itemIndex )
{
    local BTClient_ClientReplication CRI;
    local string mapId;

    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    if (!IsValidRecordIndex(CRI, itemIndex)) {
        return "";
    }
    switch( CRI.RecordsPRI.RecordsSource )
    {
        case "map":
            mapId = string(CRI.RecordsPRI.RecordsSourceId);
            break;

        case "player":
            // Delete by map name matching instead, FIXME: Replicate a safe mapId per record?
            mapId = CRI.RecordsPRI.RecordRanks[itemIndex].Name;
            break;

        case "Levels":
            mapId = string(CRI.RecordsPRI.RecordRanks[itemIndex].RankId);
            break;
    }
    return mapId;
}

function bool InternalOnPreDrawLayout(Canvas C)
{
    local bool bHandled;

    bHandled = super.InternalOnPreDrawLayout(C);
    LayoutStatusFooter(RankingsListBox, Footer);
    if (RankingsListBox.List.ItemCount > 0
        && RankingsListBox.List.ItemCount <= RankingsListBox.List.ItemsPerPage) {
        QueryNextRecordRanks();
    }
    return bHandled;
}

defaultproperties
{
    Begin Object class=BTGUI_ComboBox Name=oSourceCombo
        WinWidth=0.15
        WinHeight=0.05
        WinLeft=0.0
        WinTop=0.01
        bScaleToParent=true
        bBoundToParent=true
        FontScale=FNS_Small
        bIgnoreChangeWhenTyping=true
        bReadOnly=true
        OnChange=InternalOnChangeSource
    End Object
    SourceCombo=oSourceCombo

    Begin Object class=BTGUI_ComboBox Name=oMapsComboBox
        WinWidth=0.84
        WinHeight=0.05
        WinLeft=0.16
        WinTop=0.01
        bScaleToParent=true
        bBoundToParent=true
        bVisible=false
        FontScale=FNS_Small
        bIgnoreChangeWhenTyping=true
        OnChange=InternalOnChangeQuery
    End Object
    MapsQueryCombo=oMapsComboBox

    Begin Object class=BTGUI_ComboBox Name=oPlayersComboBox
        WinWidth=0.84
        WinHeight=0.05
        WinLeft=0.16
        WinTop=0.01
        bScaleToParent=true
        bBoundToParent=true
        bVisible=false
        FontScale=FNS_Small
        bIgnoreChangeWhenTyping=true
        OnChange=InternalOnChangeQuery
    End Object
    PlayersQueryCombo=oPlayersComboBox

    Begin Object Class=BTGUI_RecordRankingsMultiColumnListBox Name=ItemsListBox
        WinWidth=1.0
        WinHeight=0.855
        WinLeft=0.0
        WinTop=0.07
        bVisibleWhenEmpty=true
        bScaleToParent=True
        bBoundToParent=True
        FontScale=FNS_Small
    End Object
    RankingsListBox=ItemsListBox

    Begin Object Class=BTGUI_Footer Name=oFooter
        WinWidth=1.0
        WinHeight=0.05
        WinLeft=0.0
        WinTop=0.935
        bScaleToParent=True
        bBoundToParent=True
    End Object
    Footer=oFooter
}
