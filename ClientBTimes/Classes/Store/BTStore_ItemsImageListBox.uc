//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTStore_ItemsImageListBox extends BTGUI_VertImageListBox;

defaultproperties
{
    Begin Object Class=GUIContextMenu Name=oContextMenu
        ContextItems(0)="Buy this item"
        StyleName="BTContextMenu"
        SelectionStyleName="BTContextSelection"
    End Object
    ContextMenu=oContextMenu
}
