// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_PlayerRankingsScoreboard extends BTGUI_RankingsBase;

var const array<string> RankingCategories;

var automated BTGUI_ComboBox RankingsCombo;
var automated BTGUI_PlayerRankingsMultiColumnListBox RankingsListBox;
var private automated BTGUI_Footer Footer;

delegate OnQueryPlayerRecords(coerce string playerId);

function Disconnect(BTClient_ClientReplication CRI)
{
    local int i;

    for (i = 0; i < ArrayCount(CRI.Rankings); ++i) {
        if (CRI.Rankings[i] != none) {
            CRI.Rankings[i].OnPlayerRankReceived = none;
            CRI.Rankings[i].OnPlayerRanksDone = none;
        }
    }
}

event InitComponent( GUIController myController, GUIComponent myOwner )
{
	local int i;

	super.InitComponent( myController, myOwner );
	RankingsListBox.MyScrollBar.PositionChanged = InternalOnScroll;
    RankingsListBox.ContextMenu.OnSelect = InternalOnContext;
    RankingsListBox.List.OnChange = InternalOnRowSelectionChanged;
    RankingsListBox.List.OnDblClick = InternalOnRowAction;
    if (RankingsCombo.ItemCount() == 0) {
        RankingsCombo.OnChange = none;
        for (i = 0; i < RankingCategories.Length; ++i) {
            RankingsCombo.AddItem(RankingCategories[i], none, string(i));
        }
        RankingsCombo.OnChange = InternalOnChangeRankingsCategory;
    }
}

function Connect(BTClient_ClientReplication CRI)
{
    local byte ranksId;

    ranksId = GetCurrentRanksId();
    if (CRI == none || ranksId >= ArrayCount(CRI.Rankings)) {
        Footer.SetText("Rankings service is not ready.");
        return;
    }

    if (CRI.Rankings[ranksId] != none) {
        RepReady(CRI.Rankings[ranksId]);
    } else {
        RankingsCombo.DisableMe();
        Footer.SetText("Connecting to rankings...");
        CRI.ServerRequestPlayerRanks(-1, ranksId);
    }
}

private function QueryNextPlayerRanks()
{
    local BTClient_ClientReplication CRI;
    local BTGUI_PlayerRankingsReplicationInfo source;
    local byte ranksId;

    ranksId = GetCurrentRanksId();
    CRI = GetCRI(PlayerOwner().PlayerReplicationInfo);
    if (CRI == none || ranksId >= ArrayCount(CRI.Rankings) || CRI.Rankings[ranksId] == none) {
        Footer.SetText("Rankings service is not ready.");
        return;
    }

    source = CRI.Rankings[ranksId];
    if (source.bPagePending || source.bAllRanksReceived) {
        return;
    }

    RankingsCombo.DisableMe();
    source.QueryNextPlayerRanks();
    UpdatePlayerRanksStatus(source);
}

final function byte GetCurrentRanksId()
{
	return byte(RankingsCombo.GetExtra());
}

// Wait for the ready event, before we request ranks.
function RepReady(BTGUI_ScoreboardReplicationInfo source)
{
    local BTGUI_PlayerRankingsReplicationInfo ranksRep;

    ranksRep = BTGUI_PlayerRankingsReplicationInfo(source);
    if (ranksRep == none || ranksRep.RanksId != GetCurrentRanksId()) {
        return;
    }

    ranksRep.OnPlayerRankReceived = InternalOnPlayerRankReceived;
    ranksRep.OnPlayerRanksDone = InternalOnPlayerRanksDone;
    RankingsListBox.SwitchRankings(ranksRep.RanksId, ranksRep);
    BindRankingsListActions();
    RankingsListBox.List.NeedsSorting = true;
    if (ranksRep.bPagePending) {
        RankingsCombo.DisableMe();
    } else {
        RankingsCombo.EnableMe();
    }
    UpdatePlayerRanksStatus(ranksRep);
    if (ranksRep.PlayerRanks.Length == 0 || !RankingsListBox.MyScrollBar.bVisible) {
        QueryNextPlayerRanks();
    }
}

protected function InternalOnChangeRankingsCategory( GUIComponent sender )
{
    Connect(GetCRI(PlayerOwner().PlayerReplicationInfo));
}

private function BindRankingsListActions()
{
    RankingsListBox.List.OnChange = InternalOnRowSelectionChanged;
    RankingsListBox.List.OnDblClick = InternalOnRowAction;
}

private function UpdatePlayerRanksStatus(BTGUI_PlayerRankingsReplicationInfo source)
{
    local int resultCount;
    local string statusText;

    resultCount = source.PlayerRanks.Length;
    if (source.bPagePending) {
        if (resultCount == 0) {
            Footer.SetText("Searching players...");
        } else {
            Footer.SetText("Loading more players...");
        }
    } else if (source.bAllRanksReceived) {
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

protected function InternalOnPlayerRankReceived(int index, BTGUI_PlayerRankingsReplicationInfo source)
{
    if (source.RanksId == GetCurrentRanksId()) {
        RankingsListBox.List.AddedItem(index);
    }
}

protected function InternalOnPlayerRanksDone(BTGUI_PlayerRankingsReplicationInfo source, bool bAll)
{
    if (source.RanksId != GetCurrentRanksId()) {
        return;
    }
    RankingsCombo.EnableMe();
    UpdatePlayerRanksStatus(source);

    if (!bAll && !RankingsListBox.MyScrollBar.bVisible) {
        QueryNextPlayerRanks();
    } else {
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
    if (CRI == none || ranksId >= ArrayCount(CRI.Rankings)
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
    if (CRI == none || ranksId >= ArrayCount(CRI.Rankings) || CRI.Rankings[ranksId] == none)
        return;

    if (itemIndex < 0 || itemIndex >= CRI.Rankings[ranksId].PlayerRanks.Length)
        return;

    if (CRI.Rankings[ranksId].PlayerRanks[itemIndex].PlayerId <= 0)
        return;

    OnQueryPlayerRecords(string(CRI.Rankings[ranksId].PlayerRanks[itemIndex].PlayerId));
}

function bool InternalOnPreDrawLayout(Canvas C)
{
    local bool bHandled;

    bHandled = super.InternalOnPreDrawLayout(C);
    LayoutStatusFooter(RankingsListBox, Footer);
    return bHandled;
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
