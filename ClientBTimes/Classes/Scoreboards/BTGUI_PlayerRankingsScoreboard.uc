// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_PlayerRankingsScoreboard extends BTGUI_RankingsBase;

var const array<string> RankingCategories;

var automated BTGUI_ComboBox RankingsCombo;
var automated BTGUI_PlayerRankingsMultiColumnListBox RankingsListBox;
var private automated BTGUI_Footer Footer;
var private bool bWaitingForReplication;
struct sPlayerRankQueryState
{
    var BTGUI_PlayerRankingsReplicationInfo Source;
    var bool bComplete;
    var bool bRequestPending;
};
var private sPlayerRankQueryState PlayerRankQueryStates[3];

delegate OnQueryPlayerRecords(coerce string playerId);

event Free()
{
    local int i;

    for (i = 0; i < ArrayCount(PlayerRankQueryStates); ++i) {
        if (PlayerRankQueryStates[i].Source != none) {
            PlayerRankQueryStates[i].Source.OnPlayerRankReceived = none;
            PlayerRankQueryStates[i].Source.OnPlayerRanksDone = none;
        }
        PlayerRankQueryStates[i].Source = none;
        PlayerRankQueryStates[i].bComplete = false;
        PlayerRankQueryStates[i].bRequestPending = false;
    }
    super.Free();
}

event InitComponent( GUIController myController, GUIComponent myOwner )
{
	local int i;

	super.InitComponent( myController, myOwner );
	RankingsListBox.MyScrollBar.PositionChanged = InternalOnScroll;
    RankingsListBox.ContextMenu.OnSelect = InternalOnContext;
    RankingsListBox.List.OnChange = InternalOnRowSelectionChanged;
    RankingsListBox.List.OnDblClick = InternalOnRowAction;
	for( i = 0; i < RankingCategories.Length; ++ i )
	{
	    RankingsCombo.AddItem( RankingCategories[i], none, string(i) );
	}
}

event Opened( GUIComponent sender )
{
    local BTClient_ClientReplication CRI;
    local byte ranksId;

    super.Opened( sender );
    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    ranksId = GetCurrentRanksId();
    if (CRI == none || ranksId >= ArrayCount(PlayerRankQueryStates))
        return;

    if (CRI.Rankings[ranksId] != none) {
        RepReady(CRI.Rankings[ranksId]);
    } else if (!bWaitingForReplication) {
        RequestReplicationChannels();
    }
}

private function RequestReplicationChannels()
{
    local BTClient_ClientReplication CRI;
    local byte ranksId;

    ranksId = GetCurrentRanksId();
    CRI = GetCRI(PlayerOwner().PlayerReplicationInfo);
    if (CRI == none || ranksId >= ArrayCount(PlayerRankQueryStates)) {
        Footer.SetText("Rankings service is not ready.");
        return;
    }

    bWaitingForReplication = true;
    RankingsCombo.DisableMe();
    Footer.SetText("Connecting to rankings...");
    CRI.ServerRequestPlayerRanks(-1, ranksId);
}

private function QueryNextPlayerRanks()
{
    local BTClient_ClientReplication CRI;
    local byte ranksId;

    ranksId = GetCurrentRanksId();
    if (ranksId >= ArrayCount(PlayerRankQueryStates)
        || PlayerRankQueryStates[ranksId].bComplete || PlayerRankQueryStates[ranksId].bRequestPending) {
        return;
    }

    CRI = GetCRI(PlayerOwner().PlayerReplicationInfo);
    if (CRI == none || CRI.Rankings[ranksId] == none) {
        Footer.SetText("Rankings service is not ready.");
        return;
    }

    PlayerRankQueryStates[ranksId].bRequestPending = true;
    bIsQuerying = true;
    RankingsCombo.DisableMe();
    UpdatePlayerRanksStatus();
    CRI.Rankings[ranksId].QueryNextPlayerRanks();
}

final function byte GetCurrentRanksId()
{
	return byte(RankingsCombo.GetExtra());
}

// Wait for the ready event, before we request ranks.
function RepReady( BTGUI_ScoreboardReplicationInfo source )
{
    local BTGUI_PlayerRankingsReplicationInfo ranksRep;

    ranksRep = BTGUI_PlayerRankingsReplicationInfo(source);
    if (ranksRep == none || ranksRep.RanksId >= ArrayCount(PlayerRankQueryStates))
        return;

    Log("Rep ready" @ ranksRep.RanksId);
    BindRankingsSource(ranksRep);
    RankingsListBox.SwitchRankings( ranksRep.RanksId, ranksRep );
    BindRankingsListActions();
    bWaitingForReplication = false;
    bIsQuerying = PlayerRankQueryStates[ranksRep.RanksId].bComplete
        || PlayerRankQueryStates[ranksRep.RanksId].bRequestPending;
    if (PlayerRankQueryStates[ranksRep.RanksId].bRequestPending) {
        RankingsCombo.DisableMe();
    } else {
        RankingsCombo.EnableMe();
    }
    UpdatePlayerRanksStatus();
    QueryNextPlayerRanks();
}

protected function InternalOnChangeRankingsCategory( GUIComponent sender )
{
    local BTClient_ClientReplication CRI;
    local byte ranksId;

    ranksId = GetCurrentRanksId();
    CRI = GetCRI(PlayerOwner().PlayerReplicationInfo);
    if (CRI == none || ranksId >= ArrayCount(PlayerRankQueryStates)) {
        Footer.SetText("Rankings service is not ready.");
        return;
    }
    if (CRI.Rankings[ranksId] == none) {
        RequestReplicationChannels();
        return;
    }

    BindRankingsSource(CRI.Rankings[ranksId]);
    RankingsListBox.SwitchRankings(ranksId, CRI.Rankings[ranksId]);
    BindRankingsListActions();
    bIsQuerying = PlayerRankQueryStates[ranksId].bComplete || PlayerRankQueryStates[ranksId].bRequestPending;
    UpdatePlayerRanksStatus();
    if (!bIsQuerying && !RankingsListBox.MyScrollBar.bVisible) {
        QueryNextPlayerRanks();
    }
}

private function BindRankingsListActions()
{
    RankingsListBox.List.OnChange = InternalOnRowSelectionChanged;
    RankingsListBox.List.OnDblClick = InternalOnRowAction;
}

private function BindRankingsSource(BTGUI_PlayerRankingsReplicationInfo source)
{
    if (PlayerRankQueryStates[source.RanksId].Source != source) {
        PlayerRankQueryStates[source.RanksId].Source = source;
        PlayerRankQueryStates[source.RanksId].bComplete = false;
        PlayerRankQueryStates[source.RanksId].bRequestPending = false;
    }
    source.OnPlayerRankReceived = InternalOnPlayerRankReceived;
    source.OnPlayerRanksDone = InternalOnPlayerRanksDone;
}

private function UpdatePlayerRanksStatus()
{
    local BTClient_ClientReplication CRI;
    local byte ranksId;
    local int resultCount;
    local string statusText;

    ranksId = GetCurrentRanksId();
    CRI = GetCRI(PlayerOwner().PlayerReplicationInfo);
    if (CRI == none || ranksId >= ArrayCount(PlayerRankQueryStates)
        || CRI.Rankings[ranksId] == none) {
        return;
    }

    resultCount = CRI.Rankings[ranksId].PlayerRanks.Length;
    if (PlayerRankQueryStates[ranksId].bRequestPending) {
        if (resultCount == 0) {
            Footer.SetText("Searching players...");
        } else {
            Footer.SetText("Loading more players...");
        }
    } else if (PlayerRankQueryStates[ranksId].bComplete) {
        if (resultCount == 0) {
            Footer.SetText("No players found for this ranking.");
        } else if (resultCount == 1) {
            Footer.SetText("1 player");
        } else {
            Footer.SetText(resultCount @ "players");
        }
    } else {
        statusText = (string(resultCount) $ "+") @ "players";
        if (RankingsListBox.MyScrollBar.bVisible) {
            statusText $= "; scroll for more";
        } else {
            statusText $= "; loading more...";
        }
        Footer.SetText(statusText);
    }
}

protected function InternalOnPlayerRankReceived( int index, BTGUI_PlayerRankingsReplicationInfo source )
{
    local BTGUI_PlayerRankingsMultiColumnList list;

    if (source == none || source.RanksId >= ArrayCount(PlayerRankQueryStates)) {
        return;
    }

	// PlayerOwner().ClientMessage("Received a rank packet");
	list = RankingsListBox.RankingLists[source.RanksId];
	if( list == none )
	{
		Warn("Received a rank for a non existing rankings list!");
		return;
	}
	list.AddedItem();
	if( Inter == none ) // None once this menu is reopened :<?
    	Inter = GetInter();

	// t_WindowTitle.SetCaption(
	// 	WindowName @ "(" $ list.ItemCount $ "/" $ Inter.MRI.RankedPlayersCount $ ") out of"
	// 	@ Inter.MRI.PlayersCount
	// );
}

protected function InternalOnPlayerRanksDone( BTGUI_PlayerRankingsReplicationInfo source, bool bAll )
{
    if (source == none || source.RanksId >= ArrayCount(PlayerRankQueryStates)) {
        return;
    }

    PlayerRankQueryStates[source.RanksId].bRequestPending = false;
    PlayerRankQueryStates[source.RanksId].bComplete = bAll;
    if (source.RanksId != GetCurrentRanksId()) {
        return;
    }
    bIsQuerying = bAll;
    RankingsCombo.EnableMe();
    UpdatePlayerRanksStatus();

	if( !bIsQuerying && !RankingsListBox.MyScrollBar.bVisible )
	{
		QueryNextPlayerRanks();
	}
    else
    {
        // If our end user is sorting by other means than Rank, then we should make sure the newly added data gets sorted straight away!
        RankingsListBox.List.NeedsSorting = true;
    }
}

protected function InternalOnScroll( int newPos )
{
    if( newPos > RankingsListBox.MyScrollBar.ItemCount-15 )
    {
        QueryNextPlayerRanks();
    }
}

protected function InternalOnContext( GUIContextMenu sender, int clickIndex )
{
    switch( clickIndex )
    {
        // Player
        case 0:
            ViewPlayer( RankingsListBox.List.CurrentListId() );
            break;
    }
}

protected function InternalOnRowSelectionChanged(GUIComponent sender)
{
    local int itemIndex;

    itemIndex = RankingsListBox.List.CurrentListId();
    ViewPlayer(itemIndex);
}

protected function bool InternalOnRowAction( GUIComponent sender )
{
    local int itemIndex;

    itemIndex = RankingsListBox.List.CurrentListId();
    ViewPlayerRecords(itemIndex);
    return false;
}

private function ViewPlayer( int itemIndex )
{
    local BTClient_ClientReplication CRI;
    local byte ranksId;

    ranksId = GetCurrentRanksId();
    CRI = GetCRI( PlayerOwner().PlayerReplicationInfo );
    if (CRI == none || ranksId >= ArrayCount(PlayerRankQueryStates)
        || CRI.Rankings[ranksId] == none
        || itemIndex < 0 || itemIndex >= CRI.Rankings[ranksId].PlayerRanks.Length
        || CRI.Rankings[ranksId].PlayerRanks[itemIndex].PlayerId <= 0) {
        return;
    }
    OnQueryPlayer( CRI.Rankings[ranksId].PlayerRanks[itemIndex].PlayerId );
}

private function ViewPlayerRecords(int itemIndex)
{
    local BTClient_ClientReplication CRI;
    local byte ranksId;

    ranksId = GetCurrentRanksId();
    CRI = GetCRI(PlayerOwner().PlayerReplicationInfo);
    if (CRI == none || ranksId >= ArrayCount(PlayerRankQueryStates) || CRI.Rankings[ranksId] == none)
        return;

    if (itemIndex < 0 || itemIndex >= CRI.Rankings[ranksId].PlayerRanks.Length)
        return;

    if (CRI.Rankings[ranksId].PlayerRanks[itemIndex].PlayerId <= 0)
        return;

    OnQueryPlayerRecords(string(CRI.Rankings[ranksId].PlayerRanks[itemIndex].PlayerId));
}

defaultproperties
{
    RankingCategories(0)="Ranks - All Time"
    RankingCategories(1)="Ranks - This Year"
    RankingCategories(2)="Ranks - This Month"

    Begin Object class=BTGUI_ComboBox Name=RanksComboBox
        WinWidth=0.38
        WinHeight=0.05
        WinLeft=0.0
        WinTop=0.01
        bScaleToParent=true
        bBoundToParent=true
        FontScale=FNS_Small
        bIgnoreChangeWhenTyping=true
        bReadOnly=true
        OnChange=InternalOnChangeRankingsCategory
    End Object
    RankingsCombo=RanksComboBox

    Begin Object Class=BTGUI_PlayerRankingsMultiColumnListBox Name=ItemsListBox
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
        bScaleToParent=true
        bBoundToParent=true
    End Object
    Footer=oFooter
}
