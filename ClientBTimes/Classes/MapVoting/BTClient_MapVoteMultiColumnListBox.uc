class BTClient_MapVoteMultiColumnListBox extends MapVoteMultiColumnListBox;

function InitComponent(GUIController MyController, GUIComponent MyOwner)
{
    DefaultListClass = string(class'BTClient_MapVoteMultiColumnList');
    super.Initcomponent(MyController, MyOwner);
    if (List != none && List.MyScrollBar == none) {
        // The stock map list skips this setup for its initial list.
        super(GUIListBoxBase).InitBaseList(List);
    }
}

function InternalOnClick(GUIContextMenu sender, int index)
{
    local BTClient_MapVotingPage page;

    page = BTClient_MapVotingPage(MenuOwner);
    if (index == 1 && page != none) {
        if (sender != none && !NotifyContextSelect(sender, index)) {
            page.ViewSelectedMapRecords(self);
        }
        return;
    }

    super.InternalOnClick(sender, index);
}

defaultproperties
{
    DefaultListClass=""

    Begin Object Class=GUIContextMenu Name=oRCMenu
        ContextItems(0)="Vote for this Map"
        ContextItems(1)="View Records"
        OnSelect=InternalOnClick
        StyleName="BTContextMenu"
        SelectionStyleName="BTListSelection"
    End Object
    ContextMenu=oRCMenu
    StyleName="NoBackground"
}
