class BTClient_MapVoteCountMultiColumnListBox extends MapVoteCountMultiColumnListBox;

function InitComponent(GUIController MyController, GUIComponent MyOwner)
{
	DefaultListClass = string(class'BTClient_MapVoteCountMultiColumnList');
	super.Initcomponent(MyController, MyOwner);
    ContextMenu.OnSelect = InternalOnClick;
}

defaultproperties
{
    Begin Object Class=BTGUI_ContextMenu Name=RCMenu
		ContextItems(0)="Vote for this Map"
        StyleName="BTContextMenu"
        SelectionStyleName="BTContextSelection"
    End Object
    ContextMenu=RCMenu
    MapInfoPage=""

    DefaultListClass="BTClient_MapVoteCountMultiColumnList"
}
