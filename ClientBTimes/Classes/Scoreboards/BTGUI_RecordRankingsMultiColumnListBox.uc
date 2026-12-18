// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_RecordRankingsMultiColumnListBox extends GUIMultiColumnListBox;

var() const localized string EraseRecordName;
var string ContextDiscordId;

event InitComponent(GUIController MyController, GUIComponent MyOwner)
{
	DefaultListClass = string(class'BTGUI_RecordRankingsMultiColumnList');
    super.InitComponent( MyController, MyOwner );
    ContextMenu.OnOpen = InternalOnOpen;
    ContextMenu.OnClose = InternalOnClose;
}

function bool InternalOnOpen( GUIContextMenu Sender )
{
    local BTClient_ClientReplication CRI;
    local int itemIndex;

    CRI = class'BTClient_ClientReplication'.static.GetRep(PlayerOwner());
    ContextDiscordId = "";
    itemIndex = List.CurrentListId();
    if (CRI == none || CRI.RecordsPRI == none
        || itemIndex < 0 || itemIndex >= CRI.RecordsPRI.RecordRanks.Length) {
        return false;
    }

    ContextMenu.ContextItems.Length = 0;
    if (CRI.RecordsPRI.RecordsSource == "Levels") {
        ContextMenu.AddItem("View Map Details");
        ContextMenu.AddItem("Ping in Chat");
        return true;
    }

    ContextMenu.AddItem("View Record Details");
    ContextMenu.AddItem("View Player Details");
    ContextMenu.AddItem("Ping in Chat");
    ContextDiscordId = class'BTClient_ClientReplication'.static.GetOnlineDiscordId(
        PlayerOwner(), CRI.RecordsPRI.RecordRanks[itemIndex].PlayerId);
    if (ContextDiscordId != "") {
        ContextMenu.AddItem("View Discord Profile");
    }
    if( PlayerOwner().PlayerReplicationInfo.bAdmin || PlayerOwner().Level.NetMode == NM_Standalone )
    {
        ContextMenu.AddItem( EraseRecordName );
    }
    return true;
}

function bool InternalOnClose( GUIContextMenu Sender )
{
    ContextMenu.RemoveItemByName( EraseRecordName );
    return true;
}

// final function SwitchRankings( byte newRanksId, BTGUI_RecordRankingsReplicationInfo source )
// {
//     List.Hide();
//     if( RankingLists[newRanksId] == none )
//     {
//         RankingLists[newRanksId] = BTGUI_RecordRankingsMultiColumnList(AddComponent(DefaultListClass));
//     }
//     else
//     {
//         AppendComponent( RankingLists[newRanksId] );
//     }
//     RankingLists[newRanksId].RanksId = newRanksId;
//     RankingLists[newRanksId].Rankings = source;

//     RemoveComponent( List );
//     InitBaseList( RankingLists[newRanksId] );
// }

defaultproperties
{
    EraseRecordName="Erase Record"

    DefaultListClass="" // Manually initialized in InitComponent.
    ColumnHeadings(0)="#"
    ColumnHeadings(1)="Rating"
    ColumnHeadings(2)="Player"
    ColumnHeadings(3)="Time"
    ColumnHeadings(4)="Date"
    bDisplayHeader=true

    Begin Object Class=BTClient_MultiColumnListHeader Name=MyHeader
    End Object
    Header=MyHeader

    Begin Object Class=GUIVertScrollBar Name=TheScrollbar
        bVisible=false
    End Object
    MyScrollBar=TheScrollbar

    Begin Object Class=BTGUI_ContextMenu Name=oContextMenu
        ContextItems(0)="View Record Details"
        ContextItems(1)="View Player Details"
        StyleName="BTContextMenu"
        SelectionStyleName="BTContextSelection"
    End Object
    ContextMenu=oContextMenu
}
