//=============================================================================
// Copyright 2005-2019 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTClient_Config extends Object
    config(ClientBTimes)
    perobjectconfig;

const CONFIG_NAME = "BTConfig";
const CONFIG_VERSION = 1.8;
const MinHUDScale = 0.5;
const MaxHUDScale = 2.0;

var globalconfig float SavedWithVersion;

// Read once to carry older font preferences into the overall scale.
var globalconfig int ScreenFontSize;

var globalconfig float
    BestTimesHUDScale,
    RecordsHUDScale,
    RunTimerHUDScale,
    CrosshairHUDScale,
    MovementHUDScale,
    WorldMarkersHUDScale,
    NotificationsHUDScale,
    StatusHUDScale,
    ScoreboardHUDScale;

var() globalconfig
    bool
    bShowZoneActors,
    bFadeTextColors,
    bDisplayFail,
    bDisplayTied,
    bDisplayNew,
    bBaseTimeLeftOnPersonal,
    bTimeCountDown,
    bPlayTickSounds,
    bDisplayFullTime,
    bProfesionalMode,
    bAutoBehindView,
    bNoTrailers,
    bRenderPathTimers,
    bRenderPathTimerIndex,
    bShowGhostMarkerArrows,
    bDisplaySpeed,
    bDisplaySpeedZUnit,
    bDisplaySpeedDeltas,
    bDisplayJumpTiming,
    bShowDoubleJumpWindow,
    bDisplayLandingDistance,
    bDisplayFireRate,
    bDisplayDodgeTiming,
    bDodgeTimerAboveSpeed,
    bShowDodgeDirectionalArrows,
    bDisplayPlayerExperience,
    bShowRecordIcons,
    bShowRecordDeltas,
    bShowPersonalBestNeighbors,
    bShowHUDRecordDeltas;

#exec obj load file="MenuSounds.uax"

var() globalconfig
    sound
    TickSound,
    LastTickSound,
    FailSound,
    TiedSound,
    NewSound,
    AchievementSound,
    TrophySound;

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

    // New achievement sound
    if (cfg.SavedWithVersion < 1.3) {
        cfg.AchievementSound = default.AchievementSound;
    }

    if (cfg.SavedWithVersion < 1.4) {
        cfg.TrophySound = default.TrophySound;
    }

    if (cfg.SavedWithVersion < 1.5 && cfg.NewSound == Sound'GameSounds.UT2K3Fanfare03') {
        cfg.NewSound = default.NewSound;
    }

    if (cfg.SavedWithVersion < 1.6 && cfg.FailSound == Sound'GameSounds.LadderClosed') {
        cfg.FailSound = default.FailSound;
    }

    if (cfg.SavedWithVersion < 1.7) {
        cfg.bDisplayTied = default.bDisplayTied;
        cfg.TiedSound = default.TiedSound;
    }

    if (cfg.SavedWithVersion < 1.8 && cfg.BestTimesHUDScale == default.BestTimesHUDScale) {
        cfg.BestTimesHUDScale = ClampHUDScale(1.0 + (cfg.ScreenFontSize - 1)*0.15);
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
    if (player != none && player.myHUD != none && player.myHUD.HUDScale > 0.0) {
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
    WorldMarkersHUDScale            = default.WorldMarkersHUDScale;
    NotificationsHUDScale           = default.NotificationsHUDScale;
    StatusHUDScale                  = default.StatusHUDScale;
    ScoreboardHUDScale              = default.ScoreboardHUDScale;
    bPlayTickSounds                 = default.bPlayTickSounds;
    TickSound                       = default.TickSound;
    LastTickSound                   = default.LastTickSound;
    bShowZoneActors                 = default.bShowZoneActors;
    bShowGhostMarkerArrows          = default.bShowGhostMarkerArrows;
    bFadeTextColors                 = default.bFadeTextColors;
    bDisplayFail                    = default.bDisplayFail;
    bDisplayNew                     = default.bDisplayNew;
    FailSound                       = default.FailSound;
    bDisplayTied                    = default.bDisplayTied;
    TiedSound                       = default.TiedSound;
    NewSound                        = default.NewSound;
    TrophySound                     = default.TrophySound;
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
    bDisplayJumpTiming              = default.bDisplayJumpTiming;
    bShowDoubleJumpWindow           = default.bShowDoubleJumpWindow;
    bDisplayLandingDistance         = default.bDisplayLandingDistance;
    bDisplayFireRate                = default.bDisplayFireRate;
    bDisplayDodgeTiming             = default.bDisplayDodgeTiming;
    bDodgeTimerAboveSpeed           = default.bDodgeTimerAboveSpeed;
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
    WorldMarkersHUDScale=1.0
    NotificationsHUDScale=1.0
    StatusHUDScale=1.0
    ScoreboardHUDScale=1.0

    bPlayTickSounds=true
    TickSound=Sound'MenuSounds.select3'
    LastTickSound=Sound'MenuSounds.denied1'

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
    bDisplayJumpTiming=true
    bShowDoubleJumpWindow=true
    bDisplayLandingDistance=false
    bDisplayFireRate=true
    bDisplayDodgeTiming=true
    bDodgeTimerAboveSpeed=false
    bShowDodgeDirectionalArrows=true
    bDisplayPlayerExperience=false

    bDisplayFail=true
    FailSound=Sound'Sounds.RecordFailed'

    bDisplayTied=true
    TiedSound=Sound'Sounds.RecordTied'

    bDisplayNew=true
    NewSound=Sound'Sounds.RecordMedalGold'

    AchievementSound=Sound'Sounds.AchievementUnlocked'
    TrophySound=Sound'Sounds.TrophyEarned'

    CTable=(B=18,G=12,R=12,A=200)
    CGoldText=(R=241,G=241,B=21,A=255)
    PreferedColor=(R=255,G=255,B=255,A=255)
}
