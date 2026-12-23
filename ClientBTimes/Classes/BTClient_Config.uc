//=============================================================================
// Copyright 2005-2019 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTClient_Config extends Object
    config(ClientBTimes)
    perobjectconfig;

const CONFIG_NAME = "BTConfig";
const CONFIG_VERSION = 2.3;
const MinHUDScale = 0.5;
const MaxHUDScale = 2.0;
const MinDodgeBarWidth = 21.0;
const MaxDodgeBarWidth = 100.0;

enum EDodgeTimerPosition
{
    DTP_Crosshair,
    DTP_Midway,
    DTP_AboveSpeed
};

enum EDodgeBarPosition
{
    DBP_Above,
    DBP_Below,
    DBP_Left,
    DBP_Right
};

var() globalconfig EDodgeTimerPosition DodgeTimerPosition;
var() globalconfig EDodgeBarPosition DodgeBarPosition;

var globalconfig float SavedWithVersion;

// Read once to carry older font preferences into the overall scale.
var globalconfig int ScreenFontSize;

var globalconfig float
    BestTimesHUDScale,
    RecordsHUDScale,
    RunTimerHUDScale,
    CrosshairHUDScale,
    MovementHUDScale,
    DodgeBarWidth,
    WorldMarkersHUDScale,
    NotificationsHUDScale,
    StatusHUDScale,
    ScoreboardHUDScale,
    GhostFadeDistance,
    GhostFadeTransitionDistance,
    GhostOpacityScaling;

var() globalconfig
    bool
    bShowZoneActors,
    bFadeTextColors,
    bPlayMissedCue,
    bPlayTiedCue,
    bPlaySetCue,
    bBaseTimeLeftOnPersonal,
    bTimeCountDown,
    bPlayTickSounds,
    bDisplayFullTime,
    bProfesionalMode,
    bAutoBehindView,
    bGhostPulsing,
    bLoopGhostWatch,
    bNoTrailers,
    bRenderPathTimers,
    bRenderPathTimerIndex,
    bShowGhostMarkerArrows,
    bDisplaySpeed,
    bDisplaySpeedZUnit,
    bDisplaySpeedDeltas,
    bDisplayGameClockTimers,
    bDisplayJumpTiming,
    bShowDoubleJumpWindow,
    bDisplayLandingDistance,
    bDisplayFireRate,
    bDisplayDodgeTiming,
    bShowDodgeInterval,
    bSingleDodgeProgressBar,
    bShowDodgeClickTiming,
    bBufferDodgeDoubleClicks,
    bDodgeTimerAboveSpeed,
    bShowDodgeDirectionalArrows,
    bDisplayPlayerExperience,
    bShowRecordIcons,
    bShowRecordDeltas,
    bShowPersonalBestNeighbors,
    bShowHUDRecordDeltas;

var() globalconfig
    Interactions.EInputKey
    RankingTableKey;

var() globalconfig
    color
    CTable,
    CGoldText,
    PreferedColor;

var() globalconfig
    string
    StoreFilter;

var private BTClient_Config _ConfigInstance;

// HUD metrics can use game seconds or seconds with the current dilation removed.
final function float GetMetricTime(float gameSeconds, LevelInfo level)
{
    if (bDisplayGameClockTimers) {
        return gameSeconds;
    }
    return gameSeconds/FMax(0.01, level.TimeDilation);
}

final function float GetDodgeBarWidth()
{
    return FClamp(DodgeBarWidth, MinDodgeBarWidth, MaxDodgeBarWidth);
}

// Thanks to .:..:
final static function BTClient_Config FindSavedData()
{
    local BTClient_Config cfg;

    if( default._ConfigInstance != none )
        return default._ConfigInstance;

    cfg = BTClient_Config(FindObject( "Package."$CONFIG_NAME, default.Class ));
    if( cfg == none )
        cfg = new (none, CONFIG_NAME) default.Class;

    if( cfg.SavedWithVersion < CONFIG_VERSION )
    {
        PatchSavedData( cfg );
        cfg.SavedWithVersion = CONFIG_VERSION;
        cfg.SaveConfig();
    }

    default._ConfigInstance = cfg;
    return cfg;
}

private static function PatchSavedData( BTClient_Config cfg )
{
    if( cfg.SavedWithVersion < 1 )
    {
        cfg.CTable = default.CTable;
    }

    if (cfg.SavedWithVersion < 1.7) {
        cfg.bPlayTiedCue = default.bPlayTiedCue;
    }

    if (cfg.SavedWithVersion < 1.8 && cfg.BestTimesHUDScale == default.BestTimesHUDScale) {
        cfg.BestTimesHUDScale = ClampHUDScale(1.0 + (cfg.ScreenFontSize - 1)*0.15);
    }

    if (cfg.SavedWithVersion < 1.9) {
        cfg.GhostFadeDistance = default.GhostFadeDistance;
    }

    if (cfg.SavedWithVersion < 2.0) {
        cfg.GhostOpacityScaling = default.GhostOpacityScaling;
        cfg.bGhostPulsing = default.bGhostPulsing;
    }

    if (cfg.SavedWithVersion < 2.1) {
        cfg.GhostFadeTransitionDistance = default.GhostFadeTransitionDistance;
    }

    if (cfg.SavedWithVersion < 2.2) {
        if (cfg.bDodgeTimerAboveSpeed) {
            cfg.DodgeTimerPosition = DTP_AboveSpeed;
        } else {
            cfg.DodgeTimerPosition = DTP_Crosshair;
        }
    }

    if (cfg.SavedWithVersion < 2.3) {
        cfg.bShowDodgeClickTiming = default.bShowDodgeClickTiming;
    }
}

static final function float ClampHUDScale(float scale)
{
    return FClamp(scale, MinHUDScale, MaxHUDScale);
}

final function float GetHUDScale(PlayerController player, float areaScale)
{
    local float gameScale;

    gameScale = 1.0;
    if (player.myHUD.HUDScale > 0.0) {
        gameScale = player.myHUD.HUDScale;
    }

    return gameScale*ClampHUDScale(BestTimesHUDScale)*ClampHUDScale(areaScale);
}

// Thanks to Gugi(ClanManager), used with permission.
final static function Interactions.EInputKey ConvertToKey( string KeyStr ) // Converts the string to the enum. KeyStr example: F8
{
  local int CurKey;
  local Interactions.EInputKey LastKey;
  local int LastKeyInt;

  if (KeyStr ~= "")
    return IK_None;

  // Doesn't compile otherwise...
  LastKey = IK_OEMClear;
  LastKeyInt = int(LastKey);

  for(CurKey = 0; CurKey <= LastKey; ++CurKey)
  {
    if (KeyStr ~= class'Engine.Interactions'.static.GetFriendlyName(EInputKey(CurKey)))
      return EInputKey(CurKey);
  }

  return IK_None;
}

final function ResetSavedData()
{
    RankingTableKey                 = default.RankingTableKey;
    bShowRecordIcons               = default.bShowRecordIcons;
    bShowRecordDeltas              = default.bShowRecordDeltas;
    bShowPersonalBestNeighbors     = default.bShowPersonalBestNeighbors;
    bShowHUDRecordDeltas           = default.bShowHUDRecordDeltas;
    BestTimesHUDScale               = default.BestTimesHUDScale;
    RecordsHUDScale                 = default.RecordsHUDScale;
    RunTimerHUDScale                = default.RunTimerHUDScale;
    CrosshairHUDScale               = default.CrosshairHUDScale;
    MovementHUDScale                = default.MovementHUDScale;
    DodgeBarWidth                   = default.DodgeBarWidth;
    DodgeBarPosition                = default.DodgeBarPosition;
    WorldMarkersHUDScale            = default.WorldMarkersHUDScale;
    NotificationsHUDScale           = default.NotificationsHUDScale;
    StatusHUDScale                  = default.StatusHUDScale;
    ScoreboardHUDScale              = default.ScoreboardHUDScale;
    GhostFadeDistance               = default.GhostFadeDistance;
    GhostFadeTransitionDistance     = default.GhostFadeTransitionDistance;
    GhostOpacityScaling             = default.GhostOpacityScaling;
    bGhostPulsing                   = default.bGhostPulsing;
    bLoopGhostWatch                 = default.bLoopGhostWatch;
    bPlayTickSounds                 = default.bPlayTickSounds;
    bShowZoneActors                 = default.bShowZoneActors;
    bShowGhostMarkerArrows          = default.bShowGhostMarkerArrows;
    bFadeTextColors                 = default.bFadeTextColors;
    bPlayMissedCue                    = default.bPlayMissedCue;
    bPlaySetCue                     = default.bPlaySetCue;
    bPlayTiedCue                    = default.bPlayTiedCue;
    bBaseTimeLeftOnPersonal         = default.bBaseTimeLeftOnpersonal;
    bTimeCountDown                  = default.bTimeCountDown;
    bDisplayFullTime                = default.bDisplayFullTime;
    bProfesionalMode                = default.bProfesionalMode;
    bAutoBehindView                 = default.bAutoBehindView;
    CTable                          = default.CTable;
    CGoldText                       = default.CGoldText;
    bRenderPathTimers               = default.bRenderPathTimers;
    bRenderPathTimerIndex           = default.bRenderPathTimerIndex;
    bDisplaySpeed                   = default.bDisplaySpeed;
    bDisplaySpeedZUnit              = default.bDisplaySpeedZUnit;
    bDisplaySpeedDeltas             = default.bDisplaySpeedDeltas;
    bDisplayGameClockTimers         = default.bDisplayGameClockTimers;
    bDisplayJumpTiming              = default.bDisplayJumpTiming;
    bShowDoubleJumpWindow           = default.bShowDoubleJumpWindow;
    bDisplayLandingDistance         = default.bDisplayLandingDistance;
    bDisplayFireRate                = default.bDisplayFireRate;
    bDisplayDodgeTiming             = default.bDisplayDodgeTiming;
    bShowDodgeInterval              = default.bShowDodgeInterval;
    bSingleDodgeProgressBar         = default.bSingleDodgeProgressBar;
    bShowDodgeClickTiming          = default.bShowDodgeClickTiming;
    bBufferDodgeDoubleClicks        = default.bBufferDodgeDoubleClicks;
    DodgeTimerPosition             = default.DodgeTimerPosition;
    bShowDodgeDirectionalArrows     = default.bShowDodgeDirectionalArrows;
    bDisplayPlayerExperience        = default.bDisplayPlayerExperience;
    SaveConfig();
}

defaultproperties
{
    StoreFilter="Other"

    RankingTableKey=IK_F12
    ScreenFontSize=1
    bShowRecordIcons=false
    bShowRecordDeltas=true
    bShowPersonalBestNeighbors=true
    bShowHUDRecordDeltas=true
    BestTimesHUDScale=1.0
    RecordsHUDScale=1.0
    RunTimerHUDScale=1.0
    CrosshairHUDScale=1.0
    MovementHUDScale=1.0
    DodgeBarWidth=42.0
    DodgeBarPosition=DBP_Left
    WorldMarkersHUDScale=1.0
    NotificationsHUDScale=1.0
    StatusHUDScale=1.0
    ScoreboardHUDScale=1.0
    GhostFadeDistance=16.0
    GhostFadeTransitionDistance=256.0
    GhostOpacityScaling=0.5
    bGhostPulsing=true
    bLoopGhostWatch=false

    bBaseTimeLeftOnPersonal=true
    bTimeCountDown=true
    bShowZoneActors=False
    bShowGhostMarkerArrows=True
    bFadeTextColors=true
    bDisplayFullTime=false
    bRenderPathTimers=true
    bRenderPathTimerIndex=false
    bDisplaySpeed=false
    bDisplaySpeedZUnit=false
    bDisplaySpeedDeltas=true
    bDisplayGameClockTimers=false
    bDisplayJumpTiming=true
    bShowDoubleJumpWindow=true
    bDisplayLandingDistance=false
    bDisplayFireRate=true
    bDisplayDodgeTiming=true
    bShowDodgeInterval=false
    bSingleDodgeProgressBar=false
    bShowDodgeClickTiming=false
    bBufferDodgeDoubleClicks=false
    bDodgeTimerAboveSpeed=false
    DodgeTimerPosition=DTP_Crosshair
    bShowDodgeDirectionalArrows=true
    bDisplayPlayerExperience=false

    bPlayTickSounds=true
    bPlayMissedCue=true
    bPlayTiedCue=true
    bPlaySetCue=true

    CTable=(B=18,G=12,R=12,A=200)
    CGoldText=(R=241,G=241,B=21,A=255)
    PreferedColor=(R=255,G=255,B=255,A=255)
}
