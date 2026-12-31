// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_Settings extends BTGUI_TabBase;

var private automated GUITabControl SettingsTabs;
var private automated GUIButton ResetButton, SaveButton;
var private BTGUI_GeneralSettings GeneralSettings;
var private BTGUI_MovementSettings MovementSettings;
var private BTGUI_GhostSettings GhostSettings;
var private BTGUI_HUDScaleSettings HUDScaleSettings;

function InitPanel()
{
    super.InitPanel();

    GeneralSettings = BTGUI_GeneralSettings(SettingsTabs.AddTab(
        "General", string(class'BTGUI_GeneralSettings')));
    MovementSettings = BTGUI_MovementSettings(SettingsTabs.AddTab(
        "Movement", string(class'BTGUI_MovementSettings')));
    GhostSettings = BTGUI_GhostSettings(SettingsTabs.AddTab(
        "Ghosts", string(class'BTGUI_GhostSettings'),, "Configure ghost appearance, playback, and path timers."));

    HUDScaleSettings = BTGUI_HUDScaleSettings(SettingsTabs.AddTab(
        "HUD Scale", string(class'BTGUI_HUDScaleSettings')));

    GeneralSettings.OnSettingsChanged = InternalOnSettingsChanged;
    MovementSettings.OnSettingsChanged = InternalOnSettingsChanged;
    GhostSettings.OnSettingsChanged = InternalOnSettingsChanged;
    HUDScaleSettings.OnSettingsChanged = InternalOnSettingsChanged;
    LoadSettings(class'BTClient_Config'.static.FindSavedData());
}

event Free()
{
    super.Free();

    SettingsTabs.TabStack.Length = 0;
    SettingsTabs.ActiveTab = none;
    SettingsTabs.PendingTab = none;
    GeneralSettings = none;
    MovementSettings = none;
    GhostSettings = none;
    HUDScaleSettings = none;
}

private function LoadSettings(BTClient_Config config)
{
    GeneralSettings.LoadBTConfig(config);
    MovementSettings.LoadBTConfig(config);
    GhostSettings.LoadBTConfig(config);
    HUDScaleSettings.LoadBTConfig(config);
    DisableComponent(SaveButton);
    EnableComponent(ResetButton);
}

function InternalOnSettingsChanged(GUIComponent sender)
{
    EnableComponent(SaveButton);
    EnableComponent(ResetButton);
}

function bool InternalOnSave(GUIComponent sender)
{
    local BTClient_Config config;

    config = class'BTClient_Config'.static.FindSavedData();
    GeneralSettings.SaveBTConfig(config);
    MovementSettings.SaveBTConfig(config);
    GhostSettings.SaveBTConfig(config);
    HUDScaleSettings.SaveBTConfig(config);
    config.SaveConfig();
    PlayerOwner().ConsoleCommand("UpdateToggleKey");
    DisableComponent(SaveButton);

    return true;
}

function bool InternalOnReset(GUIComponent sender)
{
    local BTClient_Config config;
    local BTClient_ClientReplication client;

    config = class'BTClient_Config'.static.FindSavedData();
    config.ResetSavedData();
    client = class'BTClient_ClientReplication'.static.GetCRI(PlayerOwner().PlayerReplicationInfo);
    if (client != none) {
        client.ServerSetLoopGhostWatch(config.bLoopGhostWatch);
    }
    LoadSettings(config);
    PlayerOwner().ConsoleCommand("UpdateToggleKey");

    return true;
}

defaultproperties
{
    Begin Object Class=GUITabControl Name=oSettingsTabs
        WinTop=0.015
        WinLeft=0.000
        WinWidth=1.000
        WinHeight=0.840
        TabHeight=0.055
        bDockPanels=true
        bFillBackground=false
        BackgroundStyleName=""
    End Object
    SettingsTabs=oSettingsTabs

    Begin Object Class=GUIButton Name=oResetButton
        Caption="Reset"
        WinTop=0.870
        WinLeft=0.140
        WinWidth=0.130
        WinHeight=0.050
        OnClick=InternalOnReset
        Hint="Restore all settings back to their default values."
    End Object
    ResetButton=oResetButton

    Begin Object Class=GUIButton Name=oSaveButton
        Caption="Save"
        StyleName="BTSecondaryButton"
        WinTop=0.870
        WinLeft=0.000
        WinWidth=0.130
        WinHeight=0.050
        OnClick=InternalOnSave
        Hint="Save settings on all tabs."
    End Object
    SaveButton=oSaveButton
}
