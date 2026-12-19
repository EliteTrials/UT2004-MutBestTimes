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
    cb_DodgeTimerAboveSpeed,
    cb_ShowDodgeDirectionalArrows,
    cb_DisplayFireRate;

delegate OnSettingsChanged(GUIComponent sender);

function InitPanel()
{
    super.InitPanel();
    MyButton.StyleName = "BTTabButton";
    MyButton.Style = Controller.GetStyle(MyButton.StyleName, MyButton.FontScale);
}

function InternalOnChange(GUIComponent sender)
{
    OnSettingsChanged(sender);
}

final function LoadBTConfig(BTClient_Config btConfig)
{
    cb_DisplaySpeed.Checked(btConfig.bDisplaySpeed);
    cb_DisplaySpeedZUnit.Checked(btConfig.bDisplaySpeedZUnit);
    cb_DisplaySpeedDeltas.Checked(btConfig.bDisplaySpeedDeltas);
    cb_DisplayJumpTiming.Checked(btConfig.bDisplayJumpTiming);
    cb_ShowDoubleJumpWindow.Checked(btConfig.bShowDoubleJumpWindow);
    cb_DisplayLandingDistance.Checked(btConfig.bDisplayLandingDistance);
    cb_DisplayDodgeTiming.Checked(btConfig.bDisplayDodgeTiming);
    cb_ShowDodgeInterval.Checked(btConfig.bShowDodgeInterval);
    cb_DodgeTimerAboveSpeed.Checked(btConfig.bDodgeTimerAboveSpeed);
    cb_ShowDodgeDirectionalArrows.Checked(btConfig.bShowDodgeDirectionalArrows);
    cb_DisplayFireRate.Checked(btConfig.bDisplayFireRate);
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
    btConfig.bDodgeTimerAboveSpeed = cb_DodgeTimerAboveSpeed.IsChecked();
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
        WinHeight=0.340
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
        Hint="Show dodge recovery and early input timing."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_DisplayDodgeTiming=DisplayDodgeTiming

    Begin Object Class=BTGUI_SmallCheckBox Name=ShowDodgeInterval
        WinTop=0.145
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="Show Total Dodge Interval"
        Hint="Show the time between successful dodges alongside the recovery delta."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_ShowDodgeInterval=ShowDodgeInterval

    Begin Object Class=BTGUI_SmallCheckBox Name=DodgeTimerAboveSpeed
        WinTop=0.205
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="Dodge Timer Above Speed"
        Hint="Place the dodge timer above the speed widget."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_DodgeTimerAboveSpeed=DodgeTimerAboveSpeed

    Begin Object Class=BTGUI_SmallCheckBox Name=ShowDodgeDirectionalArrows
        WinTop=0.265
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="Show Dodge Directional Arrows"
        Hint="Show which directions you can wall dodge."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_ShowDodgeDirectionalArrows=ShowDodgeDirectionalArrows

    Begin Object Class=BTGUI_SectionPanel Name=oWeaponHeading
        Caption="WEAPONS"
        WinLeft=0.505
        WinTop=0.370
        WinWidth=0.495
        WinHeight=0.160
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    WeaponHeading=oWeaponHeading

    Begin Object Class=BTGUI_SmallCheckBox Name=DisplayFireRate
        WinTop=0.440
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
