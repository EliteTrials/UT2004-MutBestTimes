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

    Begin Object Class=BTClient_MultiColumnListHeader Name=oRecordsHeader
        bAcceptsInput=false
    End Object
    Header=oRecordsHeader

    Begin Object Class=GUIVertScrollBar Name=oRecordsScrollbar
        bVisible=false
    End Object
    MyScrollBar=oRecordsScrollbar
}
