class BTGUI_BriefingMenu extends BTGUI_ScoreboardBase;

var private automated BTGUI_BriefingTabs BriefingPanel;
var private automated BTGUI_SectionPanel WindowBackground;
var private automated GUIButton PlayButton;
var private automated GUILabel PlayButtonLabel;
var private automated BTGUI_PersonalGhostToggle RaceCheck;

var private BTClient_ClientReplication Client;
var private bool bPlay, bRace;

event Free()
{
    Client = none;
    super.Free();
}

event InitComponent(GUIController controller, GUIComponent owner)
{
    super.InitComponent(controller, owner);
    PlayButton.SetFriendlyLabel(PlayButtonLabel);
    PlayButton.Caption = "";
}

event Opened(GUIComponent sender)
{
    super.Opened(sender);
    Client = class'BTClient_ClientReplication'.static.GetRep(PlayerOwner());
    PlayButton.DisableMe();
    PlayButton.SetVisibility(false);
    PlayButtonLabel.SetVisibility(false);
    RaceCheck.SetVisibility(false);
    BriefingPanel.SetArrivalPresentation();
    BriefingPanel.OnBriefingLoaded = ReceiveBriefing;
    BriefingPanel.OnCurrentTrialPlayRequested = StartCurrentTrial;
    BriefingPanel.ShowPanel(true);
}

private function ReceiveBriefing(BTClient_ClientReplication briefingClient)
{
    local BTClient_ClientReplication.sTrialBriefing briefing;

    if (Client != briefingClient || !Client.bOpenTrialBriefing) {
        return;
    }

    briefing = Client.TrialBriefing;
    PlayButtonLabel.Caption = Caps(Eval(!briefing.bImprove, "Join", Eval(briefing.bHasImproveRecord, "Play, Improve", "Play")));
    PlayButtonLabel.Style = Controller.GetStyle("BTPrimaryButton", PlayButtonLabel.FontScale);
    PlayButton.Style = Controller.GetStyle("BTPrimaryButton", PlayButton.FontScale);
    PlayButton.SetVisibility(briefing.WeeklyMap != "");
    PlayButtonLabel.SetVisibility(PlayButton.bVisible);
    RaceCheck.SetVisibility(briefing.WeeklyMap != "" && briefing.bCanRacePersonalBest);
    if (briefing.WeeklyMap != "") {
        PlayButton.EnableMe();
    }
}

private function bool StartPlaying(GUIComponent sender)
{
    bPlay = true;
    bRace = RaceCheck.bVisible && RaceCheck.bRacePersonalBest;
    Controller.CloseMenu(false);
    return true;
}

private function StartCurrentTrial(bool bRacePersonalBest)
{
    bPlay = true;
    bRace = bRacePersonalBest;
    Controller.CloseMenu(false);
}

event Closed(GUIComponent sender, bool bCancelled)
{
    BriefingPanel.OnBriefingLoaded = none;
    BriefingPanel.OnCurrentTrialPlayRequested = none;
    BriefingPanel.ShowPanel(false);
    if (Client != none) {
        Client.ServerFinishTrialBriefing(bPlay, bRace);
    }
    super.Closed(sender, bCancelled);
}

function bool InternalOnPreDraw(Canvas C)
{
    local float x, top, bottom, width, height, inset, gap, right;
    local float buttonTop, buttonWidth, ghostWidth, buttonHeight;

    width = ActualWidth();
    height = ActualHeight();
    x = ActualLeft();
    top = ActualTop() + FMax(t_WindowTitle.ActualHeight(), t_WindowTitle.WinHeight*height);
    bottom = ActualTop() + height;
    if (PlayButton.bVisible) {
        inset = FClamp(width*0.012, 8.0, 16.0);
        gap = FClamp(inset*0.75, 6.0, 12.0);
        buttonHeight = FClamp(height*0.038, 26.0, 40.0);
        buttonWidth = FClamp(width*0.16, 120.0, 210.0);
        buttonTop = bottom - inset - buttonHeight;
        right = x + width - inset;
        if (RaceCheck.bVisible) {
            ghostWidth = RaceCheck.GetPreferredWidth(buttonHeight);
            RaceCheck.SetPosition(right - ghostWidth, buttonTop, ghostWidth, buttonHeight, true);
            right -= ghostWidth + gap;
        }
        PlayButton.SetPosition(right - buttonWidth, buttonTop, buttonWidth, buttonHeight, true);
        bottom -= buttonHeight + gap;
    }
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
        WinHeight=0.956
        bBoundToParent=true
        bScaleToParent=true
    End Object
    BriefingPanel=oBriefingPanel

    Begin Object Class=BTGUI_PersonalGhostToggle Name=oRaceCheck
        WinWidth=0.0
        WinHeight=0.0
        bVisible=false
        RenderWeight=0.4
    End Object
    RaceCheck=oRaceCheck

    Begin Object Class=GUIButton Name=oPlayButton
        WinLeft=0.79
        WinTop=0.914
        WinWidth=0.186
        WinHeight=0.061
        bBoundToParent=true
        bScaleToParent=true
        StyleName="BTPrimaryButton"
        FontScale=FNS_Medium
        CaptionAlign=TXTA_Center
        bAutoShrink=false
        bVisible=false
        RenderWeight=0.4
        Caption=""
        OnClick=StartPlaying
    End Object
    PlayButton=oPlayButton

    Begin Object Class=GUILabel Name=oPlayButtonLabel
        WinLeft=0.79
        WinTop=0.914
        WinWidth=0.186
        WinHeight=0.061
        bBoundToParent=true
        bScaleToParent=true
        StyleName="BTPrimaryButton"
        FontScale=FNS_Medium
        TextAlign=TXTA_Center
        VertAlign=TXTA_Center
        bMultiLine=true
        bAcceptsInput=false
        bVisible=false
        RenderWeight=0.41
    End Object
    PlayButtonLabel=oPlayButtonLabel

}
