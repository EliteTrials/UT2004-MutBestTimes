class BTClient_MapVoteMultiColumnListBox extends MapVoteMultiColumnListBox;

const EditTierOption = 2;

var private int TierVoteIndex;
var private string TierMapName;

function InitComponent(GUIController MyController, GUIComponent MyOwner)
{
    DefaultListClass = string(class'BTClient_MapVoteMultiColumnList');
    super.Initcomponent(MyController, MyOwner);
    ContextMenu.OnOpen = OpenMapContextMenu;
    ContextMenu.OnSelect = InternalOnClick;
    if (List != none && List.MyScrollBar == none) {
        // The stock map list skips this setup for its initial list.
        super(GUIListBoxBase).InitBaseList(List);
    }
}

private function bool OpenMapContextMenu(GUIContextMenu sender)
{
    local BTClient_MapVotingPage page;
    local BTClient_MapVoteMultiColumnList mapList;
    local BTClient_VRI.MapVoteItem item;

    sender.ContextItems.Length = EditTierOption;
    TierVoteIndex = -1;
    TierMapName = "";
    page = BTClient_MapVotingPage(MenuOwner);
    mapList = BTClient_MapVoteMultiColumnList(List);
    if (page != none && mapList != none && !mapList.IsSelectedSublevel()
        && page.GetEditableMapTierItem(mapList.GetSelectedMapIndex(), item)) {
        TierVoteIndex = item.VoteIndex;
        TierMapName = item.MapName;
        sender.AddItem("Edit Tier");
    }
    return true;
}

function InternalOnClick(GUIContextMenu sender, int index)
{
    local BTClient_MapVotingPage page;

    page = BTClient_MapVotingPage(MenuOwner);
    if (index == EditTierOption && page != none) {
        if (sender != none && TierVoteIndex >= 0 && !NotifyContextSelect(sender, index)) {
            page.OpenMapTierEditor(TierVoteIndex, TierMapName);
        }
        return;
    }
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

    Begin Object Class=BTGUI_ContextMenu Name=oRCMenu
        ContextItems(0)="Vote for this Map"
        ContextItems(1)="View Records"
        StyleName="BTContextMenu"
        SelectionStyleName="BTContextSelection"
    End Object
    ContextMenu=oRCMenu
    StyleName="NoBackground"
}
