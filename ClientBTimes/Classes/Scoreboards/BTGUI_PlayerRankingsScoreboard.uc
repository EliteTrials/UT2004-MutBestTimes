// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_PlayerRankingsScoreboard extends BTGUI_RankingsBase;

var const array<string> RankingCategories;

var automated BTGUI_ComboBox RankingsCombo;
var automated BTGUI_PlayerRankingsMultiColumnListBox RankingsListBox;
var private automated BTGUI_Footer Footer;
var private BTGUI_PlayerRankingsReplicationInfo ActiveRanks;
var private float NextRankRefreshAt;
var private string ContextDiscordId;

delegate OnQueryPlayerRecords(coerce string playerId);

function Disconnect(BTClient_ClientReplication CRI)
{
    local int i;

    ActiveRanks = none;
    for (i = 0; i < ArrayCount(CRI.Rankings); ++i) {
        if (CRI.Rankings[i] != none) {
            CRI.Rankings[i].OnPlayerRankReceived = none;
            CRI.Rankings[i].OnPlayerRanksDone = none;
            CRI.Rankings[i].OnPlayerRanksCleared = none;
        }
    }
}

event InitComponent( GUIController myController, GUIComponent myOwner )
{
    local int i;

    super.InitComponent(myController, myOwner);
    RankingsListBox.ContextMenu.OnSelect = InternalOnContext;
    RankingsListBox.ContextMenu.OnOpen = OpenPlayerContext;
    BindRankingsListActions();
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

    ActiveRanks = none;
    ranksId = GetCurrentRanksId();
    if (CRI == none || ranksId >= ArrayCount(CRI.Rankings)) {
        Footer.SetText("Rankings service is not ready.");
        SetEmptyListText("Rankings service is not ready.");
        return;
    }

    if (CRI.Rankings[ranksId] != none) {
        RepReady(CRI.Rankings[ranksId]);
    } else {
        RankingsCombo.DisableMe();
        Footer.SetText("Connecting to rankings...");
        SetEmptyListText("Connecting to rankings...");
        CRI.ServerRequestPlayerRanks(-1, ranksId);
    }
}

private function QueryNextPlayerRanks(int rowCount)
{
    if (rowCount <= 0 || !bVisible || Controller.ActivePage != PageOwner || ActiveRanks == none
        || ActiveRanks.bDeleteMe || ActiveRanks.bPagePending || ActiveRanks.bAllRanksReceived) {
        return;
    }

    RankingsCombo.DisableMe();
    ActiveRanks.QueryNextPlayerRanks(rowCount);
    UpdatePlayerRanksStatus(ActiveRanks);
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
    ranksRep.OnPlayerRanksCleared = InternalOnPlayerRanksCleared;
    RankingsListBox.SwitchRankings(ranksRep.RanksId, ranksRep);
    BindRankingsListActions();
    ActiveRanks = ranksRep;
    RankingsListBox.List.NeedsSorting = true;
    if (ranksRep.bPagePending) {
        RankingsCombo.DisableMe();
    } else {
        RankingsCombo.EnableMe();
    }
    UpdatePlayerRanksStatus(ranksRep);
}

protected function InternalOnChangeRankingsCategory( GUIComponent sender )
{
    if (ActiveRanks != none && bVisible && Controller.ActivePage == PageOwner) {
        Connect(GetCRI(PlayerOwner().PlayerReplicationInfo));
    }
}

private function BindRankingsListActions()
{
    RankingsListBox.List.OnChange = InternalOnRowSelectionChanged;
    RankingsListBox.List.OnClick = PingRankingClick;
    RankingsListBox.List.OnDblClick = InternalOnRowAction;
    RankingsListBox.List.OnAdjustTop = InternalOnScroll;
}

private function UpdatePlayerRanksStatus(BTGUI_PlayerRankingsReplicationInfo source)
{
    local int resultCount;
    local string status, emptyReason;

    resultCount = source.PlayerRanks.Length;
    if (source.TotalRankedPlayers >= 0) {
        status = resultCount @ "/" @ source.TotalRankedPlayers @ "ranked players (" $ source.TotalPlayers @ "total)";
    } else {
        status = "Loading ranked players...";
    }
    if (resultCount == 0) {
        if (source.bAllRanksReceived) {
            if (source.RanksId == 0) {
                emptyReason = "No players qualify for an all-time rating yet. See Rating & Medals below.";
            } else {
                emptyReason = "No ranked records were set in this period.";
            }
        } else {
            emptyReason = "Loading ranked players...";
        }
    }
    Footer.SetText(status);
    SetEmptyListText(emptyReason);
}

protected function InternalOnPlayerRankReceived(int index, BTGUI_PlayerRankingsReplicationInfo source)
{
    if (source == ActiveRanks) {
        RankingsListBox.List.AddedItem(index);
        UpdatePlayerRanksStatus(source);
    }
}

private function InternalOnPlayerRanksCleared(BTGUI_PlayerRankingsReplicationInfo source)
{
    if (source == ActiveRanks) {
        RankingsListBox.List.Clear();
        RankingsListBox.List.SetTopItem(0);
    }
}

protected function InternalOnPlayerRanksDone(BTGUI_PlayerRankingsReplicationInfo source, bool bAll)
{
    if (source != ActiveRanks) {
        return;
    }
    RankingsCombo.EnableMe();
    UpdatePlayerRanksStatus(source);
    RankingsListBox.List.NeedsSorting = true;
}

protected function InternalOnScroll(GUIComponent sender)
{
    local GUIListBase list;

    list = GUIListBase(sender);
    if (list == RankingsListBox.List && list.ItemsPerPage > 0
        && list.Top > 0 && list.Top + list.ItemsPerPage >= list.ItemCount) {
        QueryNextPlayerRanks(list.ItemsPerPage);
    }
}

protected function InternalOnContext( GUIContextMenu sender, int clickIndex )
{
    if (clickIndex >= 0 && clickIndex < sender.ContextItems.Length
        && sender.ContextItems[clickIndex] == "View Discord Profile") {
        class'BTClient_DiscordLinkReplication'.static.OpenDiscordProfile(PlayerOwner(), ContextDiscordId);
        return;
    }
    if (HandleRankingPing(sender, clickIndex, RankingsListBox.List)) {
        return;
    }
    switch( clickIndex )
    {
        // Player
        case 0:
            ViewPlayer( RankingsListBox.List.CurrentListId() );
            break;
        case 1:
            ViewPlayerRecords( RankingsListBox.List.CurrentListId() );
            break;
    }
}

private function bool OpenPlayerContext(GUIContextMenu sender)
{
    local int itemIndex;

    ContextDiscordId = "";
    itemIndex = RankingsListBox.List.CurrentListId();
    if (ActiveRanks == none || itemIndex < 0 || itemIndex >= ActiveRanks.PlayerRanks.Length) {
        return false;
    }
    sender.ContextItems.Length = 0;
    sender.AddItem("View Player Details");
    sender.AddItem("View Player Records");
    sender.AddItem("Ping in Chat");
    ContextDiscordId = class'BTClient_ClientReplication'.static.GetOnlineDiscordId(
        PlayerOwner(), ActiveRanks.PlayerRanks[itemIndex].PlayerId);
    if (ContextDiscordId != "") {
        sender.AddItem("View Discord Profile");
    }
    return true;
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

    if (Controller.ShiftPressed) {
        return true;
    }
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
    local int visibleRows;

    bHandled = super.InternalOnPreDrawLayout(C);
    LayoutStatusFooter(RankingsListBox, Footer);
    if (bVisible && Controller.ActivePage == PageOwner && ActiveRanks != none
        && !ActiveRanks.bPagePending && ActiveRanks.CRI != none
        && ActiveRanks.CRI.Level.TimeSeconds >= NextRankRefreshAt
        && ActiveRanks.CRI.MRI != none && ActiveRanks.SnapshotRevision < ActiveRanks.CRI.MRI.PlayerRankingsRevision) {
        NextRankRefreshAt = ActiveRanks.CRI.Level.TimeSeconds + 1.0;
        ActiveRanks.bPagePending = true;
        RankingsCombo.DisableMe();
        ActiveRanks.CRI.ServerRequestPlayerRanks(0, ActiveRanks.RanksId, Max(1, RankingsListBox.List.ItemsPerPage + 1));
    } else if (ActiveRanks != none && !ActiveRanks.bPagePending && !ActiveRanks.bAllRanksReceived) {
        visibleRows = RankingsListBox.List.ItemsPerPage;
        if (visibleRows > 0) {
            // Keep one extra row so the list can scroll to the end of the loaded results.
            QueryNextPlayerRanks(visibleRows + 1 - ActiveRanks.PlayerRanks.Length);
        } else if (ActiveRanks.PlayerRanks.Length == 0) {
            // The native list may need its first row before it can report its capacity.
            QueryNextPlayerRanks(1);
        }
    }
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
