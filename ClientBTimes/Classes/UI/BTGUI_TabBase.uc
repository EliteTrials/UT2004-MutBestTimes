class BTGUI_TabBase extends UT2K4TabPanel;

const TrialTabFrameTop = 0.010;
const TrialTabFrameBottom = 0.950;
const TrialTabListWidth = 0.588;
const TrialTabDetailsLeft = 0.598;

function PostInitPanel();

protected function PingSelection(GUIListBase list)
{
    local int index;

    index = list.Index;
    if (index < 0 || index >= list.ItemCount) {
        return;
    }
    if (GUIVertImageList(list) != none) {
        index = GUIVertImageList(list).GetItem();
    }
    class'BTGUI_ChatPing'.static.Send(self, GetChatPing(list, index));
}

protected function bool OnPingListClick(GUIComponent sender)
{
    local GUIVertImageList grid;

    grid = GUIVertImageList(sender);
    if (grid != none && !grid.InternalOnClick(sender)) {
        return false;
    }
    if (Controller.ShiftPressed && sender.IsInClientBounds()) {
        PingSelection(GUIListBase(sender));
        return true;
    }
    return grid != none;
}

function string GetChatPing(GUIComponent target, int index)
{
    return "";
}

function ShowPanel( bool bShow )
{
    super.ShowPanel( bShow );

    if( bShow && PlayerOwner().Level.NetMode == NM_Standalone )
    {
        PlayerOwner().SetPause( false );
    }
}
