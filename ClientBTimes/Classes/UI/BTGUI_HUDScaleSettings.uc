// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_HUDScaleSettings extends GUITabPanel;

var private automated BTGUI_SectionPanel OverallPanel, AreasPanel;
var private automated moCheckBox ShowRecordIcons, ShowRecordDeltas, ShowPersonalBestNeighbors, ShowHUDRecordDeltas;
var private automated moNumericEdit
    BestTimesHUDScale,
    RecordsHUDScale,
    RunTimerHUDScale,
    CrosshairHUDScale,
    MovementHUDScale,
    WorldMarkersHUDScale,
    NotificationsHUDScale,
    StatusHUDScale,
    ScoreboardHUDScale;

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

final function LoadBTConfig(BTClient_Config config)
{
    BestTimesHUDScale.SetValue(Round(config.BestTimesHUDScale*100.0));
    RecordsHUDScale.SetValue(Round(config.RecordsHUDScale*100.0));
    RunTimerHUDScale.SetValue(Round(config.RunTimerHUDScale*100.0));
    CrosshairHUDScale.SetValue(Round(config.CrosshairHUDScale*100.0));
    MovementHUDScale.SetValue(Round(config.MovementHUDScale*100.0));
    WorldMarkersHUDScale.SetValue(Round(config.WorldMarkersHUDScale*100.0));
    NotificationsHUDScale.SetValue(Round(config.NotificationsHUDScale*100.0));
    StatusHUDScale.SetValue(Round(config.StatusHUDScale*100.0));
    ScoreboardHUDScale.SetValue(Round(config.ScoreboardHUDScale*100.0));
    ShowRecordIcons.Checked(config.bShowRecordIcons);
    ShowRecordDeltas.Checked(config.bShowRecordDeltas);
    ShowPersonalBestNeighbors.Checked(config.bShowPersonalBestNeighbors);
    ShowHUDRecordDeltas.Checked(config.bShowHUDRecordDeltas);
}

final function SaveBTConfig(BTClient_Config config)
{
    config.BestTimesHUDScale = BestTimesHUDScale.GetValue()/100.0;
    config.RecordsHUDScale = RecordsHUDScale.GetValue()/100.0;
    config.RunTimerHUDScale = RunTimerHUDScale.GetValue()/100.0;
    config.CrosshairHUDScale = CrosshairHUDScale.GetValue()/100.0;
    config.MovementHUDScale = MovementHUDScale.GetValue()/100.0;
    config.WorldMarkersHUDScale = WorldMarkersHUDScale.GetValue()/100.0;
    config.NotificationsHUDScale = NotificationsHUDScale.GetValue()/100.0;
    config.StatusHUDScale = StatusHUDScale.GetValue()/100.0;
    config.ScoreboardHUDScale = ScoreboardHUDScale.GetValue()/100.0;
    config.bShowRecordIcons = ShowRecordIcons.IsChecked();
    config.bShowRecordDeltas = ShowRecordDeltas.IsChecked();
    config.bShowPersonalBestNeighbors = ShowPersonalBestNeighbors.IsChecked();
    config.bShowHUDRecordDeltas = ShowHUDRecordDeltas.IsChecked();
}

defaultproperties
{
    Begin Object Class=BTGUI_SectionPanel Name=oOverallPanel
        Caption="BESTTIMES HUD SCALE (%)"
        WinLeft=0.000
        WinTop=0.015
        WinWidth=1.000
        WinHeight=0.170
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    OverallPanel=oOverallPanel

    Begin Object Class=BTGUI_SectionPanel Name=oAreasPanel
        Caption="HUD AREA SCALE (%)"
        WinLeft=0.000
        WinTop=0.210
        WinWidth=1.000
        WinHeight=0.440
        RenderWeight=0.05
        bAcceptsInput=false
    End Object
    AreasPanel=oAreasPanel

    Begin Object Class=moNumericEdit Name=oBestTimesHUDScale
        Caption="Overall Scale"
        Hint="Sizes every BestTimes HUD area in addition to the game HUD scale."
        WinLeft=0.016
        WinTop=0.092
        WinWidth=0.459
        WinHeight=0.060
        FontScale=FNS_Small
        CaptionWidth=0.72
        MinValue=50
        MaxValue=200
        Step=5
        OnChange=InternalOnChange
    End Object
    BestTimesHUDScale=oBestTimesHUDScale

    Begin Object Class=moNumericEdit Name=oRecordsHUDScale
        Caption="Record Rows"
        Hint="Top times, personal bests, and ghost race rows."
        WinLeft=0.016
        WinTop=0.287
        WinWidth=0.459
        WinHeight=0.060
        FontScale=FNS_Small
        CaptionWidth=0.72
        MinValue=50
        MaxValue=200
        Step=5
        OnChange=InternalOnChange
    End Object
    RecordsHUDScale=oRecordsHUDScale

    Begin Object Class=moNumericEdit Name=oRunTimerHUDScale
        Caption="Run Timer"
        Hint="Elapsed time, countdown, and the target label."
        WinLeft=0.520
        WinTop=0.287
        WinWidth=0.459
        WinHeight=0.060
        FontScale=FNS_Small
        CaptionWidth=0.72
        MinValue=50
        MaxValue=200
        Step=5
        OnChange=InternalOnChange
    End Object
    RunTimerHUDScale=oRunTimerHUDScale

    Begin Object Class=moNumericEdit Name=oCrosshairHUDScale
        Caption="Crosshair Timers"
        Hint="Weapon cooldown, jump and dodge timings, and directional arrows."
        WinLeft=0.016
        WinTop=0.377
        WinWidth=0.459
        WinHeight=0.060
        FontScale=FNS_Small
        CaptionWidth=0.72
        MinValue=50
        MaxValue=200
        Step=5
        OnChange=InternalOnChange
    End Object
    CrosshairHUDScale=oCrosshairHUDScale

    Begin Object Class=moNumericEdit Name=oMovementHUDScale
        Caption="Movement Metrics"
        Hint="Speed, speed changes, landing distance, and the lower dodge timer."
        WinLeft=0.520
        WinTop=0.377
        WinWidth=0.459
        WinHeight=0.060
        FontScale=FNS_Small
        CaptionWidth=0.72
        MinValue=50
        MaxValue=200
        Step=5
        OnChange=InternalOnChange
    End Object
    MovementHUDScale=oMovementHUDScale

    Begin Object Class=moNumericEdit Name=oWorldMarkersHUDScale
        Caption="World Markers"
        Hint="Level, checkpoint, ghost, and path overlays in the level."
        WinLeft=0.016
        WinTop=0.467
        WinWidth=0.459
        WinHeight=0.060
        FontScale=FNS_Small
        CaptionWidth=0.72
        MinValue=50
        MaxValue=200
        Step=5
        OnChange=InternalOnChange
    End Object
    WorldMarkersHUDScale=oWorldMarkersHUDScale

    Begin Object Class=moNumericEdit Name=oNotificationsHUDScale
        Caption="Notifications"
        Hint="Completion messages, medals, accolades, trophies, and alerts."
        WinLeft=0.520
        WinTop=0.467
        WinWidth=0.459
        WinHeight=0.060
        FontScale=FNS_Small
        CaptionWidth=0.72
        MinValue=50
        MaxValue=200
        Step=5
        OnChange=InternalOnChange
    End Object
    NotificationsHUDScale=oNotificationsHUDScale

    Begin Object Class=moNumericEdit Name=oStatusHUDScale
        Caption="Player Status"
        Hint="Checkpoint status, player level, wagers, and team information."
        WinLeft=0.016
        WinTop=0.557
        WinWidth=0.459
        WinHeight=0.060
        FontScale=FNS_Small
        CaptionWidth=0.72
        MinValue=50
        MaxValue=200
        Step=5
        OnChange=InternalOnChange
    End Object
    StatusHUDScale=oStatusHUDScale

    Begin Object Class=moNumericEdit Name=oScoreboardHUDScale
        Caption="Scoreboard"
        Hint="The in-game trial scoreboard and its record times."
        WinLeft=0.520
        WinTop=0.557
        WinWidth=0.459
        WinHeight=0.060
        FontScale=FNS_Small
        CaptionWidth=0.72
        MinValue=50
        MaxValue=200
        Step=5
        OnChange=InternalOnChange
    End Object
    ScoreboardHUDScale=oScoreboardHUDScale

    Begin Object Class=BTGUI_SmallCheckBox Name=oShowRecordIcons
        Caption="Show Record Medals"
        Hint="Show medals and record indicators. Ghost race rows always keep their ghost icon."
        WinTop=0.678
        WinLeft=0.016
        WinWidth=0.459
        WinHeight=0.043
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    ShowRecordIcons=oShowRecordIcons

    Begin Object Class=BTGUI_SmallCheckBox Name=oShowRecordDeltas
        Caption="Show Record Deltas"
        Hint="Show time differences for other records. Your personal best and first place always keep their deltas."
        WinTop=0.678
        WinLeft=0.520
        WinWidth=0.459
        WinHeight=0.043
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    ShowRecordDeltas=oShowRecordDeltas

    Begin Object Class=BTGUI_SmallCheckBox Name=oShowPersonalBestNeighbors
        Caption="Show Records Around Personal Best"
        Hint="Show the records immediately above and below your personal best in the HUD."
        WinTop=0.735
        WinLeft=0.016
        WinWidth=0.459
        WinHeight=0.043
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    ShowPersonalBestNeighbors=oShowPersonalBestNeighbors

    Begin Object Class=BTGUI_SmallCheckBox Name=oShowHUDRecordDeltas
        Caption="Show HUD Record Gaps"
        Hint="Compare top records to first place and nearby records to your personal best."
        WinTop=0.792
        WinLeft=0.016
        WinWidth=0.459
        WinHeight=0.043
        bAutoSizeCaption=true
        OnChange=InternalOnChange
    End Object
    ShowHUDRecordDeltas=oShowHUDRecordDeltas
}
