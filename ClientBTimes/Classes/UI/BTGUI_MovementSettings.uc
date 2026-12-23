// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_MovementSettings extends GUITabPanel;

var private automated BTGUI_SectionPanel SpeedHeading, JumpHeading, DodgeHeading, WeaponHeading;
var private automated moCheckBox
    cb_DisplaySpeed,
    cb_DisplaySpeedZUnit,
    cb_DisplaySpeedDeltas,
    cb_DisplayJumpTiming,
    cb_ShowDoubleJumpWindow,
    cb_DisplayLandingDistance,
    cb_DisplayDodgeTiming,
    cb_ShowDodgeInterval,
    cb_SingleDodgeProgressBar,
    cb_ShowDodgeClickTiming,
    cb_BufferDodgeDoubleClicks,
    cb_ShowDodgeDirectionalArrows,
    cb_DisplayFireRate;

var private automated BTGUI_ComboBox DodgeTimerPosition;
var private automated BTGUI_ComboBox DodgeBarPosition;
var private automated GUILabel DodgeTimerPositionLabel, DodgeBarWidthLabel, DodgeBarPositionLabel;
var private automated BTGUI_ColorSlider DodgeBarWidthSlider;
var private automated GUILabel DodgeBarWidthValue;
var private bool bLoadingSettings;

delegate OnSettingsChanged(GUIComponent sender);

function InitPanel()
{
    super.InitPanel();
    MyButton.StyleName = "BTTabButton";
    MyButton.Style = Controller.GetStyle(MyButton.StyleName, MyButton.FontScale);
    DodgeTimerPosition.AddItem("Crosshair");
    DodgeTimerPosition.AddItem("Midway");
    DodgeTimerPosition.AddItem("Above Speed");
    DodgeTimerPosition.OnChange = InternalOnChange;
    DodgeBarPosition.AddItem("Above");
    DodgeBarPosition.AddItem("Below");
    DodgeBarPosition.AddItem("Left");
    DodgeBarPosition.AddItem("Right");
    DodgeBarPosition.OnChange = InternalOnChange;
}

function InternalOnChange(GUIComponent sender)
{
    if (sender == DodgeBarWidthSlider) {
        DodgeBarWidthValue.Caption = string(int(DodgeBarWidthSlider.Value));
    }
    if (!bLoadingSettings) {
        OnSettingsChanged(sender);
    }
}

final function LoadBTConfig(BTClient_Config btConfig)
{
    bLoadingSettings = true;
    cb_DisplaySpeed.Checked(btConfig.bDisplaySpeed);
    cb_DisplaySpeedZUnit.Checked(btConfig.bDisplaySpeedZUnit);
    cb_DisplaySpeedDeltas.Checked(btConfig.bDisplaySpeedDeltas);
    cb_DisplayJumpTiming.Checked(btConfig.bDisplayJumpTiming);
    cb_ShowDoubleJumpWindow.Checked(btConfig.bShowDoubleJumpWindow);
    cb_DisplayLandingDistance.Checked(btConfig.bDisplayLandingDistance);
    cb_DisplayDodgeTiming.Checked(btConfig.bDisplayDodgeTiming);
    cb_ShowDodgeInterval.Checked(btConfig.bShowDodgeInterval);
    cb_SingleDodgeProgressBar.Checked(btConfig.bSingleDodgeProgressBar);
    DodgeBarWidthSlider.SetValue(btConfig.GetDodgeBarWidth());
    DodgeBarPosition.SetIndex(int(btConfig.DodgeBarPosition));
    DodgeBarWidthValue.Caption = string(int(DodgeBarWidthSlider.Value));
    cb_ShowDodgeClickTiming.Checked(btConfig.bShowDodgeClickTiming);
    cb_BufferDodgeDoubleClicks.Checked(btConfig.bBufferDodgeDoubleClicks);
    DodgeTimerPosition.SetIndex(int(btConfig.DodgeTimerPosition));
    cb_ShowDodgeDirectionalArrows.Checked(btConfig.bShowDodgeDirectionalArrows);
    cb_DisplayFireRate.Checked(btConfig.bDisplayFireRate);
    bLoadingSettings = false;
}

final function SaveBTConfig(BTClient_Config btConfig)
{
    btConfig.bDisplaySpeed = cb_DisplaySpeed.IsChecked();
    btConfig.bDisplaySpeedZUnit = cb_DisplaySpeedZUnit.IsChecked();
    btConfig.bDisplaySpeedDeltas = cb_DisplaySpeedDeltas.IsChecked();
    btConfig.bDisplayJumpTiming = cb_DisplayJumpTiming.IsChecked();
    btConfig.bShowDoubleJumpWindow = cb_ShowDoubleJumpWindow.IsChecked();
    btConfig.bDisplayLandingDistance = cb_DisplayLandingDistance.IsChecked();
    btConfig.bDisplayDodgeTiming = cb_DisplayDodgeTiming.IsChecked();
    btConfig.bShowDodgeInterval = cb_ShowDodgeInterval.IsChecked();
    btConfig.bSingleDodgeProgressBar = cb_SingleDodgeProgressBar.IsChecked();
    btConfig.DodgeBarWidth = DodgeBarWidthSlider.Value;
    switch (DodgeBarPosition.GetIndex()) {
        case 0: btConfig.DodgeBarPosition = DBP_Above; break;
        case 1: btConfig.DodgeBarPosition = DBP_Below; break;
        case 3: btConfig.DodgeBarPosition = DBP_Right; break;
        default: btConfig.DodgeBarPosition = DBP_Left; break;
    }
    btConfig.bShowDodgeClickTiming = cb_ShowDodgeClickTiming.IsChecked();
    btConfig.bBufferDodgeDoubleClicks = cb_BufferDodgeDoubleClicks.IsChecked();
    switch (DodgeTimerPosition.GetIndex()) {
        case 1:
            btConfig.DodgeTimerPosition = DTP_Midway;
            break;
        case 2:
            btConfig.DodgeTimerPosition = DTP_AboveSpeed;
            break;
        default:
            btConfig.DodgeTimerPosition = DTP_Crosshair;
            break;
    }
    btConfig.bShowDodgeDirectionalArrows = cb_ShowDodgeDirectionalArrows.IsChecked();
    btConfig.bDisplayFireRate = cb_DisplayFireRate.IsChecked();
}

defaultproperties
{
    Begin Object Class=BTGUI_SectionPanel Name=oSpeedHeading
        Caption="SPEED"
        WinLeft=0.000
        WinTop=0.015
        WinWidth=0.495
        WinHeight=0.280
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    SpeedHeading=oSpeedHeading

    Begin Object Class=BTGUI_SmallCheckBox Name=DisplaySpeed
        WinTop=0.085
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.050
        Caption="Show Speed"
        Hint="Show horizontal movement speed."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_DisplaySpeed=DisplaySpeed

    Begin Object Class=BTGUI_SmallCheckBox Name=DisplaySpeedZUnit
        WinTop=0.145
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.050
        Caption="Show Vertical Speed"
        Hint="Show vertical movement speed."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_DisplaySpeedZUnit=DisplaySpeedZUnit

    Begin Object Class=BTGUI_SmallCheckBox Name=DisplaySpeedDeltas
        WinTop=0.205
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.050
        Caption="Show Speed Changes"
        Hint="Show speed gained or lost after movement actions when a speed readout is enabled."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_DisplaySpeedDeltas=DisplaySpeedDeltas

    Begin Object Class=BTGUI_SectionPanel Name=oJumpHeading
        Caption="JUMPS AND LANDINGS"
        WinLeft=0.000
        WinTop=0.310
        WinWidth=0.495
        WinHeight=0.280
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    JumpHeading=oJumpHeading

    Begin Object Class=BTGUI_SmallCheckBox Name=DisplayJumpTiming
        WinTop=0.380
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.050
        Caption="Show Jump Timing"
        Hint="Show airtime and the double jump split above the crosshair."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_DisplayJumpTiming=DisplayJumpTiming

    Begin Object Class=BTGUI_SmallCheckBox Name=ShowDoubleJumpWindow
        WinTop=0.440
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.050
        Caption="Show Double Jump Indicator"
        Hint="Fill the arrows above the crosshair as the double jump window approaches."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_ShowDoubleJumpWindow=ShowDoubleJumpWindow

    Begin Object Class=BTGUI_SmallCheckBox Name=DisplayLandingDistance
        WinTop=0.500
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.050
        Caption="Show Landing Metrics"
        Hint="Show horizontal distance and airtime when you land."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_DisplayLandingDistance=DisplayLandingDistance

    Begin Object Class=BTGUI_SectionPanel Name=oDodgeHeading
        Caption="DODGES"
        WinLeft=0.505
        WinTop=0.015
        WinWidth=0.495
        WinHeight=0.650
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    DodgeHeading=oDodgeHeading

    Begin Object Class=BTGUI_SmallCheckBox Name=DisplayDodgeTiming
        WinTop=0.085
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="Show Dodge Timing"
        Hint="Show time after dodge input becomes ready. With game clock off, the usual lockout is 0.350 / 1.1 = 0.318s. Total Dodge Interval includes it."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_DisplayDodgeTiming=DisplayDodgeTiming

    Begin Object Class=GUILabel Name=oDodgeTimerPositionLabel
        WinTop=0.145
        WinLeft=0.519
        WinWidth=0.215
        WinHeight=0.050
        Caption="Timer Position"
        TextColor=(R=190,G=211,B=228,A=255)
        FontScale=FNS_Small
        TextFont="UT2SmallFont"
        bBoundToParent=true
        bScaleToParent=true
    End Object
    DodgeTimerPositionLabel=oDodgeTimerPositionLabel

    Begin Object Class=BTGUI_ComboBox Name=oDodgeTimerPosition
        WinTop=0.145
        WinLeft=0.735
        WinWidth=0.251
        WinHeight=0.050
        FontScale=FNS_Small
        bReadOnly=true
        Hint="Place the dodge timer near the crosshair, midway to the speed display, or above speed."
    End Object
    DodgeTimerPosition=oDodgeTimerPosition

    Begin Object Class=BTGUI_SmallCheckBox Name=ShowDodgeClickTiming
        WinTop=0.205
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="Show Dodge Click Timing"
        Hint="Show when you tap relative to dodge readiness beside the timer. Orange indicates a tap before input is allowed."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_ShowDodgeClickTiming=ShowDodgeClickTiming

    Begin Object Class=BTGUI_SmallCheckBox Name=ShowDodgeInterval
        WinTop=0.265
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="Show Total Dodge Interval"
        Hint="Include the cooldown in the dodge time. With the game clock off, the usual 0.318s cooldown plus 0.100s after ready gives about 0.418s."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_ShowDodgeInterval=ShowDodgeInterval

    Begin Object Class=BTGUI_SmallCheckBox Name=ShowDodgeDirectionalArrows
        WinTop=0.325
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="Show Dodge Directional Arrows"
        Hint="Show which directions you can wall dodge."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_ShowDodgeDirectionalArrows=ShowDodgeDirectionalArrows

    Begin Object Class=BTGUI_SmallCheckBox Name=BufferDodgeDoubleClicks
        WinTop=0.385
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="Buffer Dodge Double Clicks"
        Hint="Keep a cooldown tap for the matching second tap only after 0.385s from cooldown start."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_BufferDodgeDoubleClicks=BufferDodgeDoubleClicks

    Begin Object Class=BTGUI_SmallCheckBox Name=SingleDodgeProgressBar
        WinTop=0.445
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="Use Single Dodge Bar"
        Hint="Show one wide cooldown bar around the dodge time."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_SingleDodgeProgressBar=SingleDodgeProgressBar

    Begin Object Class=GUILabel Name=oDodgeBarWidthLabel
        Caption="Bar Width"
        TextColor=(R=190,G=211,B=228,A=255)
        FontScale=FNS_Small
        TextFont="UT2SmallFont"
        WinLeft=0.519
        WinTop=0.505
        WinWidth=0.190
        WinHeight=0.050
        bBoundToParent=true
        bScaleToParent=true
    End Object
    DodgeBarWidthLabel=oDodgeBarWidthLabel

    Begin Object Class=BTGUI_ColorSlider Name=oDodgeBarWidthSlider
        MinValue=21
        MaxValue=100
        Value=42
        WinLeft=0.710
        WinTop=0.505
        WinWidth=0.210
        WinHeight=0.050
        Hint="Set the single dodge bar width from 21 to 100."
        OnChange=InternalOnChange
    End Object
    DodgeBarWidthSlider=oDodgeBarWidthSlider

    Begin Object Class=GUILabel Name=oDodgeBarWidthValue
        Caption="42"
        TextColor=(R=190,G=211,B=228,A=255)
        TextAlign=TXTA_Right
        FontScale=FNS_Small
        TextFont="UT2SmallFont"
        WinLeft=0.925
        WinTop=0.505
        WinWidth=0.061
        WinHeight=0.050
        bBoundToParent=true
        bScaleToParent=true
    End Object
    DodgeBarWidthValue=oDodgeBarWidthValue

    Begin Object Class=GUILabel Name=oDodgeBarPositionLabel
        Caption="Bar Position"
        TextColor=(R=190,G=211,B=228,A=255)
        FontScale=FNS_Small
        TextFont="UT2SmallFont"
        WinLeft=0.519
        WinTop=0.565
        WinWidth=0.215
        WinHeight=0.050
        bBoundToParent=true
        bScaleToParent=true
    End Object
    DodgeBarPositionLabel=oDodgeBarPositionLabel

    Begin Object Class=BTGUI_ComboBox Name=oDodgeBarPosition
        WinLeft=0.735
        WinTop=0.565
        WinWidth=0.251
        WinHeight=0.050
        FontScale=FNS_Small
        bReadOnly=true
        Hint="Place the single dodge bar around the timer."
    End Object
    DodgeBarPosition=oDodgeBarPosition

    Begin Object Class=BTGUI_SectionPanel Name=oWeaponHeading
        Caption="WEAPONS"
        WinLeft=0.505
        WinTop=0.680
        WinWidth=0.495
        WinHeight=0.160
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    WeaponHeading=oWeaponHeading

    Begin Object Class=BTGUI_SmallCheckBox Name=DisplayFireRate
        WinTop=0.750
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="Show Weapon Cooldown"
        Hint="Show cooldown brackets and your last shot timing below the crosshair."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_DisplayFireRate=DisplayFireRate
}
