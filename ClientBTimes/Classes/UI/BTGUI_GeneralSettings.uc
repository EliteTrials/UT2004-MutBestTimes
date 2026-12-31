// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_GeneralSettings extends GUITabPanel;

var private automated BTGUI_SectionPanel TimersHeading, DisplayHeading, SoundHeading, GameplayHeading;
var private automated GUILabel ToggleKeyLabel;

var private automated moCheckBox
    cb_ShowZoneActors,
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
    cb_DisplayPlayerExperience,
    cb_DisplayGameClockTimers;

var private automated GUIEditBox eb_ToggleKey;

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
    cb_ShowZoneActors.Checked( btConfig.bShowZoneActors );
    cb_FadeTextColors.Checked( btConfig.bFadeTextColors );
    cb_OIF.Checked( btConfig.bPlayMissedCue );
    cb_OTied.Checked(btConfig.bPlayTiedCue);
    cb_OIN.Checked( btConfig.bPlaySetCue );
    cb_PT.Checked( btConfig.bBaseTimeLeftOnPersonal );
    cb_TimeCountDown.Checked(btConfig.bTimeCountDown);
    cb_PTS.Checked( btConfig.bPlayTickSounds );
    cb_DFT.Checked( btConfig.bDisplayFullTime );
    cb_PM.Checked( btConfig.bProfesionalMode );
    cb_ABV.Checked( btConfig.bAutoBehindView );

    eb_ToggleKey.SetText( class'Interactions'.static.GetFriendlyName( btConfig.RankingTableKey ) );

    cb_DisplayPlayerExperience.Checked(btConfig.bDisplayPlayerExperience);
    cb_DisplayGameClockTimers.Checked(btConfig.bDisplayGameClockTimers);
}

final function SaveBTConfig(BTClient_Config btConfig)
{
    btConfig.bShowZoneActors = cb_ShowZoneActors.IsChecked();
    btConfig.bFadeTextColors = cb_FadeTextColors.IsChecked();
    btConfig.bPlayMissedCue = cb_OIF.IsChecked();
    btConfig.bPlayTiedCue = cb_OTied.IsChecked();
    btConfig.bPlaySetCue = cb_OIN.IsChecked();
    btConfig.bBaseTimeLeftOnPersonal = cb_PT.IsChecked();
    btConfig.bTimeCountDown = cb_TimeCountDown.IsChecked();
    btConfig.bPlayTickSounds = cb_PTS.IsChecked();
    btConfig.bDisplayFullTime = cb_DFT.IsChecked();
    btConfig.bProfesionalMode = cb_PM.IsChecked();
    btConfig.bAutoBehindView = cb_ABV.IsChecked();
    btConfig.RankingTableKey = class'BTClient_Config'.static.ConvertToKey(eb_ToggleKey.GetText());
    btConfig.bDisplayPlayerExperience = cb_DisplayPlayerExperience.IsChecked();
    btConfig.bDisplayGameClockTimers = cb_DisplayGameClockTimers.IsChecked();
}

defaultproperties
{
    Begin Object Class=BTGUI_SectionPanel Name=oTimersHeading
        Caption="TIMERS"
        WinLeft=0.000
        WinTop=0.015
        WinWidth=0.495
        WinHeight=0.330
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    TimersHeading=oTimersHeading

    Begin Object Class=BTGUI_SmallCheckBox Name=TimeCountDown
        WinTop=0.085
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.050
        Caption="Countdown Timer"
        Hint="Show the remaining time to the map's best time, or your personal best on solo trials when enabled below."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_TimeCountDown=TimeCountDown

    Begin Object Class=BTGUI_SmallCheckBox Name=PT
        WinTop=0.145
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.050
        Caption="Use Personal Best as Target"
        Hint="When Countdown Timer is enabled, count down to your personal best on any trial where you have one; otherwise show elapsed time."
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_PT=PT

    Begin Object Class=BTGUI_SmallCheckBox Name=DFT
        WinTop=0.205
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.050
        Caption="Render Full Timer"
        Hint="Show hours even when zero, for example 00:00:10.410 for records."
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_DFT=DFT

    Begin Object Class=BTGUI_SmallCheckBox Name=FadeTextColors
        WinTop=0.265
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.050
        Caption="Animate Timer Colors"
        Hint="Timer colors will be animated"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_FadeTextColors=FadeTextColors

    Begin Object Class=BTGUI_SectionPanel Name=oDisplayHeading
        Caption="DISPLAY"
        WinLeft=0.000
        WinTop=0.365
        WinWidth=0.495
        WinHeight=0.265
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    DisplayHeading=oDisplayHeading

    Begin Object Class=BTGUI_SmallCheckBox Name=ShowZoneActors
        WinTop=0.435
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.050
        Caption="Show Zone Actors"
        Hint="Common invisible actors within your current zone will be drawn in wireframe or as an icon if no mesh is available"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_ShowZoneActors=ShowZoneActors

    Begin Object Class=BTGUI_SmallCheckBox Name=DisplayPlayerExperience
        WinTop=0.495
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.050
        Caption="Show Level and Experience"
        Hint="Display the player's level, experience progress, and recent experience changes"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_DisplayPlayerExperience=DisplayPlayerExperience

    Begin Object Class=BTGUI_SmallCheckBox Name=DisplayGameClockTimers
        WinTop=0.555
        WinLeft=0.014
        WinWidth=0.467
        WinHeight=0.050
        Caption="Display Game Clock Timers"
        Hint="Show HUD metric times in game seconds. When off, time dilation is removed. Dodge timing starts at readiness unless Total Dodge Interval is enabled. Record and run timers are unaffected."
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_DisplayGameClockTimers=DisplayGameClockTimers

    Begin Object Class=BTGUI_SectionPanel Name=oSoundHeading
        Caption="SOUNDS"
        WinLeft=0.505
        WinTop=0.015
        WinWidth=0.495
        WinHeight=0.330
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    SoundHeading=oSoundHeading

    Begin Object Class=BTGUI_SmallCheckBox Name=PTS
        WinTop=0.085
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="Play Tick Sounds"
        Hint="Play a tick sound for every second of the last 10 seconds"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_PTS=PTS

    Begin Object Class=BTGUI_SmallCheckBox Name=OIF
        WinTop=0.145
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="Record Missed"
        Hint="Record failure notifications will play a sound"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_OIF=OIF

    Begin Object Class=BTGUI_SmallCheckBox Name=OIN
        WinTop=0.205
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="New Record"
        Hint="New record notifications will play a sound"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_OIN=OIN

    Begin Object Class=BTGUI_SmallCheckBox Name=OTied
        WinTop=0.265
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="Record Tied"
        Hint="Tied record notifications will play a sound"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_OTied=OTied

    Begin Object Class=BTGUI_SectionPanel Name=oGameplayHeading
        Caption="GAMEPLAY"
        WinLeft=0.505
        WinTop=0.365
        WinWidth=0.495
        WinHeight=0.310
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    GameplayHeading=oGameplayHeading

    Begin Object Class=BTGUI_SmallCheckBox Name=PM
        WinTop=0.435
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="Professional Mode"
        Hint="Hides all players and mutes most player caused sounds"
        bAutoSizeCaption=True
        OnChange=InternalOnChange
    End Object
    cb_PM=PM

    Begin Object Class=BTGUI_SmallCheckBox Name=ABV
        WinTop=0.495
        WinLeft=0.519
        WinWidth=0.467
        WinHeight=0.050
        Caption="Auto Behind View"
        Hint="Automatically switch to behind view when you spawn."
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    cb_ABV=ABV

    Begin Object Class=GUILabel Name=oToggleKeyLabel
        Caption="Leaderboard Key"
        WinLeft=0.519
        WinTop=0.555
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
        WinTop=0.555
        WinLeft=0.695
        WinWidth=0.291
        WinHeight=0.050000
        FontScale=FNS_Small
        Hint="Key to open the leaderboards"
        OnChange=InternalOnChange
    End Object
    eb_ToggleKey=ToggleKey
}
