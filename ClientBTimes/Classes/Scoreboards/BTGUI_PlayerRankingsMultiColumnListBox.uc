// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_PlayerRankingsMultiColumnListBox extends GUIMultiColumnListBox;

var BTGUI_PlayerRankingsMultiColumnList RankingLists[3];

event Free()
{
    super.Free();
    RankingLists[0] = none;
    RankingLists[1] = none;
    RankingLists[2] = none;
}

event InitComponent(GUIController MyController, GUIComponent MyOwner)
{
	DefaultListClass = string(class'BTGUI_PlayerRankingsMultiColumnList');
    super.InitComponent( MyController, MyOwner );

    // Skip first list
    RankingLists[0] = BTGUI_PlayerRankingsMultiColumnList(List);
}

final function SwitchRankings( byte newRanksId, BTGUI_PlayerRankingsReplicationInfo source )
{
    local BTGUI_PlayerRankingsMultiColumnList newList;
    local int i;
    local bool bNotify;

    if (newRanksId >= ArrayCount(RankingLists) || source == none) {
        return;
    }

    if (RankingLists[newRanksId] == none) {
        RankingLists[newRanksId] = BTGUI_PlayerRankingsMultiColumnList(AddComponent(DefaultListClass));
    } else if (List != RankingLists[newRanksId]) {
        AppendComponent(RankingLists[newRanksId]);
    }
    newList = RankingLists[newRanksId];
    if (newList == none) {
        return;
    }
    newList.RanksId = newRanksId;
    newList.Rankings = source;

    if (newList.ItemCount != source.PlayerRanks.Length) {
        bNotify = newList.bNotify;
        newList.bNotify = false;
        newList.Clear();
        for (i = 0; i < source.PlayerRanks.Length; ++i) {
            newList.AddedItem(i);
        }
        newList.bNotify = bNotify;
    }

    if (List != newList) {
        List.Hide();
        RemoveComponent(List);
    }
    InitBaseList(newList);
}

defaultproperties
{
    DefaultListClass="" // Manually initialized in InitComponent.
    ColumnHeadings(0)="Rank"
    ColumnHeadings(1)="Player"
    ColumnHeadings(2)="Rating"
    ColumnHeadings(3)="Stars"
    ColumnHeadings(4)="Medals"

    bDisplayHeader=true

    Begin Object Class=BTClient_MultiColumnListHeader Name=MyHeader
        HeadingIcons(0)=none
        HeadingIcons(1)=none
        HeadingIcons(2)=none
        HeadingIcons(3)=Texture'TopRecordIcon'
        MedalStackColumn=4
    End Object
    Header=MyHeader

    Begin Object Class=GUIVertScrollBar Name=TheScrollbar
        bVisible=false
    End Object
    MyScrollBar=TheScrollbar

    Begin Object Class=BTGUI_ContextMenu Name=oContextMenu
        ContextItems(0)="View Player Details"
        ContextItems(1)="View Player Records"
        ContextItems(2)="Ping in Chat"
        // OnOpen=InternalOnOpen
        // OnClose=InternalOnClose
        StyleName="BTContextMenu"
        SelectionStyleName="BTContextSelection"
    End Object
    ContextMenu=oContextMenu
}
