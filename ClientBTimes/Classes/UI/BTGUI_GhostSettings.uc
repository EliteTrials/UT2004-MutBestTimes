// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_GhostSettings extends GUITabPanel;

var private automated BTGUI_SectionPanel AppearanceHeading, PathTimersHeading;
var private automated moNumericEdit GhostFadeDistanceControl, GhostFadeTransitionDistanceControl, GhostOpacityControl;
var private automated moCheckBox bGhostPulsing, ShowPathTimers, ShowPathTimerIndex, ShowPathTimerArrows;

delegate OnSettingsChanged(GUIComponent sender);

function InitPanel()
{
    super.InitPanel();
    MyButton.StyleName = "BTTabButton";
    MyButton.Style = Controller.GetStyle(MyButton.StyleName, MyButton.FontScale);
    MyButton.OnRendered = DrawGhostTabIcon;
}

function InternalOnChange(GUIComponent sender)
{
    OnSettingsChanged(sender);
}

function DrawGhostTabIcon(Canvas C)
{
    local float left, top, width, height, iconSize;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local Color oldColor, iconColor;

    left = MyButton.ActualLeft();
    top = MyButton.ActualTop();
    width = MyButton.ActualWidth();
    height = MyButton.ActualHeight();
    iconSize = FMin(22.0, height*0.52);
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldStyle = C.Style;
    oldColor = C.DrawColor;

    if (MyButton.bActive) {
        iconColor = C.MakeColor(255, 209, 102, 255);
    } else if (MyButton.MenuState == MSAT_Watched) {
        iconColor = C.MakeColor(229, 245, 255, 255);
    } else {
        iconColor = C.MakeColor(175, 203, 214, 255);
    }

    C.SetOrigin(left, top);
    C.SetClip(width, height);
    C.Style = 5;
    C.DrawColor = iconColor;
    C.SetPos(8.0, (height - iconSize)*0.5);
    C.DrawTileClipped(
        Texture'RecordGhostIcon',
        iconSize,
        iconSize,
        0,
        0,
        64,
        64);

    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldColor;
}

final function LoadBTConfig(BTClient_Config config)
{
    GhostFadeDistanceControl.SetValue(Round(config.GhostFadeDistance));
    GhostFadeTransitionDistanceControl.SetValue(Round(config.GhostFadeTransitionDistance));
    GhostOpacityControl.SetValue(Round(config.GhostOpacityScaling*100.0));
    bGhostPulsing.Checked(config.bGhostPulsing);
    ShowPathTimers.Checked(config.bRenderPathTimers);
    ShowPathTimerIndex.Checked(config.bRenderPathTimerIndex);
    ShowPathTimerArrows.Checked(config.bShowGhostMarkerArrows);
}

final function SaveBTConfig(BTClient_Config config)
{
    config.GhostFadeDistance = GhostFadeDistanceControl.GetValue();
    config.GhostFadeTransitionDistance = GhostFadeTransitionDistanceControl.GetValue();
    config.GhostOpacityScaling = GhostOpacityControl.GetValue()/100.0;
    config.bGhostPulsing = bGhostPulsing.IsChecked();
    config.bRenderPathTimers = ShowPathTimers.IsChecked();
    config.bRenderPathTimerIndex = ShowPathTimerIndex.IsChecked();
    config.bShowGhostMarkerArrows = ShowPathTimerArrows.IsChecked();
}

defaultproperties
{
    Begin Object Class=BTGUI_SectionPanel Name=oAppearanceHeading
        Caption="GHOST APPEARANCE"
        WinLeft=0.000
        WinTop=0.015
        WinWidth=0.495
        WinHeight=0.390
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    AppearanceHeading=oAppearanceHeading

    Begin Object Class=moNumericEdit Name=oGhostFadeDistance
        Caption="Fade Distance"
        Hint="Ghosts become fully transparent within this distance of your pawn before fading back in."
        WinLeft=0.016
        WinTop=0.092
        WinWidth=0.459
        WinHeight=0.060
        FontScale=FNS_Small
        CaptionWidth=0.72
        MinValue=0
        MaxValue=512
        Step=32
        OnChange=InternalOnChange
    End Object
    GhostFadeDistanceControl=oGhostFadeDistance

    Begin Object Class=moNumericEdit Name=oGhostFadeTransitionDistance
        Caption="Fade Transition"
        Hint="Set how far ghosts take to fade back to full opacity."
        WinLeft=0.016
        WinTop=0.165
        WinWidth=0.459
        WinHeight=0.060
        FontScale=FNS_Small
        CaptionWidth=0.72
        MinValue=32
        MaxValue=1024
        Step=32
        OnChange=InternalOnChange
    End Object
    GhostFadeTransitionDistanceControl=oGhostFadeTransitionDistance

    Begin Object Class=moNumericEdit Name=oGhostOpacity
        Caption="Opacity Scaling"
        Hint="Adjust the ghost tint strength from 0 to 100 percent."
        WinLeft=0.016
        WinTop=0.238
        WinWidth=0.459
        WinHeight=0.060
        FontScale=FNS_Small
        CaptionWidth=0.72
        MinValue=0
        MaxValue=100
        Step=5
        OnChange=InternalOnChange
    End Object
    GhostOpacityControl=oGhostOpacity

    Begin Object Class=BTGUI_SmallCheckBox Name=oGhostPulsing
        Caption="Pulse Ghost Color"
        Hint="Blend between the ghost's record color and blue."
        WinLeft=0.016
        WinTop=0.311
        WinWidth=0.459
        WinHeight=0.050
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    bGhostPulsing=oGhostPulsing

    Begin Object Class=BTGUI_SectionPanel Name=oPathTimersHeading
        Caption="GHOST PATH TIMERS"
        WinTop=0.015
        WinLeft=0.505
        WinWidth=0.495
        WinHeight=0.285
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    PathTimersHeading=oPathTimersHeading

    Begin Object Class=BTGUI_SmallCheckBox Name=oShowPathTimers
        Caption="Show Path Timers"
        Hint="Show the timing markers along the record holder's ghost path."
        WinLeft=0.519
        WinTop=0.085
        WinWidth=0.467
        WinHeight=0.050
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    ShowPathTimers=oShowPathTimers

    Begin Object Class=BTGUI_SmallCheckBox Name=oShowPathTimerIndex
        Caption="Show Timer Numbers"
        Hint="Show each path timer's sequence number beside its time."
        WinLeft=0.519
        WinTop=0.145
        WinWidth=0.467
        WinHeight=0.050
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    ShowPathTimerIndex=oShowPathTimerIndex

    Begin Object Class=BTGUI_SmallCheckBox Name=oShowPathTimerArrows
        Caption="Show Direction Arrows"
        Hint="Show the direction of travel above ghost path timers."
        WinLeft=0.519
        WinTop=0.205
        WinWidth=0.467
        WinHeight=0.050
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    ShowPathTimerArrows=oShowPathTimerArrows
}
