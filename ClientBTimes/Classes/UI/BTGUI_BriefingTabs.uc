// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_BriefingTabs extends BTGUI_TabBase;

var private automated GUITabControl Tabs;
var private BTGUI_Briefing Briefing;

delegate OnBriefingLoaded(BTClient_ClientReplication client);
delegate OnCurrentTrialPlayRequested(bool bRacePersonalBest);

function InitPanel()
{
    local BTGUI_Changelog changelog;

    super.InitPanel();
    if (Briefing != none) {
        return;
    }
    Controller.RegisterStyle(class'BTClient_STY_LeadingTabButton', true);
    Briefing = BTGUI_Briefing(Tabs.AddTab("  Briefing", string(class'BTGUI_Briefing'),, "Player and trial briefing"));
    if (Briefing != none) {
        Briefing.OnBriefingLoaded = ForwardBriefing;
        Briefing.OnCurrentTrialPlayRequested = ForwardPlay;
    }
    changelog = BTGUI_Changelog(Tabs.AddTab("Changelog", string(class'BTGUI_Changelog'),, "Changes since v7c"));
    if (changelog != none) {
        StyleTab(changelog);
    }
    if (Briefing != none) {
        StyleTab(Briefing, true);
        Tabs.ActivateTabByPanel(Briefing, true);
    }
}

private function StyleTab(BTGUI_TabBase tab, optional bool bLeading)
{
    if (bLeading) {
        tab.MyButton.StyleName = "BTLeadingTabButton";
    } else {
        tab.MyButton.StyleName = "BTTabButton";
    }
    tab.MyButton.Style = Controller.GetStyle(tab.MyButton.StyleName, tab.MyButton.FontScale);
}

final function SetArrivalPresentation()
{
    if (Briefing == none) {
        InitPanel();
    }
    if (Briefing != none) {
        Briefing.SetArrivalPresentation();
    }
}

private function ForwardBriefing(BTClient_ClientReplication client)
{
    OnBriefingLoaded(client);
}

private function ForwardPlay(bool bRacePersonalBest)
{
    OnCurrentTrialPlayRequested(bRacePersonalBest);
}

event Free()
{
    if (Briefing != none) {
        Briefing.OnBriefingLoaded = none;
        Briefing.OnCurrentTrialPlayRequested = none;
    }
    Briefing = none;
    super.Free();
}

defaultproperties
{
    Begin Object Class=GUITabControl Name=oTabs
        WinLeft=0.0
        WinTop=0.0
        WinWidth=1.0
        WinHeight=1.0
        TabHeight=0.055
        bBoundToParent=true
        bScaleToParent=true
        bDockPanels=true
        bFillBackground=false
        BackgroundStyleName=""
    End Object
    Tabs=oTabs
}
