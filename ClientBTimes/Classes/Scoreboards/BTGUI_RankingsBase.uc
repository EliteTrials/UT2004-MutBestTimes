class BTGUI_RankingsBase extends UT2K4TabPanel
    abstract;

static function BTClient_ClientReplication GetCRI(PlayerReplicationInfo PRI)
{
    if (PRI == none) {
        return none;
    }

    return class'BTClient_ClientReplication'.static.GetCRI(PRI);
}

delegate OnQueryPlayer(coerce string playerId);

function InitPanel()
{
    MyButton.Style = Controller.GetStyle("BTTabButton", MyButton.FontScale);
}

function bool InternalOnPreDrawLayout(Canvas C)
{
    local GUITabControl tabs;
    local float availableHeight;

    tabs = GUITabControl(MenuOwner);
    if (tabs == none) {
        return false;
    }

    // Native docking can extend panels to the tab control's owner's bottom.
    availableHeight = tabs.ActualTop() + tabs.ActualHeight() - ActualTop();
    if (availableHeight > 0 && availableHeight < ActualHeight()) {
        WinHeight = RelativeHeight(availableHeight);
        return true;
    }

    return false;
}

protected final function LayoutStatusFooter(GUIComponent rows, BTGUI_Footer footer)
{
    local GUITabControl tabs;
    local float bottom, height, top, inset, gap;

    bottom = ActualTop() + ActualHeight();
    tabs = GUITabControl(MenuOwner);
    if (tabs != none) {
        bottom = FMin(bottom, tabs.ActualTop() + tabs.ActualHeight());
    }

    height = FClamp((bottom - ActualTop())*0.038, 26.0, 40.0);
    inset = FClamp(ActualWidth()*0.012, 8.0, 16.0);
    gap = inset*0.75;
    top = bottom - height;
    if (top <= rows.ActualTop() + gap) {
        return;
    }

    footer.SetPosition(ActualLeft(), top, ActualWidth(), height, true);
    rows.SetPosition(ActualLeft(), rows.ActualTop(), ActualWidth(), top - gap - rows.ActualTop(), true);
}

defaultproperties
{
    OnPreDraw=InternalOnPreDrawLayout
}
