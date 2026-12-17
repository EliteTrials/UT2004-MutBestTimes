// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_RecentRecordsListBox extends GUIMultiColumnListBox;

event InitComponent(GUIController myController, GUIComponent myOwner)
{
    DefaultListClass = string(class'BTGUI_RecentRecordsList');
    super.InitComponent(myController, myOwner);
}

defaultproperties
{
    StyleName="BTHUD"
    SelectedStyleName="BTListSelection"

    Begin Object Class=BTGUI_ContextMenu Name=oRecentRecordsContextMenu
        ContextItems(0)="Vote for this Map"
        ContextItems(1)="View Map Records"
        ContextItems(2)="View Player Records"
        ContextItems(3)="Ping in Chat"
        StyleName="BTContextMenu"
        SelectionStyleName="BTContextSelection"
    End Object
    ContextMenu=oRecentRecordsContextMenu

    Begin Object Class=BTClient_MultiColumnListHeader Name=oRecordsHeader
        bAcceptsInput=false
    End Object
    Header=oRecordsHeader

    Begin Object Class=GUIVertScrollBar Name=oRecordsScrollbar
        bVisible=false
    End Object
    MyScrollBar=oRecordsScrollbar
}
