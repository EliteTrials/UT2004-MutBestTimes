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
var private bool bRecordRankRequestPending;
var private string LastSourceType;
var private string PendingPlayerQuery;

delegate OnQueryPlayerRecord( coerce string mapId, coerce string playerId );
delegate OnQueryMap( coerce string mapId );

event Free()
{
    super.Free();
    RankingsCombo = none;
}

event InitComponent( GUIController myController, GUIComponent myOwner )
{
	super.InitComponent( myController, myOwner );
	RankingsListBox.MyScrollBar.PositionChanged = InternalOnScroll;
    RankingsListBox.ContextMenu.OnSelect = InternalOnContext;
    RankingsListBox.List.OnChange = InternalOnRowSelectionChanged;
    RankingsListBox.List.OnDblClick = InternalOnRowAction;

    SourceCombo.OnChange = none;
    SourceCombo.AddItem( "Map" );
    SourceCombo.AddItem( "Player" );
    SourceCombo.OnChange = InternalOnChangeSource;
}

event Opened( GUIComponent sender )
{
    local BTClient_ClientReplication CRI;

    super.Opened( sender );
    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    if( CRI == none )
        return;

    if( CRI.RecordsPRI == none && !bWaitingForReplication )
    {
        bWaitingForReplication = true;
        RequestReplicationChannels();
    }
}

function ShowPanel(bool bShow)
{
    super.ShowPanel(bShow);

    PlayersQueryCombo.SetVisibility( false );
    MapsQueryCombo.SetVisibility( false );
    if( RankingsCombo != none )
    {
        RankingsCombo.SetVisibility( true );
    }
}

private function RequestReplicationChannels()
{
    local BTClient_ClientReplication CRI;

    SourceCombo.DisableMe();

    // bWaitingForReplication = true;
    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    CRI.ServerRequestRecordRanks( -1 ); // This will request our replication channel(s)
}

// Wait for the ready event, before we request ranks.
function RepReady( BTGUI_ScoreboardReplicationInfo repSource )
{
	local BTGUI_RecordRankingsReplicationInfo recordsPRI;
    local string playerQueryToRun;

    recordsPRI = BTGUI_RecordRankingsReplicationInfo(repSource);
    if( recordsPRI == none )
        return;

	// Start receiving updates.
    recordsPRI.OnRecordRankReceived = InternalOnRecordRankReceived;
	recordsPRI.OnRecordRankUpdated = InternalOnRecordRankUpdated;
	recordsPRI.OnRecordRanksDone = InternalOnRecordRanksDone;
    recordsPRI.OnRecordRanksCleared = InternalOnRecordRanksCleared;

    Log( "rep ready with"
        @ "server query:" @ recordsPRI.RecordsQuery
        @ "source:" @ recordsPRI.RecordsSource
    );
    SourceCombo.EnableMe();
    SourceCombo.SetText( recordsPRI.RecordsSource ); // not triggering OnChange???
    // HACK: OnChange is not triggered by SetText because "Levels" is not added as an item.
    if( recordsPRI.RecordsSource ~= "Levels" )
    {
        SourceCombo.OnChange( SourceCombo );
    }
    bWaitingForReplication = false;
    CacheLevels();

    if (PendingPlayerQuery != "")
    {
        playerQueryToRun = PendingPlayerQuery;
        PendingPlayerQuery = "";
        QueryPlayerRecords(playerQueryToRun);
    }
}

private function CacheLevels()
{
    local BTClient_ClientReplication CRI;
    local BTClient_LevelReplication myLevel;

    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    MapsQueryCombo.OnChange = none;
    for( myLevel = CRI.MRI.BaseLevel; myLevel != none; myLevel = myLevel.NextLevel )
    {
        if( myLevel.GetLevelName() == "" )
        {
            Warn( "Tried to cache a level with an unitialized LevelName" @ myLevel.GetFullName( string(CRI.Outer.Name) ) );
            continue;
        }

        MapsQueryCombo.AddItem( myLevel.GetFullName( string(CRI.Level.Outer.Name) ),, "map" );
    }
    MapsQueryCombo.OnChange = InternalOnChangeQuery;
}

private function QueryNextRecordRanks( optional bool bReset )
{
	local BTClient_ClientReplication CRI;
    local string resultNoun;

    if( bIsQuerying || bRecordRankRequestPending )
    	return;

    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    if (CRI == none || CRI.RecordsPRI == none)
    {
        Footer.SetText("Records service is not ready.");
        return;
    }

    bIsQuerying = true;
    bRecordRankRequestPending = true;
    RankingsCombo.DisableMe();
    SourceCombo.DisableMe();

    resultNoun = GetResultNoun(CRI.RecordsPRI.RecordsSource);
    if( bReset )
    {
        RankingsListBox.List.SetIndex( 0 );
    }

    if( bReset )
    {
        CRI.RecordsPRI.RecordsQuery = RankingsCombo.GetText();
    }
    CRI.RecordsPRI.QueryNextRecordRanks( bReset );
	Log("Querying next ranks"
        @ "is querying:" @ bIsQuerying
        @ "is reset:" @ bReset
        @ "server query:" @ CRI.RecordsPRI.RecordsQuery
    );
    if (bReset)
        Footer.SetText("Searching" @ resultNoun @ "...");
    else
        Footer.SetText("Loading more" @ resultNoun @ "...");
}

private function string GetResultNoun(string source)
{
    if (source ~= "Levels")
        return "levels";

    return "records";
}

protected function InternalOnChangeSource( GUIComponent sender )
{
    local BTClient_ClientReplication CRI;
    local string source;

    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    if (bRecordRankRequestPending)
    {
        SourceCombo.OnChange = none;
        SourceCombo.SetText(CRI.RecordsPRI.RecordsSource);
        SourceCombo.OnChange = InternalOnChangeSource;
        return;
    }

    Log("Source changed by" @ sender);
    if( RankingsCombo != none )
    {
        RankingsCombo.SetVisibility( false );
    }
    source = SourceCombo.GetText();
    // Net hack
    if( CRI.RecordsPRI.RecordsSource == "Levels" && source == "Map" )
    {
        source = "Levels";
    }
    UpdateSourceType( source );
    LastSourceType = CRI.RecordsPRI.RecordsSource;
    CRI.RecordsPRI.RecordsSource = source;
    RankingsCombo.SetVisibility( true );
    if( RankingsCombo.GetText() == "" )
    {
        if( RankingsCombo == MapsQueryCombo )
        {
            RankingsCombo.SetText( CRI.RecordsPRI.RecordsQuery );
        }
        else if( RankingsCombo == PlayersQueryCombo )
        {
            RankingsCombo.SetText( string(CRI.PlayerId) );
        }
    }
    RankingsCombo.OnChange( sender );
}

// Update the current set combo source and if necessary update the haders to reflect the correct source.
private function UpdateSourceType( string source )
{
    switch (source)
    {
        case "Map":
            RankingsCombo = MapsQueryCombo;
            if( LastSourceType == source ) // don't add to top, need to at least change the RankingsCombo reference.
                return;
            RankingsListBox.List.ColumnHeadings = class'BTGUI_RecordRankingsMultiColumnListBox'.default.ColumnHeadings;
            RankingsListBox.List.SortColumn = 3; // Time
            RankingsListBox.List.SortDescending = false;
            RankingsListBox.List.ColumnHeadings[2] = "Player";
            break;

        case "Player":
            RankingsCombo = PlayersQueryCombo;
            if( LastSourceType == source )
                return;
            RankingsListBox.List.ColumnHeadings = class'BTGUI_RecordRankingsMultiColumnListBox'.default.ColumnHeadings;
            RankingsListBox.List.SortColumn = 1; // Rating
            RankingsListBox.List.SortDescending = false;
            RankingsListBox.List.ColumnHeadings[2] = "Map";
            break;

        case "Levels":
            RankingsCombo = MapsQueryCombo;
            if( LastSourceType == source )
                return;
            RankingsListBox.List.ColumnHeadings = class'BTGUI_RecordRankingsMultiColumnListBox'.default.ColumnHeadings;
            RankingsListBox.List.SortColumn = 0; // #MapId
            RankingsListBox.List.SortDescending = false;
            RankingsListBox.List.ColumnHeadings[1] = "Rating";
            RankingsListBox.List.ColumnHeadings[2] = "Level";
            RankingsListBox.List.ColumnHeadings[3] = "Average Time";
            break;
    }
}

private function bool ChangeRankingSource( string source )
{
    local BTClient_ClientReplication CRI;

    if (bRecordRankRequestPending)
        return false;

    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    if( RankingsCombo != none )
    {
        RankingsCombo.SetVisibility( false );
    }

    LastSourceType = CRI.RecordsPRI.RecordsSource;
    UpdateSourceType( source );
    CRI.RecordsPRI.RecordsSource = source;

    SourceCombo.OnChange = none;
    SourceCombo.SetText( source );
    SourceCombo.OnChange = InternalOnChangeSource;
    RankingsCombo.SetVisibility( true );

    return true;
}

function QueryPlayerRecords(string playerId)
{
    local BTClient_ClientReplication CRI;

    if (playerId == "")
        return;

    CRI = GetCRI(PlayerOwner().PlayerReplicationInfo);
    if (CRI == none)
    {
        Warn("Cannot query player records without client replication");
        return;
    }

    if (bRecordRankRequestPending)
    {
        PendingPlayerQuery = playerId;
        return;
    }

    if (CRI.RecordsPRI == none || bWaitingForReplication)
    {
        PendingPlayerQuery = playerId;
        if (!bWaitingForReplication)
        {
            bWaitingForReplication = true;
            RequestReplicationChannels();
        }
        return;
    }

    if (!ChangeRankingSource("Player"))
        return;

    PlayersQueryCombo.SetText(playerId);
    PlayersQueryCombo.OnChange(PlayersQueryCombo);
}

protected function InternalOnChangeQuery( GUIComponent sender )
{
	local BTClient_ClientReplication CRI;
	local BTGUI_RecordRankingsMultiColumnList list;

    Log("Query changed by" @ sender);
    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    Log("InternalOnChangeQuery"
        @ "is querying:" @ bIsQuerying
        @ "server query:" @ CRI.RecordsPRI.RecordsQuery
        @ "combo query:" @ RankingsCombo.GetText()
    );
    bIsQuerying = false; // renable querying

    // TODO:
	list = BTGUI_RecordRankingsMultiColumnList(RankingsListBox.List);
	// list.Ranks = CRI.RecordsPRI.RecordRanks;
	list.Clear();

	CRI.RecordsPRI.RecordRanks.Length = 0;
    QueryNextRecordRanks( true );
}

protected function InternalOnRecordRankReceived( int index, BTGUI_RecordRankingsReplicationInfo source )
{
	local BTGUI_RecordRankingsMultiColumnList list;

	// Log("Received a rank packet");
	list = BTGUI_RecordRankingsMultiColumnList(RankingsListBox.List);
	list.AddedItem();
}

protected function InternalOnRecordRankUpdated( int index, BTGUI_RecordRankingsReplicationInfo source, optional bool bRemoved )
{
    if( bRemoved )
    {
        RankingsListBox.List.RemovedItem( index );
    }
    else
    {
        RankingsListBox.List.UpdatedItem( index );
    }
}

protected function InternalOnRecordRanksDone( BTGUI_RecordRankingsReplicationInfo source, bool bAll )
{
    local int resultCount;
    local string resultNoun, statusText, queuedPlayerId;

    if (!bRecordRankRequestPending)
    {
        Log("Ignoring record-rank completion without an active request");
        return;
    }

    bRecordRankRequestPending = false;
    bIsQuerying = bAll; // Don't ever query again if we have received all there is to be received!

	Log("Query completed!"
        @ "server query:" @ source.RecordsQuery
        @ "source id:" @ source.RecordsSourceId
        @ "source:" @ source.RecordsSource
    );
    UpdateSourceType( source.RecordsSource );
    // Cache this resolved name
    RankingsCombo.OnChange = none;
    // Prevent infinite recursion.
    if( RankingsCombo.FindIndex( source.RecordsQuery ) == -1 )
    {
        RankingsCombo.AddItem( source.RecordsQuery );
    }
    RankingsCombo.SetText( source.RecordsQuery );
    RankingsCombo.OnChange = InternalOnChangeQuery;

    resultCount = source.RecordRanks.Length;
    resultNoun = GetResultNoun(source.RecordsSource);
    if (bAll && resultCount == 0)
    {
        Footer.SetText("No" @ resultNoun @ "found for this query!");
    }
    else if (bAll)
    {
        statusText = resultCount @ resultNoun;
        if (resultCount == 1)
        {
            if (source.RecordsSource == "Levels")
                statusText = "1 level";
            else
                statusText = "1 record";
        }
        Footer.SetText(statusText);
    }
    else
    {
        statusText = (string(resultCount) $ "+") @ resultNoun;
        if (RankingsListBox.MyScrollBar.bVisible)
            statusText = statusText $ "; scroll for more";
        else
            statusText = statusText $ "; loading more...";
        Footer.SetText(statusText);
    }

    if (PendingPlayerQuery != "")
    {
        queuedPlayerId = PendingPlayerQuery;
        PendingPlayerQuery = "";
        QueryPlayerRecords(queuedPlayerId);
        return;
    }

	if( !bIsQuerying && !RankingsListBox.MyScrollBar.bVisible )
	{
		QueryNextRecordRanks();
		return;
	}

    SourceCombo.EnableMe();
    RankingsCombo.EnableMe();
    // If our end user is sorting by other means than Rank, then we should make sure the newly added data gets sorted straight away!
    RankingsListBox.List.NeedsSorting = true;
}

protected function InternalOnRecordRanksCleared( BTGUI_RecordRankingsReplicationInfo source )
{
	local BTGUI_RecordRankingsMultiColumnList list;

    list = BTGUI_RecordRankingsMultiColumnList(RankingsListBox.List);
    list.Clear();
    Log("Currently queried records cleared!");
    bIsQuerying = false;
    QueryNextRecordRanks( true );
}

protected function InternalOnScroll( int newPos )
{
    if( newPos > RankingsListBox.MyScrollBar.ItemCount-15 )
    {
        QueryNextRecordRanks();
    }
}

protected function InternalOnContext( GUIContextMenu sender, int clickIndex )
{
    local BTClient_ClientReplication CRI;
    local int itemIndex;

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

        // Erase
        case 2:
            ErasePlayerRecord( RankingsListBox.List.CurrentListId() );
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

    CRI = GetCRI(PlayerOwner().PlayerReplicationInfo);
    itemIndex = RankingsListBox.List.CurrentListId();
    if (bRecordRankRequestPending || !IsValidRecordIndex(CRI, itemIndex)) {
        return false;
    }

    if (CRI.RecordsPRI.RecordsSource == "Levels")
    {
        if (!ChangeRankingSource("Map"))
            return false;

        RankingsCombo.SetText(string(CRI.RecordsPRI.RecordRanks[itemIndex].RankId));
        RankingsCombo.OnChange(sender);

        return false;
    }

    if (CRI.RecordsPRI.RecordsSource == "Player")
    {
        if (!ChangeRankingSource("Map"))
            return false;

        RankingsCombo.SetText(CRI.RecordsPRI.RecordRanks[itemIndex].Name);
        RankingsCombo.OnChange(sender);

        return false;
    }

    if (CRI.RecordsPRI.RecordsSource == "Map")
    {
        if (!ChangeRankingSource("Player"))
            return false;

        RankingsCombo.SetText(string(CRI.RecordsPRI.RecordRanks[itemIndex].PlayerId));
        RankingsCombo.OnChange(sender);

        return false;
    }

    ViewPlayer(itemIndex);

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
