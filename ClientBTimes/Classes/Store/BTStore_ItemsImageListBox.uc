//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTStore_ItemsImageListBox extends BTGUI_VertImageListBox;

defaultproperties
{
    Begin Object Class=BTGUI_ContextMenu Name=oContextMenu
        ContextItems(0)="Buy this item"
        ContextItems(1)="Ping in Chat"
        StyleName="BTContextMenu"
        SelectionStyleName="BTContextSelection"
    End Object
    ContextMenu=oContextMenu
}
