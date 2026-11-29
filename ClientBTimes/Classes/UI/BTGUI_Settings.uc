// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_Settings extends BTGUI_TabBase;

var private automated BTGUI_SectionPanel TimersHeading, DisplayHeading, SoundHeading, GameplayHeading;
var private automated GUILabel TickSoundLabel, LastTickSoundLabel, ToggleKeyLabel;

var automated GUIButton
    b_Save,
    b_Reset;

var automated moCheckBox
    cb_ShowZoneActors,
    cb_ShowGhostMarkerArrows,
    cb_FadeTextColors,
    cb_OIF,
    cb_OTied,
    cb_OIN,
    cb_PT,
    cb_TimeCountDown,
    cb_PTS,
    cb_DFT,
    cb_PM,
    cb_ABV,
    cb_RenderPathTimers, cb_RenderPathTimerIndexes,
    cb_DisplaySpeed, cb_DisplaySpeedZUnit,
    cb_DisplayFireRate, cb_DisplayDodgeTiming, cb_DodgeTimerAboveSpeed,
    cb_ShowDodgeDirectionalArrows, cb_DisplayPlayerExperience;

var automated GUIEditBox
    eb_TickSound,
    eb_LastTickSound,
    eb_FailSound,
    eb_TiedSound,
    eb_SucceedSound,
    eb_ToggleKey;

function InitPanel()
{
    super.InitPanel();
    LoadBTConfig();
}

function bool InternalOnClick( GUIComponent Sender )
{
    if( Sender == b_Save )
    {
        DisableComponent( b_Save );
        SaveBTConfig();
        return true;
    }
    else if( Sender == b_Reset )
    {
        DisableComponent( b_Reset );
        ResetBTConfig();
        LoadBTConfig();
        return true;
    }
    return false;
}

function InternalOnChange( GUIComponent Sender )
{
    EnableComponent( b_Save );
    EnableComponent( b_Reset );
}

private function ResetBTConfig()
{
    class'BTClient_Config'.static.FindSavedData().ResetSavedData();
}

private function LoadBTConfig()
{
    local BTClient_Config btConfig;

    btConfig = class'BTClient_Config'.static.FindSavedData();
    cb_ShowZoneActors.Checked( btConfig.bShowZoneActors );
    cb_ShowGhostMarkerArrows.Checked(btConfig.bShowGhostMarkerArrows);
    cb_FadeTextColors.Checked( btConfig.bFadeTextColors );
    cb_OIF.Checked( btConfig.bDisplayFail );
    cb_OTied.Checked(btConfig.bDisplayTied);
    cb_OIN.Checked( btConfig.bDisplayNew );
    cb_PT.Checked( btConfig.bBaseTimeLeftOnPersonal );
    cb_TimeCountDown.Checked(btConfig.bTimeCountDown);
    cb_PTS.Checked( btConfig.bPlayTickSounds );
    cb_DFT.Checked( btConfig.bDisplayFullTime );
    cb_PM.Checked( btConfig.bProfesionalMode );
    cb_ABV.Checked( btConfig.bAutoBehindView );

    eb_TickSound.SetText( string(btConfig.TickSound) );
    eb_LastTickSound.SetText( string(btConfig.LastTickSound) );
    eb_FailSound.SetText( string(btConfig.FailSound) );
    eb_TiedSound.SetText(string(btConfig.TiedSound));
    eb_SucceedSound.SetText( string(btConfig.NewSound) );
    eb_ToggleKey.SetText( class'Interactions'.static.GetFriendlyName( btConfig.RankingTableKey ) );

    cb_RenderPathTimers.Checked( btConfig.bRenderPathTimers );
    cb_RenderPathTimerIndexes.Checked( btConfig.bRenderPathTimerIndex );
    cb_DisplaySpeed.Checked(btConfig.bDisplaySpeed);
    cb_DisplaySpeedZUnit.Checked(btConfig.bDisplaySpeedZUnit);
    cb_DisplayFireRate.Checked(btConfig.bDisplayFireRate);
    cb_DisplayDodgeTiming.Checked(btConfig.bDisplayDodgeTiming);
    cb_DodgeTimerAboveSpeed.Checked(btConfig.bDodgeTimerAboveSpeed);
    cb_ShowDodgeDirectionalArrows.Checked(btConfig.bShowDodgeDirectionalArrows);
    cb_DisplayPlayerExperience.Checked(btConfig.bDisplayPlayerExperience);
}

private function SaveBTConfig()
{
    local BTClient_Config btConfig;

    btConfig = class'BTClient_Config'.static.FindSavedData();
    btConfig.bShowZoneActors = cb_ShowZoneActors.IsChecked();
    btConfig.bShowGhostMarkerArrows = cb_ShowGhostMarkerArrows.IsChecked();
    btConfig.bFadeTextColors = cb_FadeTextColors.IsChecked();
    btConfig.bDisplayFail = cb_OIF.IsChecked();
    btConfig.bDisplayTied = cb_OTied.IsChecked();
    btConfig.bDisplayNew = cb_OIN.IsChecked();
    btConfig.bBaseTimeLeftOnPersonal = cb_PT.IsChecked();
    btConfig.bTimeCountDown = cb_TimeCountDown.IsChecked();
    btConfig.bPlayTickSounds = cb_PTS.IsChecked();
    btConfig.bDisplayFullTime = cb_DFT.IsChecked();
    btConfig.bProfesionalMode = cb_PM.IsChecked();
    btConfig.bAutoBehindView = cb_ABV.IsChecked();
    btConfig.TickSound = Sound(DynamicLoadObject( eb_TickSound.GetText(), Class'Sound', True ));
    btConfig.LastTickSound = Sound(DynamicLoadObject( eb_LastTickSound.GetText(), Class'Sound', True ));
    btConfig.FailSound = Sound(DynamicLoadObject( eb_FailSound.GetText(), Class'Sound', True ));
    btConfig.TiedSound = Sound(DynamicLoadObject(eb_TiedSound.GetText(), Class'Sound', True));
    btConfig.NewSound = Sound(DynamicLoadObject( eb_SucceedSound.GetText(), Class'Sound', True ));
    btConfig.RankingTableKey = btConfig.static.ConvertToKey( eb_ToggleKey.GetText() );
    btConfig.bRenderPathTimers = cb_RenderPathTimers.IsChecked();
    btConfig.bRenderPathTimerIndex = cb_RenderPathTimerIndexes.IsChecked();
    btConfig.bDisplaySpeed = cb_DisplaySpeed.IsChecked();
    btConfig.bDisplaySpeedZUnit = cb_DisplaySpeedZUnit.IsChecked();
    btConfig.bDisplayFireRate = cb_DisplayFireRate.IsChecked();
    btConfig.bDisplayDodgeTiming = cb_DisplayDodgeTiming.IsChecked();
    btConfig.bDodgeTimerAboveSpeed = cb_DodgeTimerAboveSpeed.IsChecked();
    btConfig.bShowDodgeDirectionalArrows = cb_ShowDodgeDirectionalArrows.IsChecked();
    btConfig.bDisplayPlayerExperience = cb_DisplayPlayerExperience.IsChecked();
    btConfig.SaveConfig();

    PlayerOwner().ConsoleCommand("UpdateToggleKey");
}

defaultproperties
{
    Begin Object Class=BTGUI_SectionPanel Name=oTimersHeading
        Caption="TIMERS"
        WinLeft=0.000
        WinTop=0.01
        WinWidth=0.495
        WinHeight=0.597
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    TimersHeading=oTimersHeading

    Begin Object Class=moCheckBox Name=TimeCountDown
        WinTop=0.085
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.043
        Caption="Countdown Timer"
        Hint="Show the remaining time to the map's best time, or your personal best on solo trials when enabled below."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_TimeCountDown=TimeCountDown

    Begin Object class=moCheckBox name=PT
        WinTop=0.132
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.043
        Caption="Use Personal Best as Target"
        Hint="When Countdown Timer is enabled, count down to your personal best on any trial where you have one; otherwise show elapsed time."
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_PT=PT

    Begin Object class=moCheckBox name=DFT
        WinTop=0.179
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.043
        Caption="Render Full Timer"
        Hint="The record timer will render all decimals, even if they are null e.g. 00:00:10.41"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_DFT=DFT

    Begin Object class=moCheckBox name=FadeTextColors
        WinTop=0.226
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.043
        Caption="Animate Timer Colors"
        Hint="Timer colors will be animated"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_FadeTextColors=FadeTextColors

    Begin Object class=moCheckBox name=cbRenderPathTimers
        WinTop=0.273
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.043
        Caption="Draw Path Timers"
        Hint="Path Timers of the #1 Ghost's path will be drawn"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_RenderPathTimers=cbRenderPathTimers

    Begin Object class=moCheckBox name=cbRenderPathTimerIndex
        WinTop=0.320
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.043
        Caption="Draw Path Timer Index"
        Hint="Path Timers will be drawn with their index number next to its time"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_RenderPathTimerIndexes=cbRenderPathTimerIndex

    Begin Object class=moCheckBox name=ShowGhostMarkerArrows
        WinTop=0.367
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.043
        Caption="Draw Path Timer Directional Arrows"
        Hint="Show the direction of travel above ghost path timers"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_ShowGhostMarkerArrows=ShowGhostMarkerArrows

    Begin Object class=moCheckBox name=DisplayFireRate
        WinTop=0.414
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.043
        Caption="Show Weapon Cooldown"
        Hint="Show cooldown brackets and your last shot timing below the crosshair"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_DisplayFireRate=DisplayFireRate

    Begin Object Class=moCheckBox Name=DisplayDodgeTiming
        WinTop=0.461
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.043
        Caption="Show Dodge Timing"
        Hint="Show dodge recovery and early input timing"
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_DisplayDodgeTiming=DisplayDodgeTiming

    Begin Object Class=moCheckBox Name=DodgeTimerAboveSpeed
        WinTop=0.508
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.043
        Caption="Dodge Timer Above Speed"
        Hint="Place the dodge timer above the speed widget"
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_DodgeTimerAboveSpeed=DodgeTimerAboveSpeed

    Begin Object Class=moCheckBox Name=ShowDodgeDirectionalArrows
        WinTop=0.555
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.043
        Caption="Show Dodge Directional Arrows"
        Hint="Show which directions you can wall dodge"
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_ShowDodgeDirectionalArrows=ShowDodgeDirectionalArrows

    Begin Object Class=BTGUI_SectionPanel Name=oDisplayHeading
        Caption="DISPLAY"
        WinLeft=0.000
        WinTop=0.620
        WinWidth=0.495
        WinHeight=0.245
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    DisplayHeading=oDisplayHeading

    Begin Object class=moCheckBox name=ShowZoneActors
        WinTop=0.673
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.043
        Caption="Show Zone Actors"
        Hint="Common invisible actors within your current zone will be drawn in wireframe or as an icon if no mesh is available"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_ShowZoneActors=ShowZoneActors

    Begin Object class=moCheckBox name=DisplaySpeed
        WinTop=0.720
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.043
        Caption="Show Speed"
        Hint="Display your horizontal movement speed on the HUD"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_DisplaySpeed=DisplaySpeed

    Begin Object class=moCheckBox name=DisplaySpeedZUnit
        WinTop=0.767
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.043
        Caption="Show Vertical Speed"
        Hint="Add vertical speed and the uu/s unit to the HUD speed display"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_DisplaySpeedZUnit=DisplaySpeedZUnit

    Begin Object class=moCheckBox name=DisplayPlayerExperience
        WinTop=0.814
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.043
        Caption="Show Level and Experience"
        Hint="Display the player's level, experience progress, and recent experience changes"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_DisplayPlayerExperience=DisplayPlayerExperience

    Begin Object Class=BTGUI_SectionPanel Name=oSoundHeading
        Caption="SOUNDS"
        WinLeft=0.505
        WinTop=0.01
        WinWidth=0.495
        WinHeight=0.490
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    SoundHeading=oSoundHeading

    Begin Object class=moCheckBox name=PTS
        WinTop=0.085
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.048125
        Caption="Play Tick Sounds"
        Hint="Play a tick sound for every second of the last 10 seconds"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_PTS=PTS

    Begin Object Class=GUILabel Name=oTickSoundLabel
        Caption="Timer Tick"
        WinLeft=0.519
        WinTop=0.145
        WinWidth=0.165
        WinHeight=0.05
        TextAlign=TXTA_Left
        TextFont="UT2SmallFont"
        TextColor=(R=166,G=205,B=225,A=255)
        bTransparent=true
    End Object
    TickSoundLabel=oTickSoundLabel

    Begin Object class=GUIEditBox name=TickSound
        bScaleToParent=True
        bBoundToParent=True
        WinTop=0.145
        WinLeft=0.695
        WinWidth=0.291
        WinHeight=0.050000
        FontScale=FNS_Small
        Hint="Path to the sound to play for timer ticks"
        OnChange=InternalOnChange
    End Object
    eb_TickSound=TickSound

    Begin Object Class=GUILabel Name=oLastTickSoundLabel
        Caption="Final Tick"
        WinLeft=0.519
        WinTop=0.205
        WinWidth=0.165
        WinHeight=0.05
        TextAlign=TXTA_Left
        TextFont="UT2SmallFont"
        TextColor=(R=166,G=205,B=225,A=255)
        bTransparent=true
    End Object
    LastTickSoundLabel=oLastTickSoundLabel

    Begin Object class=GUIEditBox name=LastTickSound
        bScaleToParent=True
        bBoundToParent=True
        WinTop=0.205
        WinLeft=0.695
        WinWidth=0.291
        WinHeight=0.050000
        FontScale=FNS_Small
        Hint="Path to the final sound to play for timer ticks"
        OnChange=InternalOnChange
    End Object
    eb_LastTickSound=LastTickSound

    Begin Object class=moCheckBox name=OIF
        WinTop=0.265
        WinLeft=0.519
        WinWidth=0.165
        WinHeight=0.048125
        Caption="Record Missed"
        Hint="Record failure notifications will play a sound"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_OIF=OIF

    Begin Object class=GUIEditBox name=FailSound
        bScaleToParent=True
        bBoundToParent=True
        WinTop=0.265
        WinLeft=0.695
        WinWidth=0.291
        WinHeight=0.050000
        FontScale=FNS_Small
        Hint="Path to the sound to play on a record failure"
        OnChange=InternalOnChange
    End Object
    eb_FailSound=FailSound

    Begin Object class=moCheckBox name=OTied
        WinTop=0.385
        WinLeft=0.519
        WinWidth=0.165
        WinHeight=0.048125
        Caption="Record Tied"
        Hint="Tied record notifications will play a sound"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_OTied=OTied

    Begin Object class=GUIEditBox name=TiedSound
        bScaleToParent=True
        bBoundToParent=True
        WinTop=0.385
        WinLeft=0.695
        WinWidth=0.291
        WinHeight=0.050000
        FontScale=FNS_Small
        Hint="Path to the sound to play when a record is tied"
        OnChange=InternalOnChange
    End Object
    eb_TiedSound=TiedSound

    Begin Object class=moCheckBox name=OIN
        WinTop=0.325
        WinLeft=0.519
        WinWidth=0.165
        WinHeight=0.048125
        Caption="New Record"
        Hint="New record notifications will play a sound"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_OIN=OIN

    Begin Object class=GUIEditBox name=SucceedSound
        bScaleToParent=True
        bBoundToParent=True
        WinTop=0.325
        WinLeft=0.695
        WinWidth=0.291
        WinHeight=0.050000
        FontScale=FNS_Small
        Hint="Path to the sound to play on a new record"
        OnChange=InternalOnChange
    End Object
    eb_SucceedSound=SucceedSound

    Begin Object Class=BTGUI_SectionPanel Name=oGameplayHeading
        Caption="GAMEPLAY"
        WinLeft=0.505
        WinTop=0.510
        WinWidth=0.495
        WinHeight=0.355
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    GameplayHeading=oGameplayHeading

    Begin Object class=moCheckBox name=PM
        WinTop=0.575
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.048125
        Caption="Professional Mode"
        Hint="Hides all players and mutes most player caused sounds"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_PM=PM

    Begin Object class=moCheckBox name=ABV
        WinTop=0.635
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.048125
        Caption="Auto Behind View"
        Hint="Will automatically switch your camera to \"BehindView\" on spawn"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_ABV=ABV

    Begin Object Class=GUILabel Name=oToggleKeyLabel
        Caption="Leaderboard Key"
        WinLeft=0.519
        WinTop=0.695
        WinWidth=0.165
        WinHeight=0.05
        TextAlign=TXTA_Left
        TextFont="UT2SmallFont"
        TextColor=(R=166,G=205,B=225,A=255)
        bTransparent=true
    End Object
    ToggleKeyLabel=oToggleKeyLabel

    Begin Object class=GUIEditBox name=ToggleKey
        bScaleToParent=True
        bBoundToParent=True
        WinTop=0.695
        WinLeft=0.695
        WinWidth=0.291
        WinHeight=0.050000
        FontScale=FNS_Small
        Hint="Key to open the leaderboards"
        OnChange=InternalOnChange
    End Object
    eb_ToggleKey=ToggleKey

    Begin Object class=GUIButton name=ResetButton
        Caption="Reset"
        WinTop=0.870000
        WinLeft=0.000000
        WinWidth=0.130000
        WinHeight=0.050000
        OnClick=InternalOnClick
        OnChange=InternalOnChange
        Hint="Restore all settings back to their default values"
    End Object
    b_Reset=ResetButton

    Begin Object class=GUIButton name=SaveButton
        Caption="Save"
        WinTop=0.870000
        WinLeft=0.870000
        WinWidth=0.130000
        WinHeight=0.050000
        Hint="Save all settings"
        OnClick=InternalOnClick
    End Object
    b_Save=SaveButton
}
