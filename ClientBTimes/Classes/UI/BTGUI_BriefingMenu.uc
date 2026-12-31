class BTGUI_BriefingMenu extends BTGUI_ScoreboardBase;

var private automated BTGUI_BriefingTabs BriefingPanel;
var private automated BTGUI_SectionPanel WindowBackground;
var private BTClient_ClientReplication Client;
var private bool bPlay, bRace;

event Free()
{
    Client = none;
    super.Free();
}

event Opened(GUIComponent sender)
{
    super.Opened(sender);
    Client = class'BTClient_ClientReplication'.static.GetRep(PlayerOwner());
    BriefingPanel.SetArrivalPresentation();
    BriefingPanel.OnCurrentTrialPlayRequested = StartCurrentTrial;
    BriefingPanel.ShowPanel(true);
}

private function StartCurrentTrial(bool bRacePersonalBest)
{
    bPlay = true;
    bRace = bRacePersonalBest;
    Controller.CloseMenu(false);
}

event Closed(GUIComponent sender, bool bCancelled)
{
    BriefingPanel.OnCurrentTrialPlayRequested = none;
    BriefingPanel.ShowPanel(false);
    if (Client != none) {
        Client.ServerFinishTrialBriefing(bPlay, bRace);
    }
    super.Closed(sender, bCancelled);
}

function bool InternalOnPreDraw(Canvas C)
{
    local float x, top, bottom, width, height;

    width = ActualWidth();
    height = ActualHeight();
    x = ActualLeft() + 6.0;
    top = ActualTop() + FMax(t_WindowTitle.ActualHeight(), t_WindowTitle.WinHeight*height);
    bottom = ActualTop() + height - 6.0;
    width -= 12.0;
    if (bottom > top && width > 0.0) {
        BriefingPanel.SetPosition(x, top, width, bottom - top, true);
    }
    return super.InternalOnPreDraw(C);
}

defaultproperties
{
    WindowName="BestTimes Liandri Trial Briefing"
    bPersistent=false
    bAllowedAsLast=true
    bCaptureInput=true
    bMoveAllowed=true
    bResizeWidthAllowed=true
    bResizeHeightAllowed=true

    WinLeft=0.15
    WinTop=0.10
    WinWidth=0.70
    WinHeight=0.80
    FadeTime=1.0
    MinPageHeight=0.4
    MinPageWidth=0.3

    Begin Object Class=BTGUI_SectionPanel Name=oWindowBackground
        WinLeft=0.0
        WinTop=0.0
        WinWidth=1.0
        WinHeight=1.0
        bBoundToParent=true
        bScaleToParent=true
        bUseGradient=true
        bDrawBody=true
        bDrawBorder=false
        BodyTint=(R=16,G=42,B=61,A=124)
        GradientTint=(R=16,G=42,B=61,A=124)
        HeaderHeight=0
        RenderWeight=0.05
    End Object
    WindowBackground=oWindowBackground

    Begin Object Class=BTGUI_BriefingTabs Name=oBriefingPanel
        WinLeft=0.0
        WinTop=0.044
        WinWidth=1.0
        WinHeight=0.949
        bBoundToParent=true
        bScaleToParent=true
    End Object
    BriefingPanel=oBriefingPanel
}
