//==============================================================================
// Copyright (C) 2005-2026 Eliot and .:..:. All Rights Reserved.
//
// This class handles the widgets on the HUD, the F12 tables and any interaction with BTimes.
//==============================================================================
class BTClient_Interaction extends Interaction
    dependson(BTClient_LevelReplication)
    dependson(BTClient_ClientReplication)
    dependson(BTClient_DodgeTiming);

const BTClientBuildRevision = 1142;
const BottomHUDStart = 0.795;
const DodgeTimerRowSize = 16.0;
const LandingDistanceRowSize = 24.0;
const DodgeCrosshairGap = 9.0;
const DodgeClickCueTime = 0.14;
const DodgeClickSlideTime = 0.12;
const DodgeClickLabelHold = 0.18;
const DodgeClickLabelFade = 0.35;
const CountdownTargetLabelLifetime = 1.75;
const CountdownTargetLabelFlashDuration = 0.12;
const HUDRecordFlashDuration = 0.65;
const HUDRecordFlashBaselineDelay = 0.75;

#exec obj load file="UT2003Fonts.utx"
#exec obj load file="Textures/ClientBTimes.utx" package="ClientBTimesVX"
#exec obj load file="Textures/BTClientCountryFlags.utx" package="ClientBTimesVX"
// Not localized so that changes will take affect for everyone, if a new version changes these...
// Besides i'm not gonna write them for all languages anyway?
var private const
    string
    RankingHideMsg;

var private string
    RankingKeyMsg,
    OldKey;

var private BTClient_MutatorReplicationInfo     MRI;                                // Set by BTClient_MutatorReplicationInfo
var private HUD                                 myHUD;
var private BTClient_Config                     BTConfig;                            // Object to Config, set on Initialized()
var private BTClient_ClientReplication          SpectatedClient;                    // Set by PostRender(), used for showing the record timer of other players...
var private transient float                     CompletionFrameDelta;
var private BTClient_LevelReplication           ActiveLevel;
var private BTClient_LevelReplication           LocalPlayingLevel;
var private float                               LevelEntryNoticeUntil, LevelPodNoticeRevealAt, NextUseKeyLookup;
var private bool                                bLevelPodNoticePending;
var private string                              LevelUseKey;
var private UT2K4Tab_PlayerLoginControls        LocalGamePanel;

var private array<Pickup> KeyPickupsList;

var private Color
    WidgetTileColor,
    RecordRowFlashColor;

var Color
    PositiveColor,
    NegativeColor,
    CheckColor;

var Color
    TimePositiveColor,
    TimeNegativeColor,
    TimeCheckColor,
    TimeTickColor,
    TimePrimaryColor;

var private bool
    bTestRun,
    bPauseTest,
    bMenuModified,
    bRenderAll, bRenderOnlyDynamic;

var private name RenderTag;
var private byte RenderMode;

var private int ElapsedTime;

var private float
    LastTickTime,
    Delay,
    YOffsetScale,                               // Offset scale for EndMap tables
    DrawnTimer,
    LastCountdownTimeLeft,
    LastCountdownTargetTime,
    LastCountdownSoundTime;

var private int LastCountdownTickSecond;
var private bool bHasCountdownTickSecond, bHasCountdownSoundTime;
var private transient bool bTraceDodgeTiming;

// Optional measurements of this interaction's input handling and tick scheduling.
struct sInputProfileSample
{
    var int Started;
};
var private transient sInputProfileSample InputProfilePending[32];
var private transient int InputProfilePendingCount, InputProfileSamples, InputProfileFrames, InputProfileDropped;
var private transient int InputProfileFrameStart, InputProfileWaitMax, InputProfileFrameMax, InputProfileSlowFrames;
var private transient float InputProfileWaitSum, InputProfileFrameSum;
var private transient bool bProfileInputDelay, bInputProfileFrameStarted;
var private transient float NextVotingMenuCheck;

var private bool bTimerPaused;
var private bool bOpenedArrivalBriefing;
var private float NextArrivalBriefingAttempt;
var private float ElapsedTimer;
var private float ElapsedTimerMatchStartTime;
var private float ElapsedTimerClientMatchStartTime;
var private BTClient_LevelReplication ElapsedTimerLevel;
var private BTClient_ClientReplication ElapsedTimerClient;
var private BTClient_LevelReplication CountdownTickLevel;
var private BTClient_ClientReplication CountdownTickClient;
var private LevelInfo CountdownSoundLevel;

struct sHUDRecordFlag
{
    var string CountryCode;
    var Texture Flag;
};

struct sHUDRecordFlashState
{
    var string PlayerName, CountryCode;
    var float RecordTime, FlashUntil;
    var bool bTracked, bSeen;
};

var private array<sHUDRecordFlag> HUDRecordFlags;
var private transient BTClient_LevelReplication HUDRecordFlashLevel;
var private transient sHUDRecordFlashState HUDRecordFlashRows[8];
var private transient float HUDRecordFlashBaselineAt;
var private transient bool bHUDRecordFlashBaselineInitialized;
var private array<vector> MarkerArrowRects;

var private const Texture BackgroundTexture;
var private const TexRotator MarkerArrow;

var private transient BTClient_SpeedMeter SpeedMeter;
var private bool bHideSpectatedDodgeTiming;
var private bool bPromodeWasPerformed;

private function SendConsoleMessage( string Msg )
{
    ViewportOwner.Actor.Player.Console.Message( Msg, 1.0 );
}

// Shortcut for Mutate
exec function BT( string Command )
{
    if( Delay > ViewportOwner.Actor.Level.TimeSeconds )
        return;

    Delay = ViewportOwner.Actor.Level.TimeSeconds + 0.5;
    ViewportOwner.Actor.ServerMutate( Command );
}

exec function Store( string command )
{
    local array<string> params;

    if( Delay > ViewportOwner.Actor.Level.TimeSeconds )
        return;

    Delay = ViewportOwner.Actor.Level.TimeSeconds + 0.5;

    Split( Locs( command ), " ", params );
    if( params.Length < 2 || params[1] == "" )
    {
        return;
    }

    switch( params[0] )
    {
        case "edit": case "edititem":
            ConsoleCommand( "edit_" $ params[1] );
            break;

        case "buy": case "buyitem":
            ViewportOwner.Actor.ServerMutate( "buyitem" @ params[1] );
            break;

        case "sell": case "sellitem":
            ViewportOwner.Actor.ServerMutate( "sellitem" @ params[1] );
            break;

        case "destroyitem":
            ViewportOwner.Actor.ServerMutate( "destroyitem" @ params[1] );
            break;

        case "giveitem":
            ViewportOwner.Actor.ServerMutate( "giveitem" @ params[1] @ params[2] );
            break;

        case "toggleitem":
            ViewportOwner.Actor.ServerMutate( "toggleitem" @ params[1] );
            break;
    }
}

static final function bool CanEditItem(string itemId, PlayerController player)
{
    if (itemId ~= "Trailer" && player.Pawn == none) {
        return false;
    }

    // Store Edit dispatches to an edit_<item ID> exec function on this interaction.
    return FindObject(string(class'BTClient_Interaction') $ ".edit_" $ itemId, class'Function') != none;
}

exec function TradeMoney( string playerName, int amount )
{
    BT( "TradeCurrency" @ playerName @ amount );
}

exec function ActivateKey( string key )
{
    BT( "ActivateKey" @ key );
}

exec function SetConfigProperty( string Property, string Value )
{
    if( BTConfig != None )
    {
        if( BTConfig.SetPropertyText( Property, Value ) )
            BTConfig.SaveConfig();
    }
}

exec function CloseDialog()
{
    MRI.CR.Text.Length = 0;
}

exec function UpdatePreferedColor()
{
    local string colorText;

    BTConfig.SaveConfig();

    MRI.CR.ServerSetPreferedColor( BTConfig.PreferedColor );

    colorText = BTConfig.PreferedColor.R @ BTConfig.PreferedColor.G @ BTConfig.PreferedColor.B;
    ConsoleCommand( "SetTrailerColor" @ colorText @ colorText );
}

exec function PreferedColorDialog()
{
    ViewportOwner.Actor.ClientOpenMenu( string(class'BTGUI_ColorDialog') );
}

exec function SetYOffsetScale( float newScale )
{
    YOffsetScale = newScale;
}

exec function edit_Trailer()
{
    TrailerMenu();
}

exec function edit_MNAFAccess()
{
    ConsoleCommand( "ShieldGunMenu" );
}

exec function TrailerMenu()
{
    if( ViewportOwner.Actor.Pawn == none )
        return;

    ViewportOwner.Actor.ClientOpenMenu( string( Class'BTClient_TrailerMenu' ) );
}

exec function Kill() { ConsoleCommand("Suicide"); }
exec function Reset() { ConsoleCommand("Suicide"); }
exec function Respawn() { ConsoleCommand("Suicide"); }

exec function RecentRecords()
{
    BT( "RecentRecords" );
}

exec function RecentHistory()
{
    BT( "RecentHistory" );
}

exec function RecentMaps()
{
    BT( "RecentMaps" );
}

exec function SetTrailerColor( string CmdLine )
{
    BT( "SetTrailerColor" @ CmdLine );
}

exec function SetTrailerTexture( string CmdLine )
{
    BT( "SetTrailerTexture" @ CmdLine );
}

exec function Player( string playerName ){ShowPlayerInfo(playerName);}
exec function ShowPlayerInfo( string playerName )
{
    BT( "ShowPlayerInfo" @ playerName );
}

exec function Map( string mapName ){ShowMapInfo(mapName);}
exec function ShowMapInfo( string mapName )
{
    BT( "ShowMapInfo" @ mapName );
}

exec function ShowMissingRecords()
{
    BT( "ShowMissingRecords" );
}

exec function ShowBadRecords()
{
    BT( "ShowBadRecords" );
}

exec function SetClientSpawn()
{
    BT( "SetClientSpawn" );
}

exec function CreateClientSpawn()
{
    BT( "CreateClientSpawn" );
}

exec function MakeClientSpawn()
{
    BT( "MakeClientSpawn" );
}

exec function DeleteClientSpawn()
{
    BT( "DeleteClientSpawn" );
}

exec function RemoveClientSpawn()
{
    BT( "RemoveClientSpawn" );
}

exec function KillClientSpawn()
{
    BT( "KillClientSpawn" );
}

exec function SetCheckpoint()
{
    BT( "SetClientSpawn" );
}

exec function ClearCheckpoint()
{
    BT( "ClearCheckpoint" );
}

exec function VoteMapSeq( int sequence )
{
    BT( "VoteMapSeq" @ sequence );
}

exec function RevoteMap()
{
    if( ViewportOwner.Actor.PlayerReplicationInfo.bAdmin || ViewportOwner.Actor.Level.NetMode == NM_StandAlone )
        BT( "QuickStart" );
    else BT( "VoteMap" @ Left( string(MRI), InStr( string(MRI), "." ) ) );
}

exec function VoteMap( string PartInMapName )
{
    BT( "VoteMap" @ PartInMapName );
}

exec function Race( string playerName )
{
    BT( "Race" @ playerName );
}

exec function ToggleRanking()
{
    ViewPortOwner.GUIController.OpenMenu( string(class'BTGUI_RankingsMenu') );
}

private function bool TryStopGhostWatch()
{
    local BTClient_Ghost watchedGhost;

    watchedGhost = BTClient_Ghost(ViewportOwner.Actor.ViewTarget);
    if (watchedGhost != none &&
        watchedGhost.bWatchReplay &&
        watchedGhost.ReplayRequester == ViewportOwner.Actor.PlayerReplicationInfo) {
        BT("stopghostwatch");
        return true;
    }

    return false;
}

function bool KeyEvent(out EInputKey Key, out EInputAction Action, float Delta)
{
    if (!bProfileInputDelay || Action != IST_Press || ViewportOwner == none || ViewportOwner.Actor == none) {
        return HandleKeyEvent(Key, Action, Delta);
    }

    if (InputProfilePendingCount < ArrayCount(InputProfilePending)) {
        InputProfilePending[InputProfilePendingCount].Started = InputProfileTime(ViewportOwner.Actor.Level);
        ++InputProfilePendingCount;
    } else {
        ++InputProfileDropped;
    }
    return HandleKeyEvent(Key, Action, Delta);
}

private function bool HandleKeyEvent(out EInputKey Key, out EInputAction Action, float Delta)
{
    // Wait until the game's state is completely replicated.
    if( MRI == none || MRI.CR == none )
        return false;

    if( Action == IST_Press )
    {
        if (TryActivateTrialScoreboard(Key)) {
            return true;
        }

        if ((Key == IK_LeftMouse || Key == IK_RightMouse) && TryStopGhostWatch()) {
            return true;
        }

        // Handle the default reset key before other interactions, then preserve its existing bind.
        if (key == IK_Delete && TryReset()) {
            return true;
        }

        if (key == IK_Insert && TrySetCheckpoint()) {
            return true;
        }

        if (TryOpenUseMenu(Key)) {
            return false; // Don't return true, so we don't block legit map use-key cases.
        }

        if( Key == BTConfig.RankingTableKey )
        {
            if( MRI.CR.Text.Length > 0 )
                MRI.CR.Text.Length = 0;
            else ToggleRanking();
            return true;
        }

        if( Key == IK_Escape || (MRI.CR.Text.Length > 0 && Key == IK_Enter) )
        {
            if( MRI.CR.Text.Length > 0 )
            {
                MRI.CR.Text.Length = 0;
                return true;
            }
            return false;
        }

        if( Key == IK_GreyPlus )
        {
            BTConfig.BestTimesHUDScale = class'BTClient_Config'.static.ClampHUDScale(BTConfig.BestTimesHUDScale + 0.05);
            BTConfig.SaveConfig();
            return true;
        }
        else if( Key == IK_GreyMinus )
        {
            BTConfig.BestTimesHUDScale = class'BTClient_Config'.static.ClampHUDScale(BTConfig.BestTimesHUDScale - 0.05);
            BTConfig.SaveConfig();
            return true;
        }

        if (MRI != none && MRI.CR != none && !MRI.CR.bDeleteMe) {
            MRI.CR.ObserveLocalFirePress(ViewportOwner.Actor, Key);
        }
    }
    return false;
}

static final function bool IsKeyBoundToCommand(PlayerController player, int key, string command)
{
    local array<string> actions;
    local string keyName, binding, action;
    local int i, separator;

    keyName = player.ConsoleCommand("KEYNAME" @ key);
    binding = player.ConsoleCommand("KEYBINDING" @ keyName);
    Split(Repl(binding, Chr(9), " "), "|", actions);
    for (i = 0; i < actions.Length; ++i) {
        action = actions[i];
        while (Left(action, 1) == " ") {
            action = Mid(action, 1);
        }
        separator = InStr(action, " ");
        if (separator >= 0) {
            action = Left(action, separator);
        }
        if (action ~= command) {
            return true;
        }
    }

    return false;
}

private function bool TryActivateTrialScoreboard(EInputKey key)
{
    local PlayerController player;
    local HUD hud;
    local BTClient_TrialScoreBoard scoreboard;
    local GUIController controller;

    player = ViewportOwner.Actor;
    hud = player.myHUD;
    if (hud == none || !hud.bShowScoreBoard || hud.bHideHUD || hud.bShowLocalStats || hud.bShowDebugInfo) {
        return false;
    }

    scoreboard = BTClient_TrialScoreBoard(hud.ScoreBoard);
    controller = GUIController(ViewportOwner.GUIController);
    if (scoreboard == none || controller == none || controller.ActivePage != none
        || !IsKeyBoundToCommand(player, int(key), "Fire")
        || !controller.OpenMenu(string(class'BTGUI_TrialScoreboardPage'))) {
        return false;
    }

    BTGUI_TrialScoreboardPage(controller.ActivePage).BindScoreboard(scoreboard);
    if (key == IK_LeftMouse) {
        controller.bIgnoreNextRelease = true;
    }

    return true;
}

private function bool TrySetCheckpoint()
{
    if (ViewportOwner.Actor.Pawn == none || ViewportOwner.Actor.Pawn.Health <= 0) {
        return false;
    }

    SetCheckpoint();
    return true;
}

private function bool TryReset()
{
    if (ViewportOwner.Actor.Pawn == none || ViewportOwner.Actor.Pawn.Health <= 0) {
        return false;
    }

    if (MRI.CR.CPRI != none) {
        ClearCheckpoint();
        ViewportOwner.Actor.ConsoleCommand("Suicide");
        return true;
    }

    return false;
}

private function bool TryOpenUseMenu(EInputKey key)
{
    local PlayerController player;
    local BTLevelPod levelPod;
    local string keyName;
    local bool bCheckpoint, bLevelPod;

    player = ViewportOwner.Actor;
    if (player.Pawn == none || player.Pawn.Health <= 0) {
        return false;
    }

    // Most presses happen away from these menus. Only resolve the binding when
    // there is a nearby target, including actors with bCanUse disabled.
    bCheckpoint = (MRI.CR.CPRI != none && MRI.CR.CPRI.IsNearCheckpointHistory(player.Pawn))
        || MRI.CR.IsAtCheckpointResumeSpawn(player.Pawn);
    if (!bCheckpoint) {
        foreach player.Pawn.TouchingActors(class'BTLevelPod', levelPod) {
            bLevelPod = true;
            break;
        }
    }
    if (!bCheckpoint && !bLevelPod) {
        return false;
    }
    keyName = player.ConsoleCommand("KEYNAME" @ int(key));
    if (keyName == "" || !(player.ConsoleCommand("KEYBINDING" @ keyName) ~= "Use")) {
        return false;
    }
    if (bCheckpoint) {
        MRI.CR.ClientOpenCheckpointMenu();
        return true;
    }
    if (bLevelPod) {
        GUIController(ViewportOwner.GUIController).OpenMenu(string(class'BTGUI_LevelMenu'));
        return true;
    }

    return false;
}

exec function StartTimer()
{
    bTestRun = true;
    LastTickTime = MRI.Level.TimeSeconds;
    SendConsoleMessage( "Test-Run:ON" );
}

exec function PauseTimer()
{
    if( bTestRun )
    {
        bPauseTest = !bPauseTest;
        SendConsoleMessage( "Test-Run Paused:"$bPauseTest );
    }
}

exec function StopTimer()
{
    SendConsoleMessage( "Test-Run:OFF" );
    bTestRun = False;
    bPauseTest = False;
    //ElapsedTime = StopTime - StartTime;
    SendConsoleMessage( "Test-Run:"$FormatTime( ElapsedTime ) );

    ElapsedTime = 0;
    LastTickTime = 0;
}

exec function GotoLevel(coerce string levelName)
{
    BT("gotolevel"@levelName);
}

exec function ShowLevelsMenu()
{
    GUIController(ViewportOwner.Actor.Player.GUIController).OpenMenu(string(class'BTGUI_LevelMenu'));
}

exec function ShowTrophies()
{
    ShowCompetitorPanel(class'BTGUI_Trophies');
}

exec function ShowAchievements()
{
    ShowCompetitorPanel(class'BTGUI_Achievements');
}

exec function ShowMedalTarget()
{
    ShowCompetitorPanel(class'BTGUI_MedalTarget');
}

private function ShowCompetitorPanel(class<GUITabPanel> panelClass)
{
    local GUIController controller;
    local UnrealPlayer player;
    local UT2K4PlayerLoginMenu menu;
    local BTClient_Menu competitor;
    local GUITabPanel panel;

    player = UnrealPlayer(ViewportOwner.Actor);
    controller = GUIController(ViewportOwner.GUIController);
    if (player == none || controller == none) {
        return;
    }
    menu = UT2K4PlayerLoginMenu(controller.ActivePage);
    if (menu == none) {
        if (!controller.OpenMenu(player.LoginMenuClass)) {
            return;
        }
        menu = UT2K4PlayerLoginMenu(controller.ActivePage);
    }
    if (menu == none || menu.c_Main == none) {
        return;
    }
    if (!bMenuModified) {
        ModifyMenu();
    }
    competitor = BTClient_Menu(menu.c_Main.FindPanelClass(class'BTClient_Menu'));
    if (competitor != none && competitor.c_Tabs != none) {
        panel = competitor.c_Tabs.FindPanelClass(panelClass);
        if (panel != none && menu.c_Main.ActivateTabByPanel(competitor, true)) {
            competitor.c_Tabs.ActivateTabByPanel(panel, true);
        }
    }
}

private function TickProMode()
{
    local xPawn p;
    local BTClient_Ghost ghost;

    foreach ViewportOwner.Actor.DynamicActors( class'xPawn', p )
    {
        if( p.PlayerReplicationInfo == none )
        {
            continue;
        }

        if( p == ViewportOwner.Actor.ViewTarget )
        {
            if( p.bHidden )
            {
                p.SoundVolume = p.default.SoundVolume;
                p.bHidden = false;
            }
            ghost = BTClient_Ghost(p);
            if (ghost != none) {
                ghost.bHiddenByProMode = false;
            }
            continue;
        }

        ghost = BTClient_Ghost(p);
        if (ghost != none && ghost.ReplayRequester == ViewportOwner.Actor.PlayerReplicationInfo
            && !ghost.bWatchReplay) {
            if (ghost.bHiddenByProMode) {
                if (ghost.Health > 0) {
                    ghost.SoundVolume = ghost.default.SoundVolume;
                    ghost.bHidden = false;
                }
                ghost.bHiddenByProMode = false;
            }
            continue;
        }

        if( !p.bHidden )
        {
            p.SoundVolume = 0;
            p.bHidden = true;
            if (ghost != none) {
                ghost.bHiddenByProMode = true;
            }
            bPromodeWasPerformed = true;
        }
        else if( !BTConfig.bProfesionalMode && bPromodeWasPerformed )
        {
            p.SoundVolume = p.default.SoundVolume;
            p.bHidden = false;
            if (ghost != none) {
                ghost.bHiddenByProMode = false;
            }
        }
    }

    if( bPromodeWasPerformed && !BTConfig.bProfesionalMode )
    {
        bPromodeWasPerformed = false;
    }
}

exec function ProfileInputDelay()
{
    if (bProfileInputDelay) {
        InputDelayReport();
        bProfileInputDelay = false;
        InputProfilePendingCount = 0;
        bInputProfileFrameStarted = false;
        SendConsoleMessage("Input profiling stopped.");
        return;
    }

    InputProfilePendingCount = 0;
    InputProfileSamples = 0;
    InputProfileFrames = 0;
    InputProfileDropped = 0;
    InputProfileWaitSum = 0.0;
    InputProfileWaitMax = 0.0;
    InputProfileFrameSum = 0.0;
    InputProfileFrameMax = 0;
    InputProfileSlowFrames = 0;
    bInputProfileFrameStarted = false;
    bProfileInputDelay = true;
    SendConsoleMessage("Input profiling started. Use InputDelayReport for results.");
}

exec function InputDelayReport()
{
    local string report;

    report = "Input profile: presses=" $ InputProfileSamples $ " dropped=" $ InputProfileDropped
        $ " event-to-tick avg/max ms=" $ (InputProfileWaitSum/FMax(1, InputProfileSamples))
        $ "/" $ InputProfileWaitMax;
    SendConsoleMessage(report);
    Log(report, 'BTInputProfile');
    report = "Input profile: ticks=" $ InputProfileFrames
        $ " tick interval avg/max ms=" $ (InputProfileFrameSum/FMax(1, InputProfileFrames - 1))
        $ "/" $ InputProfileFrameMax $ " intervals over 33ms=" $ InputProfileSlowFrames;
    SendConsoleMessage(report);
    Log(report, 'BTInputProfile');
}

// Level's wall-clock fields update once per frame. Use a short repeating range
// to retain millisecond precision without overflowing an integer.
private function int InputProfileTime(LevelInfo level)
{
    return (level.Minute*60 + level.Second)*1000 + level.Millisecond;
}

private function int InputProfileInterval(int started, int finished)
{
    local int elapsed;

    elapsed = finished - started;
    if (elapsed < 0) {
        elapsed += 3600000;
    }
    return elapsed;
}

private function FinishInputProfileSamples(int now)
{
    local int i, elapsed;

    for (i = 0; i < InputProfilePendingCount; ++i) {
        elapsed = InputProfileInterval(InputProfilePending[i].Started, now);
        ++InputProfileSamples;
        InputProfileWaitSum += elapsed;
        InputProfileWaitMax = Max(InputProfileWaitMax, elapsed);
    }
    InputProfilePendingCount = 0;
}

event Tick(float DeltaTime)
{
    local int now, elapsed;

    if (!bProfileInputDelay || ViewportOwner == none || ViewportOwner.Actor == none) {
        TickInteraction(DeltaTime);
        return;
    }
    now = InputProfileTime(ViewportOwner.Actor.Level);
    if (bInputProfileFrameStarted) {
        elapsed = InputProfileInterval(InputProfileFrameStart, now);
        InputProfileFrameSum += elapsed;
        InputProfileFrameMax = Max(InputProfileFrameMax, elapsed);
        if (elapsed > 33) {
            ++InputProfileSlowFrames;
        }
    }
    InputProfileFrameStart = now;
    bInputProfileFrameStarted = true;
    FinishInputProfileSamples(now);
    TickInteraction(DeltaTime);
    ++InputProfileFrames;
}

private function TickInteraction(float DeltaTime)
{
    local BTClient_LevelReplication lastActiveLevel;
    local GUIController controller;

    CompletionFrameDelta = DeltaTime;

    if (ViewportOwner == none || ViewportOwner.Actor == none
        || ViewportOwner.Actor.bDeleteMe || MRI == none || MRI.bDeleteMe) {
        return;
    }

    // Wait for replication
    if( ViewportOwner.Actor.PlayerReplicationInfo != none )
    {
        if( !bMenuModified )
            ModifyMenu();

        // The menu can be recreated after travel, but does not need a search every frame.
        NextVotingMenuCheck -= DeltaTime;
        if (ViewportOwner.Actor.VoteReplicationInfo != none && NextVotingMenuCheck <= 0.0) {
            NextVotingMenuCheck = 0.25;
            ReplaceVotingMenu();
        }

        if( BTConfig != none && (BTConfig.bProfesionalMode || bPromodeWasPerformed) ) {
            TickProMode();
        }

        // Look for our ClientReplication object
        if( MRI.CR == none )
        {
            MRI.CR = Class'BTClient_ClientReplication'.static.GetCRI(ViewportOwner.Actor.PlayerReplicationInfo);
            if (MRI.CR != none) {
                MRI.CR.MRI = MRI;
            }
        }

        // Receiving server state...
        if (MRI.CR == none)
        {
            return;
        }

        if (bTraceDodgeTiming) {
            MRI.CR.TraceDodgeTiming(ViewportOwner.Actor);
        }
        if (MRI.CR.bOpenTrialBriefing && !bOpenedArrivalBriefing
            && ViewportOwner.Actor.Level.TimeSeconds >= NextArrivalBriefingAttempt) {
            NextArrivalBriefingAttempt = ViewportOwner.Actor.Level.TimeSeconds + 0.5;
            controller = GUIController(ViewportOwner.GUIController);
            if (controller != none) {
                if (UT2K4PlayerLoginMenu(controller.ActivePage) != none) {
                    controller.CloseMenu(true);
                }
                bOpenedArrivalBriefing = controller.OpenMenu(string(class'BTGUI_BriefingMenu'));
            }
        }

        SpectatedClient = MRI.CR.ResolveSpectatedClient(ViewportOwner.Actor);
        if (MRI.bSoloMap || BTClient_GhostReplication(SpectatedClient) != none) {
            MRI.CR.UpdateRunTimerClock();
        }
        if (BTClient_GhostReplication(SpectatedClient) != none && BTClient_Ghost(ViewportOwner.Actor.ViewTarget) != none
            && (BTConfig.bDisplayDodgeTiming ||
                BTConfig.bShowDodgeDirectionalArrows ||
                BTConfig.bDisplayFireRate)) {
            BTClient_GhostReplication(SpectatedClient).UpdateReplayMetrics(
                BTClient_Ghost(ViewportOwner.Actor.ViewTarget),
                BTConfig.bShowDodgeDirectionalArrows || BTConfig.bDisplayDodgeTiming
            );
        }
        if (BTConfig.bDisplaySpeed ||
            BTConfig.bDisplaySpeedZUnit ||
            BTConfig.bDisplayJumpTiming ||
            BTConfig.bShowDoubleJumpWindow ||
            BTConfig.bDisplayLandingDistance) {
            if (SpeedMeter == none) {
                SpeedMeter = new(self) class'BTClient_SpeedMeter';
            }
            SpeedMeter.Update(ViewportOwner.Actor, DeltaTime, BTConfig, SpectatedClient);
        } else {
            SpeedMeter = none;
        }

        if (BTConfig.bDisplayDodgeTiming || BTConfig.bShowDodgeDirectionalArrows) {
            // Observe the completed dodge without changing the pawn's direction.
            if (MRI != none && MRI.CR != none && !MRI.CR.bDeleteMe) {
                TrackDodgeTiming(ViewportOwner.Actor, MRI.CR);
            }
        } else if (MRI != none && MRI.CR != none && !MRI.CR.bDeleteMe) {
            MRI.CR.ClearDodgeTiming();
        }

        // Initialize the pawn's tracker before recording its first click. Read the
        // physical input before the optional buffer changes the input edges.
        if (BTConfig != none && MRI != none && MRI.CR != none && !MRI.CR.bDeleteMe) {
            if (BTConfig.bDisplayDodgeTiming) {
                MRI.CR.ObserveDodgeClick(ViewportOwner.Actor);
            }
            MRI.CR.UpdateDodgeInputBuffer(ViewportOwner.Actor, BTConfig.bBufferDodgeDoubleClicks, bTraceDodgeTiming);
        }

        if (BTConfig.bDisplayFireRate || ViewportOwner.Actor.Level.NetMode != NM_Standalone) {
            if (MRI.CR != none && !MRI.CR.bDeleteMe) {
                MRI.CR.UpdateLocalFireTiming(ViewportOwner.Actor,
                    ViewportOwner.Actor.Level.NetMode != NM_Standalone);
            }
        } else if (MRI.CR != none && !MRI.CR.bDeleteMe) {
            MRI.CR.ClearLocalFireTiming();
        }

        lastActiveLevel = ActiveLevel;
        ActiveLevel = GetCurrentLevel();
        if (MRI.CR != none && LocalPlayingLevel != MRI.CR.PlayingLevel) {
            LocalPlayingLevel = MRI.CR.PlayingLevel;
            LevelEntryNoticeUntil = ViewportOwner.Actor.Level.TimeSeconds + LevelEntryNoticeDuration;
            bLevelPodNoticePending = false;
        }
        if( ActiveLevel != lastActiveLevel )
        {
            if( lastActiveLevel != none )
            {
                lastActiveLevel.HideObjective();
            }

            if( ActiveLevel != none )
            {
                ActiveLevel.ShowObjective();
                HUD_Assault(myHUD).CurrentObjective = ActiveLevel.GetObjective();
            }
        }

        if( ActiveLevel == none )
        {
            HUD_Assault(myHUD).CurrentObjective = none;
        }

        UpdateCountdownTickEvent();
    }

    /* Speed Timer */
    if( bTestRun && !bPauseTest )
    {
        if( MRI.Level.TimeSeconds >= LastTickTime )
        {
            ++ ElapsedTime;
            LastTickTime = MRI.Level.TimeSeconds + 1.0;
        }
    }

    if(!ViewportOwner.Actor.Level.PhysicsVolume.bHidden)
    {
        SendConsoleMessage( "ShowAll is not allowed on this server, therefor you have been kicked" );
        ConsoleCommand( "Disconnect" );
    }
}

exec function TimeViewTarget()
{
    bHideSpectatedDodgeTiming = !bHideSpectatedDodgeTiming;
}

exec function TraceDodgeTiming()
{
    bTraceDodgeTiming = !bTraceDodgeTiming;
    if (MRI != none && MRI.CR != none) {
        MRI.CR.ResetDodgeTrace();
    }
    SendConsoleMessage("Dodge timing trace enabled: " $ bTraceDodgeTiming);
    Log("Trace enabled: " $ bTraceDodgeTiming, 'BTDodgeTrace');
}

private function TrackDodgeTiming(PlayerController player, BTClient_ClientReplication client)
{
    if (player == none || player.bDeleteMe || client == none || client.bDeleteMe) {
        return;
    }

    client.UpdateDodgeTiming(player);
}

private function vector GetCrosshairBounds(Canvas C, PlayerController player, Weapon weapon)
{
    local HUDBase baseHUD;
    local HUDBase.SpriteWidget crosshair;
    local int index;
    local float crosshairScale, textureTop, textureWidth, textureHeight, visibleHeight, pickupAge, top;
    local vector bounds;
    local bool bWeaponCrosshair;

    baseHUD = HUDBase(player.myHUD);
    bounds.Z = C.ClipY*0.5;
    if (baseHUD == none || !baseHUD.bCrosshairShow || baseHUD.Crosshairs.Length == 0) {
        return bounds;
    }

    index = baseHUD.CrosshairStyle;
    crosshairScale = baseHUD.CrosshairScale;
    bWeaponCrosshair = baseHUD.bUseCustomWeaponCrosshairs
        && weapon != none && weapon.CustomCrosshair != -1
        && weapon.CustomCrosshair != baseHUD.Crosshairs.Length;
    if (bWeaponCrosshair) {
        index = weapon.CustomCrosshair;
        crosshairScale = weapon.CustomCrosshairScale;
    }

    crosshair = baseHUD.Crosshairs[Clamp(index, 0, baseHUD.Crosshairs.Length - 1)];
    if (bWeaponCrosshair && weapon.CustomCrosshairTexture != none && weapon.CustomCrosshairTextureName != "") {
        crosshair = baseHUD.Crosshairs[0];
        crosshair.WidgetTexture = weapon.CustomCrosshairTexture;
    }
    if (crosshair.WidgetTexture == none) {
        return bounds;
    }

    // Match HudCDeathMatch's sprite scale and pickup animation.
    textureTop = Min(crosshair.TextureCoords.Y1, crosshair.TextureCoords.Y2);
    textureHeight = Abs(crosshair.TextureCoords.Y2 - crosshair.TextureCoords.Y1);
    if (textureHeight == 0.0) {
        textureHeight = crosshair.WidgetTexture.MaterialVSize();
    }
    textureWidth = Abs(crosshair.TextureCoords.X2 - crosshair.TextureCoords.X1);
    if (textureWidth == 0.0) {
        textureWidth = crosshair.WidgetTexture.MaterialUSize();
    }
    visibleHeight = class'BTClient_Resources'.static.GetCrosshairTextureBottom(crosshair.WidgetTexture, textureTop + textureHeight);
    visibleHeight = FClamp(visibleHeight - textureTop, 0.0, textureHeight);
    pickupAge = player.Level.TimeSeconds - baseHUD.LastPickupTime;
    crosshairScale *= crosshair.TextureScale*0.5*(1.0 + 5.0*FMax(0.0, FMin(pickupAge, 0.4 - pickupAge)));
    bounds.X = Abs(crosshair.PosX*C.ClipX + crosshair.OffsetX*baseHUD.ResScaleX - C.ClipX*0.5)
        + textureWidth*0.5*crosshairScale*baseHUD.ResScaleX;
    top = crosshair.PosY*C.ClipY + (crosshair.OffsetY - textureHeight*0.5*crosshairScale)*baseHUD.ResScaleY;
    bounds.Y = FMax(0.0, C.ClipY*0.5 - top);
    bounds.Z = FMax(bounds.Z, crosshair.PosY*C.ClipY
        + (crosshair.OffsetY + (visibleHeight - textureHeight*0.5)*crosshairScale)*baseHUD.ResScaleY);
    return bounds;
}

private function float GetHUDResolutionScale(Canvas C)
{
    return FClamp(C.ClipY/1080.0, 0.65, 2.0);
}

private function float GetWeaponCooldownTop(
    Canvas C,
    PlayerController player,
    float crosshairBottom,
    float weaponScale,
    optional float dodgeScale)
{
    if (BTConfig.bDisplayDodgeTiming && BTConfig.DodgeTimerPosition == DTP_Crosshair) {
        if (dodgeScale <= 0.0) {
            dodgeScale = GetHUDResolutionScale(C)*BTConfig.GetHUDScale(player, BTConfig.CrosshairHUDScale);
        }
        return crosshairBottom + DodgeCrosshairGap*dodgeScale + 5.0*weaponScale;
    }

    return crosshairBottom + 4.0*weaponScale;
}

private function float RenderDodgeTiming(
    Canvas C,
    PlayerController player,
    float bottomRowY,
    optional bool bReserveRow)
{
    local Pawn viewedPawn;
    local BTClient_ClientReplication source;
    local BTClient_DodgeTiming.sDodgeTiming timing;
    local vector crosshair, arrowPositions[4];
    local float now, dilation, elapsed, scale, weaponScale, centerX, centerY, sideX;
    local float crosshairHUDScale, resolutionScale, timerHUDScale, timerScale, arrowPitch;
    local float recoveryOpacity, denialOpacity, labelOpacity, progress, rowHeight, tapOpacity, clickLabelOpacity;
    local float lineY, crosshairDodgeTop, lineWidth, lineHeight, lineGap, leftX, rightX, fillWidth, labelOffset, labelWidth;
    local float timerLeft, timerTextHeight, barY, rowSize;
    local float timerCenterY, groupWidth, groupHeight, groupTop, barX, barWidth, barGap;
    local float clickX, clickSlide, slideRemaining, sampleWidth, sampleHeight;
    local byte wallDirections, oldStyle;
    local int direction;
    local Color oldColor, tint, labelTint, clickTint;
    local bool bOldCenter, bDrawTimer, bCenteredTimer;
    local string timingText, clickText;
    local Font oldFont;

    rowSize = DodgeTimerRowSize;
    if (BTConfig.bSingleDodgeProgressBar
        && (BTConfig.DodgeBarPosition == DBP_Above || BTConfig.DodgeBarPosition == DBP_Below)) {
        rowSize += 12.0;
    }
    // Keep the speed widget in place even when the dodge timer has faded.
    if (bReserveRow) {
        timerHUDScale = BTConfig.GetHUDScale(player, BTConfig.MovementHUDScale);
        resolutionScale = GetHUDResolutionScale(C);
        timerScale = resolutionScale*timerHUDScale;
        rowHeight = rowSize*timerScale;
    }

    viewedPawn = Pawn(player.ViewTarget);
    if (viewedPawn == none && (player.ViewTarget == none || player.ViewTarget == player)) {
        viewedPawn = player.Pawn;
    }
    if (viewedPawn == none || viewedPawn.Health <= 0) {
        return rowHeight;
    }
    if (viewedPawn == player.Pawn) {
        if (MRI != none && MRI.CR != none && !MRI.CR.bDeleteMe) {
            timing = MRI.CR.GetLocalDodgeTiming();
        }
    } else if (!bHideSpectatedDodgeTiming) {
        source = class'BTClient_ClientReplication'.static.GetCRI(viewedPawn.PlayerReplicationInfo);
        if (source != none) {
            timing = source.SpectatorDodgeTiming;
        }
    }
    if (timing.SourcePawn != viewedPawn) {
        return rowHeight;
    }

    now = player.Level.TimeSeconds;
    dilation = FMax(0.01, player.Level.TimeDilation);
    if (BTConfig.bDisplayDodgeTiming) {
        if (timing.bDodgeInProgress && now < timing.StatusExpiresAt) {
            recoveryOpacity = 1.0;
        } else if (timing.ReadyAt > 0.0) {
            elapsed = (now - timing.ReadyAt)/dilation;
            progress = 1.0 - FClamp(-elapsed*class'BTClient_DodgeTiming'.default.DodgeInputRate
                /class'BTClient_DodgeTiming'.default.DodgeLockout, 0.0, 1.0);
            recoveryOpacity = FClamp(1.0 - elapsed/class'BTClient_DodgeTiming'.default.RecoveryFade, 0.0, 1.0);
        }
        if (timing.bHasCooldownProgress) {
            progress = timing.CooldownProgress;
        }
        if (timing.EventDirection != 0) {
            elapsed = (now - timing.EventAt)/dilation;
            if (timing.Delta < 0.0) {
                denialOpacity = FClamp(1.0 - (elapsed - class'BTClient_DodgeTiming'.default.DenialHoldTime)
                    /class'BTClient_DodgeTiming'.default.DenialFadeTime, 0.0, 1.0);
                labelOpacity = denialOpacity;
            } else {
                labelOpacity = FClamp(1.0 - elapsed/class'BTClient_DodgeTiming'.default.TimingFade, 0.0, 1.0);
            }
        }
        if (timing.TapAt > 0.0) {
            elapsed = (now - timing.TapAt)/dilation;
            if (elapsed >= 0.0) {
                tapOpacity = FClamp(1.0 - elapsed/DodgeClickCueTime, 0.0, 1.0);
                recoveryOpacity = FMax(recoveryOpacity, tapOpacity);
            }
        }
        if (BTConfig.bShowDodgeClickTiming && timing.bTapHasTiming && timing.TapTimingAt > 0.0) {
            elapsed = (now - timing.TapTimingAt)/dilation;
            if (elapsed >= 0.0) {
                slideRemaining = 1.0 - FClamp(elapsed/DodgeClickSlideTime, 0.0, 1.0);
                clickSlide = 1.0 - slideRemaining*slideRemaining*slideRemaining;
                clickLabelOpacity = FClamp(1.0 - (elapsed - DodgeClickLabelHold)/DodgeClickLabelFade, 0.0, 1.0);
                clickLabelOpacity *= clickSlide;
                recoveryOpacity = FMax(recoveryOpacity, clickLabelOpacity*0.45);
            }
        }
    }
    if (BTConfig.bShowDodgeDirectionalArrows && now < timing.StatusExpiresAt) {
        wallDirections = timing.WallDirections;
    }
    bDrawTimer = recoveryOpacity > 0.0 || labelOpacity > 0.0 || denialOpacity > 0.0 || clickLabelOpacity > 0.0;
    if (wallDirections == 0 && !bDrawTimer) {
        return rowHeight;
    }

    bCenteredTimer = BTConfig.DodgeTimerPosition != DTP_Crosshair;
    crosshairHUDScale = BTConfig.GetHUDScale(player, BTConfig.CrosshairHUDScale);
    if (!bReserveRow) {
        resolutionScale = GetHUDResolutionScale(C);
        timerHUDScale = crosshairHUDScale;
        if (bCenteredTimer) {
            timerHUDScale = BTConfig.GetHUDScale(player, BTConfig.MovementHUDScale);
        }
        timerScale = resolutionScale*timerHUDScale;
    }
    if (wallDirections != 0 || !bCenteredTimer) {
        crosshair = GetCrosshairBounds(C, player, viewedPawn.Weapon);
    }
    if (BTConfig.bDisplayFireRate) {
        weaponScale = FClamp(C.ClipY/720.0, 0.65, 2.0)*crosshairHUDScale;
    }
    crosshairDodgeTop = crosshair.Z + DodgeCrosshairGap*timerScale;
    if (!bCenteredTimer && BTConfig.bDisplayFireRate) {
        // The weapon cooldown brackets sit below the crosshair. Keep the dodge
        // timer below those fire-angle indicators instead of drawing over them.
        crosshairDodgeTop = GetWeaponCooldownTop(C, player, crosshair.Z, weaponScale, timerScale)
            + 28.0*weaponScale + 4.0*timerScale;
    }
    centerX = C.ClipX*0.5;
    if (bDrawTimer) {
        lineHeight = FMax(1.0, Round(1.5*timerScale));
        if (BTConfig.DodgeTimerPosition == DTP_Midway) {
            lineY = (C.ClipY*0.5 + bottomRowY)*0.5 - lineHeight*0.5;
        } else if (BTConfig.DodgeTimerPosition == DTP_AboveSpeed) {
            lineY = bottomRowY + (rowSize*timerScale - lineHeight)*0.5;
        } else {
            lineY = crosshairDodgeTop;
        }
    }
    tint = #0xC2B7F4FF;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    bOldCenter = C.bCenter;
    C.Style = 5;
    C.bCenter = false;

    if (!BTConfig.bSingleDodgeProgressBar && (labelOpacity > 0.0 || clickLabelOpacity > 0.0)) {
        if (!bCenteredTimer) {
            labelOffset = FMax(34.0*timerScale, crosshair.X + 8.0*timerScale);
            if (BTConfig.bDisplayFireRate) {
                labelOffset = FMax(labelOffset, 43.0*weaponScale + 8.0*timerScale);
            }
        }
    }
    if (labelOpacity > 0.0) {
        // The first dodge has no previous cooldown interval. Show its timing instead.
        if (BTConfig.bShowDodgeInterval && timing.Interval > 0.0 && timing.Delta >= 0.0) {
            timingText = FormatTimeCompact(BTConfig.GetMetricTime(timing.Interval, player.Level), true);
        } else {
            timingText = FormatTimeCompact(BTConfig.GetMetricTime(Abs(timing.Delta), player.Level), true);
        }

    }
    if (BTConfig.bSingleDodgeProgressBar) {
        // Measure the timer even during click feedback, when the result may have faded.
        oldFont = C.Font;
        C.Font = class'BTClient_Resources'.static.GetRecordTimeFont(C, 0.62,, timerHUDScale);
        if (timingText == "") {
            C.TextSize("00.000", labelWidth, timerTextHeight);
        } else {
            C.TextSize(timingText, labelWidth, timerTextHeight);
        }
        C.Font = oldFont;
        barWidth = BTConfig.GetDodgeBarWidth()*timerScale;
        barGap = 5.0*timerScale;
        groupWidth = labelWidth + barGap + barWidth;
        groupHeight = timerTextHeight;
        if (BTConfig.DodgeBarPosition == DBP_Above || BTConfig.DodgeBarPosition == DBP_Below) {
            groupWidth = FMax(labelWidth, barWidth);
            groupHeight += barGap + lineHeight;
        }

        // Anchor the entire timer and bar together at the selected HUD position.
        timerCenterY = lineY + lineHeight*0.5;
        if (!bCenteredTimer) {
            timerCenterY = crosshairDodgeTop + groupHeight*0.5;
        }
        groupTop = timerCenterY - groupHeight*0.5;
        timerLeft = centerX - groupWidth*0.5;
        switch (BTConfig.DodgeBarPosition) {
            case DBP_Above:
                barX = centerX - barWidth*0.5;
                barY = groupTop;
                timerLeft = centerX - labelWidth*0.5;
                timerCenterY = barY + lineHeight + barGap + timerTextHeight*0.5;
                break;
            case DBP_Below:
                timerLeft = centerX - labelWidth*0.5;
                timerCenterY = groupTop + timerTextHeight*0.5;
                barX = centerX - barWidth*0.5;
                barY = groupTop + timerTextHeight + barGap;
                break;
            case DBP_Right:
                barX = timerLeft + labelWidth + barGap;
                barY = timerCenterY - lineHeight*0.5;
                break;
            default:
                barX = timerLeft;
                timerLeft += barWidth + barGap;
                barY = timerCenterY - lineHeight*0.5;
                break;
        }
    }
    if (labelOpacity > 0.0) {
        labelTint = tint;
        if (denialOpacity > 0.0) {
            labelTint = default.TimeNegativeColor;
        }
        if (BTConfig.bSingleDodgeProgressBar) {
            DrawMovementTimingText(C, timingText, timerLeft, timerCenterY,
                timerHUDScale, 2.0*timerScale, labelTint, labelOpacity);
        } else {
            labelWidth = DrawMovementTimingText(C, timingText, centerX + labelOffset, lineY + lineHeight*0.5,
                timerHUDScale, 2.0*timerScale, labelTint, labelOpacity, bCenteredTimer);
        }
    }

    // Click feedback has its own slot so it can remain visible alongside the dodge result.
    if (clickLabelOpacity > 0.0) {
        clickText = FormatTimeCompact(BTConfig.GetMetricTime(Abs(timing.TapDelta), player.Level), true);
        if (timing.bTapTimingEarly) {
            clickTint = #0xF5AE5BFF;
        } else {
            clickTint = #0xC2B7F4FF;
        }
        if (BTConfig.bSingleDodgeProgressBar) {
            clickX = centerX + groupWidth*0.5 + 6.0*timerScale;
        } else if (bCenteredTimer) {
            clickX = centerX + FMax(20.0*timerScale, labelWidth*0.5 + 5.0*timerScale) + 27.0*timerScale;
        } else {
            oldFont = C.Font;
            C.Font = class'BTClient_Resources'.static.GetRecordTimeFont(C, 0.62,, timerHUDScale);
            C.TextSize("00.000", sampleWidth, sampleHeight);
            C.Font = oldFont;
            clickX = centerX + labelOffset + FMax(labelWidth, sampleWidth) + 6.0*timerScale;
        }
        // Ease the click label outward from the timer, as the jump split does.
        if (BTConfig.bSingleDodgeProgressBar) {
            clickX -= 3.0*timerScale*(1.0 - clickSlide);
        } else {
            clickX -= 8.0*timerScale*(1.0 - clickSlide);
            timerCenterY = lineY + lineHeight*0.5;
        }
        DrawMovementTimingText(C, clickText, clickX, timerCenterY,
            timerHUDScale, 2.0*timerScale, clickTint, clickLabelOpacity);
    }

    if (recoveryOpacity > 0.0 || denialOpacity > 0.0) {
        lineWidth = 21.0*timerScale;
        if (BTConfig.bSingleDodgeProgressBar) {
            lineWidth = BTConfig.GetDodgeBarWidth()*timerScale;
        }
        lineGap = 5.0*timerScale;
        if (bCenteredTimer) {
            lineGap = FMax(20.0*timerScale, labelWidth*0.5 + 5.0*timerScale);
        }
        leftX = centerX - lineGap - lineWidth;
        rightX = centerX + lineGap;
        if (BTConfig.bSingleDodgeProgressBar) {
            leftX = barX;
        } else {
            barY = lineY;
        }
        C.DrawColor = #0x9184B8FF;
        C.DrawColor.A = byte(125.0*recoveryOpacity);
        if (tapOpacity > 0.0) {
            if (timing.bTapEarly && (timing.bDodgeInProgress || timing.ReadyAt > now)) {
                // Keep the warning on the track so the cooldown fill stays readable.
                C.DrawColor = #0xF5AE5BFF;
                C.DrawColor.A = byte(100.0*tapOpacity*recoveryOpacity);
            } else {
                C.DrawColor.A = byte((125.0 + 85.0*tapOpacity)*recoveryOpacity);
            }
        }
        if (denialOpacity > 0.0) {
            C.DrawColor = default.TimeNegativeColor;
            C.DrawColor.A = byte(230.0*denialOpacity);
        }
        C.SetPos(leftX, barY);
        C.DrawTile(Texture'Engine.WhiteTexture', lineWidth, lineHeight, 0, 0, 1, 1);
        if (!BTConfig.bSingleDodgeProgressBar) {
            C.SetPos(rightX, lineY);
            C.DrawTile(Texture'Engine.WhiteTexture', lineWidth, lineHeight, 0, 0, 1, 1);
        }
        // Keep the cooldown fill visible even while the denial fades behind it.
        if (progress > 0.0 && recoveryOpacity > 0.0) {
            fillWidth = lineWidth*progress;
            C.DrawColor = tint;
            C.DrawColor.A = byte(210.0*recoveryOpacity);
            C.SetPos(leftX, barY);
            C.DrawTile(Texture'Engine.WhiteTexture', fillWidth, lineHeight, 0, 0, 1, 1);
            if (!BTConfig.bSingleDodgeProgressBar) {
                C.SetPos(rightX + lineWidth - fillWidth, lineY);
                C.DrawTile(Texture'Engine.WhiteTexture', fillWidth, lineHeight, 0, 0, 1, 1);
            }
        }
    }

    if (wallDirections != 0) {
        centerY = C.ClipY*0.5;
        scale = resolutionScale*crosshairHUDScale;
        sideX = FMax(26.0*scale, crosshair.X + 7.0*scale);
        // The available directions are packed in the engine's left, right, forward, back order.
        arrowPositions[0].X = centerX - sideX;
        arrowPositions[0].Y = centerY;
        arrowPositions[1].X = centerX + sideX;
        arrowPositions[1].Y = centerY;
        arrowPositions[2].X = centerX;
        arrowPositions[2].Y = centerY - FMax(18.0*scale, crosshair.Y + 7.0*scale);
        arrowPositions[3].X = centerX;
        arrowPositions[3].Y = crosshair.Z + 14.0*scale;
        if (BTConfig.bDisplayFireRate && (wallDirections & 8) != 0) {
            // Leave room for the weapon cooldown below the crosshair.
            arrowPositions[3].Y = GetWeaponCooldownTop(C, player, crosshair.Z,
                weaponScale, timerScale) + 32.0*weaponScale;
        }
        arrowPitch = FMax(1.15, 1.4*resolutionScale)*crosshairHUDScale;
        C.DrawColor = tint;
        C.DrawColor.A = 132;
        for (direction = 0; direction < ArrayCount(arrowPositions); ++direction) {
            if ((wallDirections & (1 << direction)) != 0) {
                DrawMovementArrow(C, arrowPositions[direction].X, arrowPositions[direction].Y,
                    arrowPitch, direction < 2, (direction & 1) != 0, 1.0);
            }
        }
    }

    C.Style = oldStyle;
    C.DrawColor = oldColor;
    C.bCenter = bOldCenter;

    return rowHeight;
}

private function RenderJumpTiming(Canvas C, PlayerController player)
{
    local Pawn viewedPawn;
    local vector crosshair;
    local float duration, secondDuration, opacity, readiness, resolutionScale, hudScale, scale;
    local float x, y, pitch, lowerY, upperY, markerX, markerWidth, markerHeight, markerY, splitSlide;
    local float oldX, oldY, oldYL;
    local Color oldColor, tint;
    local byte oldStyle, jumpCount;
    local bool bOldCenter;

    viewedPawn = class'BTClient_SpeedMeter'.static.GetMovementPawn(player);
    if (!SpeedMeter.GetJumpTiming(viewedPawn, BTConfig, duration, opacity, readiness, jumpCount, secondDuration, splitSlide)) {
        return;
    }

    resolutionScale = GetHUDResolutionScale(C);
    hudScale = BTConfig.GetHUDScale(player, BTConfig.CrosshairHUDScale);
    scale = resolutionScale*hudScale;
    crosshair = GetCrosshairBounds(C, player, viewedPawn.Weapon);
    pitch = FMax(1.0, 1.2*resolutionScale)*hudScale;
    x = C.ClipX*0.5;
    // Keep the jump cue beyond the space used by the forward wall-dodge arrow.
    y = C.ClipY*0.5 - FMax(18.0*resolutionScale*hudScale, crosshair.Y + 7.0*resolutionScale*hudScale)
        - (7.0*pitch + 4.0*scale);

    oldStyle = C.Style;
    oldColor = C.DrawColor;
    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    bOldCenter = C.bCenter;
    C.Style = 5;
    C.bCenter = false;

    if (readiness >= 0.0) {
        lowerY = y + 2.5*pitch;
        upperY = y - 2.5*pitch;
        if (readiness >= 1.0) {
            C.DrawColor = C.MakeColor(113, 225, 199, 230);
            DrawMovementArrow(C, x, lowerY, pitch, false, false, 1.0);
            DrawMovementArrow(C, x, upperY, pitch, false, false, 1.0);
        } else {
            C.DrawColor = C.MakeColor(145, 132, 184, 104);
            DrawMovementArrow(C, x, lowerY, pitch, false, false, 1.0);
            DrawMovementArrow(C, x, upperY, pitch, false, false, 1.0);
            C.DrawColor = C.MakeColor(194, 183, 244, 205);
            DrawMovementArrow(C, x, lowerY, pitch, false, false, FMin(1.0, readiness*2.0));
            DrawMovementArrow(C, x, upperY, pitch, false, false, FMax(0.0, readiness*2.0 - 1.0));
        }
    }

    if (opacity > 0.0) {
        tint = #0xC2B7F4FF;
        markerX = x + 10.0*scale;
        markerWidth = 6.0*scale;
        markerHeight = FMax(1.0, Round(scale));
        markerY = y - markerHeight*0.5;
        if (jumpCount == 2) {
            markerY -= 1.5*scale*splitSlide;
        }

        C.DrawColor = tint;
        C.DrawColor.A = byte(180.0*opacity);
        C.SetPos(markerX, markerY);
        C.DrawTile(Texture'Engine.WhiteTexture', markerWidth, markerHeight, 0, 0, 1, 1);
        if (jumpCount == 2) {
            C.DrawColor.A = byte(180.0*opacity*splitSlide);
            C.SetPos(markerX, markerY + 3.0*scale);
            C.DrawTile(Texture'Engine.WhiteTexture', markerWidth, markerHeight, 0, 0, 1, 1);
        }
        markerX += markerWidth + 4.0*scale;
        if (jumpCount == 2) {
            markerX += (DrawMovementTimingText(C, FormatTimeCompact(
                BTConfig.GetMetricTime(secondDuration, player.Level), true, true), markerX,
                y, hudScale, 2.0*scale, tint, opacity*splitSlide) + 8.0*scale)*splitSlide;
        }
        DrawMovementTimingText(C, FormatTimeCompact(BTConfig.GetMetricTime(duration, player.Level), true, true), markerX,
            y, hudScale, 2.0*scale, tint, opacity);
    }

    C.Style = oldStyle;
    C.DrawColor = oldColor;
    C.bCenter = bOldCenter;
    C.CurX = oldX;
    C.CurY = oldY;
    C.CurYL = oldYL;
}

private function float DrawMovementTimingText(
    Canvas C,
    string timingText,
    float x,
    float centerY,
    float hudScale,
    float rightPadding,
    Color tint,
    float opacity,
    optional bool bCentered)
{
    local float textWidth, textHeight, y;
    local Font oldFont;

    oldFont = C.Font;
    C.Font = class'BTClient_Resources'.static.GetRecordTimeFont(C, 0.62,, hudScale);
    C.TextSize(timingText, textWidth, textHeight);
    if (bCentered) {
        x -= textWidth*0.5;
    }
    x = FMin(x, C.ClipX - textWidth - rightPadding);
    x = Round(x);
    y = Round(centerY - textHeight*0.5);

    C.DrawColor = #0x07131CFF;
    C.DrawColor.A = byte(176.0*opacity);
    C.SetPos(x + 1.0, y + 1.0);
    C.DrawTextClipped(timingText);
    C.DrawColor = tint;
    C.DrawColor.A = byte(255.0*opacity);
    C.SetPos(x, y);
    C.DrawTextClipped(timingText);

    C.Font = oldFont;

    return textWidth;
}

private function DrawMovementArrow(
    Canvas C,
    float x,
    float y,
    float pitch,
    bool bHorizontal,
    bool bReversed,
    float fill)
{
    local int step;
    local float depth, span, stepSize;

    if (fill <= 0.0) {
        return;
    }

    for (step = 0; step < 4; ++step) {
        stepSize = FClamp((float(step + 1) - 4.0*(1.0 - fill))*pitch, 0.0, pitch);
        if (stepSize <= 0.0) {
            continue;
        }

        depth = (float(step) - 2.0)*pitch;
        if (bReversed) {
            depth = -depth - pitch;
        } else {
            depth += pitch - stepSize;
        }
        span = float(step*2 + 1)*pitch;
        if (bHorizontal) {
            C.SetPos(x + depth, y - span*0.5);
            C.DrawTile(Texture'Engine.WhiteTexture', stepSize, span, 0, 0, 1, 1);
        } else {
            C.SetPos(x - span*0.5, y + depth);
            C.DrawTile(Texture'Engine.WhiteTexture', span, stepSize, 0, 0, 1, 1);
        }
    }
}

private function RenderWeaponCooldown(Canvas C, PlayerController player)
{
    local float hudScale, scale, centerX, top, width, height, x, u, ul;
    local float progress, hiddenFraction, textWidth, textHeight;
    local float now, readyAt, labelOpacity, bracketOpacity;
    local float eventAt, cooldownLength, timingDelta, deniedUntil, deniedOpacity;
    local int i, packed, remaining;
    local Pawn viewedPawn;
    local BTClient_ClientReplication source, localClient;
    local BTClient_ClientReplication.sLocalFireTiming localFireTiming;
    local vector crosshairBounds;
    local string delayText;
    local byte oldStyle;
    local color oldColor;
    local Font oldFont;
    local bool bOldCenter;

    viewedPawn = Pawn(player.ViewTarget);
    if (viewedPawn == none || viewedPawn.bSpecialCrosshair) {
        return;
    }

    now = player.Level.TimeSeconds;
    if (viewedPawn == player.Pawn) {
        if (MRI == none || MRI.CR == none || MRI.CR.bDeleteMe) {
            return;
        }
        localClient = MRI.CR;
        localFireTiming = localClient.GetLocalFireTiming();
        if (!localFireTiming.bShow || viewedPawn.Weapon != localFireTiming.TrackedWeapon) {
            return;
        }
        readyAt = localFireTiming.Modes[localFireTiming.CooldownMode].ReadyAt;
        cooldownLength = localFireTiming.Modes[localFireTiming.CooldownMode].CooldownLength;
        eventAt = localFireTiming.EventAt;
        timingDelta = localFireTiming.Delta;
        deniedUntil = localFireTiming.DeniedUntil;
    } else {
        source = class'BTClient_ClientReplication'.static.GetCRI(viewedPawn.PlayerReplicationInfo);
        if (source == none || source.SpectatorFireTiming.SourcePawn != viewedPawn
            || source.SpectatorFireTiming.PackedCooldown == 0) {
            return;
        }

        packed = source.SpectatorFireTiming.PackedCooldown;
        remaining = class'BTClient_ClientReplication'.static.GetFireTimingRemaining(packed);
        eventAt = source.SpectatorFireTiming.EventTime;
        readyAt = eventAt + remaining*0.01;
        cooldownLength = ((packed >> 16) & 65535)*0.01;
        timingDelta = source.SpectatorFireTiming.DeltaMilliseconds*0.001;
        if (timingDelta < 0.0) {
            deniedUntil = eventAt + 0.25;
        }
    }
    timingDelta = BTConfig.GetMetricTime(timingDelta, player.Level);
    if (viewedPawn != player.Pawn || eventAt >= 0.0) {
        labelOpacity = FClamp(1.0 - (now - eventAt), 0.0, 1.0);
    }
    bracketOpacity = FClamp(1.0 - (now - readyAt)/0.35, 0.0, 1.0);
    deniedOpacity = FClamp((deniedUntil - now)/0.25, 0.0, 1.0);
    bracketOpacity = FMax(bracketOpacity, deniedOpacity);
    if (labelOpacity <= 0.0 && bracketOpacity <= 0.0) {
        return;
    }

    progress = 1.0 - FClamp((readyAt - now)/FMax(cooldownLength, 0.01), 0.0, 1.0);
    hiddenFraction = 1.0 - progress;
    hudScale = BTConfig.GetHUDScale(player, BTConfig.CrosshairHUDScale);
    scale = FClamp(C.ClipY/720.0, 0.65, 2.0)*hudScale;
    centerX = C.ClipX*0.5;
    crosshairBounds = GetCrosshairBounds(C, player, viewedPawn.Weapon);
    top = GetWeaponCooldownTop(C, player, crosshairBounds.Z, scale);
    width = 21.0*scale;
    height = 28.0*scale;

    oldStyle = C.Style;
    oldColor = C.DrawColor;
    oldFont = C.Font;
    bOldCenter = C.bCenter;
    C.Style = 5;
    C.bCenter = false;
    for (i = 0; i < 2 && bracketOpacity > 0.0; ++i) {
        x = centerX - 43.0*scale;
        u = 0;
        ul = 32;
        if (i == 1) {
            x = centerX + 43.0*scale - width;
            u = 32;
            ul = -32;
        }

        if (deniedOpacity > 0.0) {
            C.DrawColor = NegativeColor;
            C.DrawColor.A = byte(255.0*deniedOpacity);
        } else {
            C.DrawColor = #0x688394FF;
            C.DrawColor.A = byte(95.0*bracketOpacity);
        }
        C.SetPos(x, top);
        C.DrawTile(Texture'WeaponCooldownBracket', width, height, u, 64, ul, -64);
        if (progress > 0.0 && deniedOpacity <= 0.0) {
            C.DrawColor = #0x81D6C8FF;
            C.DrawColor.A = byte(220.0*bracketOpacity);
            C.SetPos(x, top + height*hiddenFraction);
            C.DrawTile(Texture'WeaponCooldownBracket', width, height*progress, u, 64*progress, ul, -64*progress);
        }
    }

    if (labelOpacity > 0.0) {
        delayText = FormatTimeCompact(timingDelta, true);
        if (int(timingDelta*100.0) == 0) {
            delayText = FormatTimeCompact(0.0, true);
        } else if (timingDelta > 0.0) {
            delayText = "+" $ delayText;
        }
        C.Font = class'BTClient_Resources'.static.GetRecordTimeFont(C, 0.62,, hudScale);
        C.TextSize(delayText, textWidth, textHeight);
        x = centerX - textWidth*0.5;
        top += (height - textHeight)*0.38;
        C.DrawColor = #0x07131CFF;
        C.DrawColor.A = byte(176.0*labelOpacity);
        C.SetPos(x + 1.0, top + 1.0);
        C.DrawTextClipped(delayText);
        C.DrawColor = #0xDAE9ECFF;
        if (timingDelta < 0.0) {
            C.DrawColor = NegativeColor;
        } else if (timingDelta <= 0.15 && now - eventAt < 0.25) {
            C.DrawColor = #0x8AE9D8FF;
        }
        C.DrawColor.A = byte(255.0*labelOpacity);
        C.SetPos(x, top);
        C.DrawTextClipped(delayText);
    }

    C.Style = oldStyle;
    C.DrawColor = oldColor;
    C.Font = oldFont;
    C.bCenter = bOldCenter;
}

event Initialized()
{
    local DefaultPhysicsVolume DPV;

    BTConfig = class'BTClient_Config'.static.FindSavedData();

    // Hide so that "ShowAll" will set bHidden to false, and if so, we can kick the player for using "ShowAll".
    foreach ViewportOwner.Actor.DynamicActors( class'DefaultPhysicsVolume', DPV )
    {
        DPV.bHidden = true;
        break;
    }

    UpdateToggleKey();

    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_HUD', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_MultiColumnList', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_ListSelection', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_CategorySelection', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_Header', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle(class'BTClient_STY_TrialHeader', true);
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_Footer', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_Label', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY2EditBox', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_ComboList', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_ComboButton', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_CheckBox', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY2SectionHeaderTop', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_Button', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle(class'BTClient_STY_SecondaryButton', true);
    GUIController(ViewportOwner.GUIController).RegisterStyle(class'BTClient_STY_PrimaryButton', true);
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_TabButton', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_EscapeTabButton', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_CloseButton', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_ContextMenu', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle(class'BTClient_STY_ContextSelection', true);
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_ScrollZone', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_ScrollGrip', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_VertUpButton', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_VertDownButton', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle(class'BTClient_STY_Spinner', true);
}

exec function UpdateToggleKey()
{
    local string Key;

    Key = class'Interactions'.static.GetFriendlyName( BTConfig.RankingTableKey );
    if( Len( OldKey ) == 0 )
    {
        RankingKeyMsg = Repl( RankingKeyMsg, "%KEY%", BTConfig.CGoldText$Key$class'HUD'.default.WhiteColor );
    }
    else
    {
        RankingKeyMsg = Repl( RankingKeyMsg, OldKey, BTConfig.CGoldText $Key$class'HUD'.default.WhiteColor );
    }
    OldKey = Key;
}

final function ClientInitialized( BTClient_MutatorReplicationInfo mutRep )
{
    local Pickup Key;

    // Process reset keys before other local interactions without replacing their player binds.
    SetFocus();
    class'BTGUI_WheelInteraction'.static.Install(Master, GUIController(ViewportOwner.GUIController));

    myHUD = ViewportOwner.Actor.myHUD;
    if (myHUD != none && myHUD.IsA('HUD_Assault')) {
        // Don't mess with config variables, commented out.
        // HUD_Assault(myHUD).bShow3DArrow = false;
        if (HUD_Assault(myHUD).OBJPointingArrow != none) {
            // Let's render nothing at all
            HUD_Assault(myHUD).OBJPointingArrow.bHidden = true;
            HUD_Assault(myHUD).OBJPointingArrow.SetDrawType(DT_None);
        }
    }

    MRI = mutRep;
    if( MRI.bKeyMap )
    {
        foreach ViewportOwner.Actor.AllActors( class'Pickup', Key )
        {
            if( Key.IsA('LCAKeyPickup') )
                KeyPickupsList[KeyPickupsList.Length] = Key;
        }
    }

    if( MRI.bSoloMap )
    {
        // Hide the existing assault "Objective completed" message, as we have replaced this with our own record message.
        class'Message_Awards'.default.bComplexString = false;
        class'Message_Awards'.default.PosY = -1.0;
    }
}

private function ReplaceVotingMenu()
{
    local GUIController c;
    local BTClient_VRI vri;
    local int menuIndex;

    vri = BTClient_VRI(ViewportOwner.Actor.VoteReplicationInfo);
    if( vri == none || !vri.bMapVote )
        return;

    c = GUIController(ViewportOwner.Actor.Player.GUIController);
    if( c == none )
        return;

    menuIndex = c.FindMenuIndexByName( c.MapVotingMenu );
    if( menuIndex != -1 )
    {
        if( GUIQuestionPage(c.TopPage()) != none )
        {
            c.CloseMenu( true );
        }
        c.RemoveMenuAt( menuIndex, true );
        c.OpenMenu( string(class'BTClient_MapVotingPage') );
    }
}

private function bool DrawLocalGamePanel(Canvas C)
{
    local GUIButton mapButton;
    local int i;
    local bool bHandled;

    bHandled = LocalGamePanel.InternalOnPreDraw(C);
    mapButton = LocalGamePanel.b_MapVote;
    if (mapButton == none) {
        return bHandled;
    }
    for (i = 0; i < LocalGamePanel.Controls.Length; ++i) {
        if (LocalGamePanel.Controls[i] == mapButton) {
            return bHandled;
        }
    }

    mapButton.Caption = "Choose Map";
    mapButton.OnClick = OpenLocalMapMenu;
    LocalGamePanel.AppendComponent(mapButton);
    LocalGamePanel.SetButtonPositions(C);
    return bHandled;
}

private function bool OpenLocalMapMenu(GUIComponent sender)
{
    if (ViewportOwner.Actor.Level.NetMode == NM_Standalone) {
        return LocalGamePanel.Controller.OpenMenu(string(class'BTClient_MapVotingPage'));
    }

    return false;
}

private function ModifyMenu()
{
    local UT2K4PlayerLoginMenu Menu;
    local BTClient_Menu competitorMenu;
    local BTClient_RankingsPanel leaderboardsPanel;
    local BTGUI_LevelSelectionPanel levelsPanel;
    local BTGUI_BriefingTabs briefingPanel;
    local BTGUI_Store storeMenu;
    local GUITabPanel panel, gamePanel;
    local int tabIndex;

    Menu = UT2K4PlayerLoginMenu(GUIController(ViewportOwner.Actor.Player.GUIController).FindPersistentMenuByName( UnrealPlayer(ViewportOwner.Actor).LoginMenuClass ));
    if( Menu != none )
    {
        Menu.BackgroundRStyle = MSTY_None;
        Menu.i_FrameBG.Image = Texture(DynamicLoadObject( "2k4Menus.NewControls.Display99", Class'Texture', True ));
        Menu.c_Main.Controller.RegisterStyle( Class'BTClient_STY_AdvancedButton', True );

        for (tabIndex = Menu.c_Main.TabStack.Length - 1; tabIndex >= 0; --tabIndex) {
            panel = Menu.c_Main.TabStack[tabIndex].MyPanel;
            if (panel != none && (panel.IsA('UT2K4Tab_ServerMOTD')
                || panel.IsA('UT2K4Tab_MidGameRulesCombo')
                || panel.IsA('UT2K4Tab_ServerInfo')
                || panel.IsA('UT2K4Tab_MidGameHelp'))) {
                Menu.c_Main.RemoveTab(, Menu.c_Main.TabStack[tabIndex]);
            }
        }

        gamePanel = Menu.c_Main.FindPanelClass(class'UT2K4Tab_PlayerLoginControls');
        if (ViewportOwner.Actor.Level.NetMode == NM_Standalone) {
            LocalGamePanel = UT2K4Tab_PlayerLoginControls(gamePanel);
            if (LocalGamePanel != none) {
                LocalGamePanel.OnPreDraw = DrawLocalGamePanel;
            }
        }

        levelsPanel = BTGUI_LevelSelectionPanel(Menu.c_Main.AddTab( "Levels", string(Class'BTGUI_LevelSelectionPanel'),, "Browse and enter trial levels" ));
        if( levelsPanel != none )
        {
            levelsPanel.MyButton.StyleName = "AdvancedButton";
            levelsPanel.MyButton.Style = Menu.c_Main.Controller.GetStyle( "AdvancedButton", levelsPanel.FontScale );
        }

        briefingPanel = BTGUI_BriefingTabs(Menu.c_Main.AddTab( "Briefing", string(Class'BTGUI_BriefingTabs'),, "Liandri Trial Briefing" ));
        if( briefingPanel != none )
        {
            briefingPanel.MyButton.StyleName = "AdvancedButton";
            briefingPanel.MyButton.Style = Menu.c_Main.Controller.GetStyle( "AdvancedButton", briefingPanel.FontScale );
        }

        competitorMenu = BTClient_Menu(Menu.c_Main.AddTab( "Competitor", string(Class'BTClient_Menu'),, "Competitor Dossier" ));
        if( competitorMenu != none )
        {
            competitorMenu.MyButton.StyleName = "AdvancedButton";
            competitorMenu.MyButton.Style = Menu.c_Main.Controller.GetStyle( "AdvancedButton", competitorMenu.FontScale );
            competitorMenu.PostInitPanel();
        }

        storeMenu = BTGUI_Store(Menu.c_Main.AddTab( "Liandri Exchange", string(Class'BTGUI_Store'),, "Browse and purchase items from the Liandri Exchange" ));
        if( storeMenu != none )
        {
            storeMenu.MyButton.StyleName = "AdvancedButton";
            storeMenu.MyButton.Style = Menu.c_Main.Controller.GetStyle( "AdvancedButton", storeMenu.FontScale );
            storeMenu.PostInitPanel();
        }

        leaderboardsPanel = BTClient_RankingsPanel(Menu.c_Main.AddTab( "Leaderboards", string(Class'BTClient_RankingsPanel'),, "View player rankings and map records" ));
        if( leaderboardsPanel != none )
        {
            leaderboardsPanel.MyButton.StyleName = "AdvancedButton";
            leaderboardsPanel.MyButton.Style = Menu.c_Main.Controller.GetStyle( "AdvancedButton", leaderboardsPanel.FontScale );
        }

        class'BTGUI_EscapeMenu'.static.Apply(Menu, UT2K4Tab_PlayerLoginControls(gamePanel));
        bMenuModified = true;
    }
}

event NotifyLevelChange()
{
    local int i;

    NextVotingMenuCheck = 0.0;
    InputProfilePendingCount = 0;
    bInputProfileFrameStarted = false;
    if (MRI != none && MRI.CR != none && !MRI.CR.bDeleteMe) {
        MRI.CR.ClearTimingReferences();
    }
    if (SpeedMeter != none) {
        SpeedMeter.Clear();
    }
    if (Master != none) {
        Master.RemoveInteraction(self);
    }
    bOpenedArrivalBriefing = false;
    NextArrivalBriefingAttempt = 0.0;
    LocalGamePanel = none;
    MRI = none;
    myHUD = none;
    BTConfig = none;
    SpectatedClient = none;
    ActiveLevel = none;
    LocalPlayingLevel = none;
    ElapsedTimerLevel = none;
    ElapsedTimerClient = none;
    CountdownTickLevel = none;
    CountdownTickClient = none;
    CountdownSoundLevel = none;
    HUDRecordFlashLevel = none;
    HUDRecordFlashBaselineAt = 0.0;
    bHUDRecordFlashBaselineInitialized = false;
    ResetHUDRecordFlashTracking();
    for (i = 0; i < HUDRecordFlags.Length; ++i) {
        HUDRecordFlags[i].Flag = none;
    }
    HUDRecordFlags.Length = 0;
    LevelEntryNoticeUntil = 0.0;
    LevelPodNoticeRevealAt = 0.0;
    bLevelPodNoticePending = false;
    NextUseKeyLookup = 0.0;
    LevelUseKey = "";
    for (i = 0; i < KeyPickupsList.Length; ++i) {
        KeyPickupsList[i] = none;
    }
    KeyPickupsList.Length = 0;
    SpeedMeter = none;

    // Restore the objective completed message!
    class'Message_Awards'.default.bComplexString = true;
    class'Message_Awards'.default.PosY = 0.242;
    Master = none;
    ViewportOwner = none;
    super.NotifyLevelChange();
}

final function Color GetFadingColor( color FadingColor )
{
    if( BTConfig.bFadeTextColors )
        return MRI.GetFadingColor( FadingColor );

    return FadingColor;
}

exec function ShowZoneActors( optional bool bshowAll, optional bool bdynamicOnly, optional name tag, optional byte rm )
{
    BTConfig.bShowZoneActors = !BTConfig.bShowZoneActors || bshowAll;
    SendConsoleMessage( "ShowZoneActors:"$BTConfig.bShowZoneActors );
    BTConfig.SaveConfig();

    bRenderAll = bshowAll;
    bRenderOnlyDynamic = bdynamicOnly;
    RenderTag = tag;
    RenderMode = rm;
}

exec function ShowCollision()
{
    ToggleShowFlag( 31 );
}

exec function ToggleShowFlag( byte bit )
{
    local int flag;

    if( ViewPortOwner.Actor.Level.NetMode != NM_StandAlone )
        return;

    flag = 0x1 << bit;
    if( (ViewPortOwner.Actor.ShowFlags & flag) == flag )
    {
        ViewPortOwner.Actor.ShowFlags = ViewPortOwner.Actor.ShowFlags & (~flag);
    }
    else ViewPortOwner.Actor.ShowFlags = ViewPortOwner.Actor.ShowFlags | flag;
}

exec function ToggleMisc1( byte bit )
{
    local int flag;

    if( ViewPortOwner.Actor.Level.NetMode != NM_StandAlone )
        return;

    flag = 0x1 << bit;
    if( (ViewPortOwner.Actor.Misc1 & flag) == flag )
    {
        ViewPortOwner.Actor.Misc1 = ViewPortOwner.Actor.Misc1 & (~flag);
    }
    else ViewPortOwner.Actor.Misc1 = ViewPortOwner.Actor.Misc1 | flag;
}

exec function ToggleMisc2( byte bit )
{
    local int flag;

    if( ViewPortOwner.Actor.Level.NetMode != NM_StandAlone )
        return;

    flag = 0x1 << bit;
    if( (ViewPortOwner.Actor.Misc2 & flag) == flag )
    {
        ViewPortOwner.Actor.Misc2 = ViewPortOwner.Actor.Misc2 & (~flag);
    }
    else ViewPortOwner.Actor.Misc2 = ViewPortOwner.Actor.Misc2 | flag;
}

private function RenderZoneActors( Canvas C, PlayerController player )
{
    local Actor A;
    local Teleporter NextTP;
    local vector Scre, Scre2;
    local string S;
    local float Dist, XL, YL;
    local bool bWireframed;
    local byte oldRendMap;

    if( Pawn(player.ViewTarget) == none )
        return;

    if( bRenderAll )
    {
        if( RenderMode == 1 )
        {
            bWireframed = true;
        }
        else
        {
            oldRendMap = player.RendMap;
            player.RendMap = RenderMode;
        }

        C.SetPos( 0, 0 );
        if( bRenderOnlyDynamic )
        {
            foreach player.DynamicActors( class'Actor', A, RenderTag )
            {
                C.DrawActor( A, bWireframed );
            }
        }
        else
        {
            foreach player.AllActors( class'Actor', A, RenderTag )
            {
                C.DrawActor( A, bWireframed );
            }
        }

        if( !bWireframed )
        {
            player.RendMap = oldRendMap;
        }
        return;
    }

    foreach player.Region.Zone.ZoneActors( Class'Actor', A )
    {
        if( Mover(A) != None )
        {
            if( ViewportOwner.Actor.LineOfSightTo( A ) )
            {
                C.SetPos( 0, 0 );
                C.DrawActor( A, True );
            }
            continue;
        }
        else if( BlockingVolume(A) != None || PhysicsVolume(A) != None )
        {
            if( ViewportOwner.Actor.LineOfSightTo( A ) )
            {
                C.SetPos( 0, 0 );
                C.DrawActor( A, True );
            }
            continue;
        }
        else if( StaticMeshActor(A) != None && (!A.bBlockNonZeroExtentTraces || !A.bCollideActors) )
        {
            if( ViewportOwner.Actor.LineOfSightTo( A ) )
            {
                C.SetPos( 0, 0 );
                C.DrawActor( A, True );
            }
            continue;
        }
        else if( Teleporter(A) != None )
        {
            if( ViewportOwner.Actor.LineOfSightTo( A ) )
            {
                C.SetPos( 0, 0 );
                C.DrawActor( A, True );

                Scre = C.WorldToScreen( A.Location );
                if( Teleporter(A).URL != "" )
                {
                    S = Teleporter(A).URL;
                    foreach player.AllActors( Class'Teleporter', NextTP )
                    {
                        if( string( NextTP.Tag ) == S )
                        {
                            Dist = VSize( NextTP.Location - A.Location );
                            if( Dist <= 1000 )
                            {
                                Scre2 = C.WorldToScreen( NextTP.Location );
                                Class'HUD'.Static.StaticDrawCanvasLine( C, Scre.X, Scre.Y, Scre2.X, Scre2.Y, myHUD.BlueColor );

                                C.TextSize( "End", XL, YL );
                                C.SetPos( Scre2.X - (XL*0.5), Scre2.Y - (YL*1.2) );
                                C.SetDrawColor( 0, 255, 0, 255 );
                                C.DrawText( S, True );
                            }
                        }
                    }

                    if( NextTP == None )
                        continue;

                    C.SetDrawColor( 0, 255, 0, 255 );
                    C.TextSize( "Start", XL, YL );
                    C.SetPos( Scre.X - (XL*0.5), Scre.Y - (YL*1.2) );
                    C.DrawText( S, True );
                }
            }
            continue;
        }
        else if( GameObjective(A) != None )
        {
            if( ViewportOwner.Actor.LineOfSightTo( A ) )
            {
                C.SetPos( 0, 0 );
                C.DrawActor( A, True );
            }
            continue;
        }
    }
}

// As of LCA v3 ClientBTimes will no longer render keys, LCA v3 will now render the keys.
private function RenderKeys( Canvas C, PlayerController player )
{
    local int i, j;
    local string KeyName;
    local Inventory Inv;
    local bool bHasThisKey;
    local vector CamPos;
    local rotator CamRot;
    local vector X, Y, Z;
    local float Dist;
    local vector Dir;

    j = KeyPickupsList.Length;
    if( j > 0 )
    {
        for( i = 0; i < j; ++ i )
        {
            if( KeyPickupsList[i] == None )
                continue;

            KeyName = "";
            KeyName = KeyPickupsList[i].GetPropertyText( "KeyName" );
            bHasThisKey = False;
            // Check if already have!
            if( player.Pawn != None )
            {
                for( Inv = player.Pawn.Inventory; Inv != None; Inv = Inv.Inventory )
                {
                    if( Inv.IsA('LCAKeyInventory') && KeyName == Inv.GetPropertyText( "KeyName" ) )
                    {
                        bHasThisKey = True;
                        break;
                    }
                }
            }

            if( bHasThisKey )
                continue;

            C.GetCameraLocation( CamPos, CamRot );
            GetAxes( player.ViewTarget.Rotation, X, Y, Z );
            Dir = KeyPickupsList[i].Location - CamPos;
            Dist = VSize( Dir );
            Dir /= Dist;
            if( (Dir Dot X) > 0.6 && Dist < 3000 )  // only render if this location is not outside the player view.
            {
                C.Style = player.ERenderStyle.STY_Alpha;
                C.DrawColor = Class'HUD'.Default.GoldColor;
                class'HUD_Assault'.static.Draw_2DCollisionBox( C, KeyPickupsList[i], C.WorldToScreen( KeyPickupsList[i].Location ), KeyName, KeyPickupsList[i].DrawScale, True );
                continue;
            }
        }
    }
}

const MaxLevelInfoDistance = 128.0;
const LevelEntryNoticeDuration = 1.6;
const LevelEntryNoticeFadeIn = 0.15;
const LevelEntryNoticeFadeOut = 0.35;
const LevelPodNoticeDelay = 0.65;
const LevelPodNoticeFadeIn = 0.2;

private function RenderLevelNotice(
    Canvas C,
    float scale,
    string title,
    string detail,
    float opacity,
    optional string keyLabel,
    optional string alternate,
    optional bool bCheckpointNotice,
    optional bool bMapCheckpointNotice)
{
    local float X, Y, W, H, titleWidth, titleHeight, detailWidth, detailHeight, keyWidth, textWidth;
    local float alternateWidth, alternateHeight, keyHeight;
    local float oldX, oldY, oldYL;
    local Font oldFont, titleFont, detailFont, keyFont;
    local Color oldColor, bracketColor;
    local byte oldStyle;
    local bool bOldCenter;

    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    oldFont = C.Font;
    oldColor = C.DrawColor;
    oldStyle = C.Style;
    bOldCenter = C.bCenter;
    C.bCenter = false;

    textWidth = FMin(520.0*scale, C.ClipX*0.80) - 28.0*scale;
    titleFont = class'BTClient_Resources'.static.GetScaledHUDTextFont(C, class'UT2MidGameFont'.static.GetMidGameFont(C.SizeX), scale);
    detailFont = class'BTClient_Resources'.static.GetScaledHUDTextFont(C, C.SmallFont, scale);
    keyFont = GetScreenFont(C, scale);
    bracketColor = C.MakeColor(40, 137, 185, 255);
    if (bCheckpointNotice) {
        bracketColor = class'BTClient_Resources'.default.CheckpointDiscColor;
        if (bMapCheckpointNotice) {
            bracketColor = class'BTClient_Resources'.default.MapCheckpointDiscColor;
        }
    }
    C.Font = titleFont;
    title = class'BTStaticUtils'.static.FitMessageText(C, title, textWidth);
    C.TextSize(title, titleWidth, titleHeight);

    C.Font = keyFont;
    if (keyLabel != "") {
        keyLabel = class'BTStaticUtils'.static.FitMessageText(C, keyLabel, textWidth*0.38);
        C.TextSize(keyLabel, keyWidth, keyHeight);
        keyWidth += 24.0*scale;
        C.Font = titleFont;
        title = class'BTStaticUtils'.static.FitMessageText(C, title, textWidth - keyWidth);
        C.TextSize(title, titleWidth, titleHeight);
        titleHeight = FMax(titleHeight, keyHeight);
    }
    C.Font = detailFont;
    detail = class'BTStaticUtils'.static.FitMessageText(C, detail, textWidth);
    C.TextSize(detail, detailWidth, detailHeight);
    if (alternate != "") {
        alternate = class'BTStaticUtils'.static.FitMessageText(C, alternate, textWidth);
        C.TextSize(alternate, alternateWidth, alternateHeight);
        alternateHeight += 4.0*scale;
    }

    W = FMax(alternateWidth, FMax(titleWidth + keyWidth, detailWidth)) + 28.0*scale;
    H = titleHeight + detailHeight + alternateHeight + 24.0*scale;
    X = (C.ClipX - W)*0.5;
    Y = C.ClipY*0.60 - H*0.5;
    C.Style = 5;
    DrawMarkerPanel(C, X, Y, W, H, opacity, bracketColor);

    C.Font = titleFont;
    C.DrawColor = #0xF1F6FCFF;
    C.DrawColor.A = byte(255.0*opacity);
    C.SetPos(X + 14.0*scale, Y + 8.0*scale);
    C.DrawTextClipped(title);
    C.Font = keyFont;
    if (keyLabel != "") {
        DrawBracketedKeyHint(C, keyLabel, X + W - keyWidth + 2.0*scale, Y + 8.0*scale, scale, opacity);
    }
    C.Font = detailFont;
    C.DrawColor = #0xBBD2E4FF;
    C.DrawColor.A = byte(255.0*opacity);
    C.SetPos(X + 14.0*scale, Y + titleHeight + 13.0*scale);
    C.DrawTextClipped(detail);
    if (alternate != "") {
        C.SetPos(X + 14.0*scale, Y + titleHeight + detailHeight + 17.0*scale);
        C.DrawTextClipped(alternate);
    }

    C.CurX = oldX;
    C.CurY = oldY;
    C.CurYL = oldYL;
    C.Font = oldFont;
    C.DrawColor = oldColor;
    C.Style = oldStyle;
    C.bCenter = bOldCenter;
}

private function DrawMarkerPanel(Canvas C, float X, float Y, float W, float H, float opacity, Color bracketColor)
{
    local float oldX, oldY, oldYL;
    local byte oldStyle;
    local Color oldColor;

    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    oldStyle = C.Style;
    oldColor = C.DrawColor;

    C.Style = 5;
    C.DrawColor = #0x071A2AF4;
    C.DrawColor.A = byte(244.0*opacity);
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'ButtonFade', W, H, 0, 0, 512, 64);
    DrawFrameCornerBrackets(C, X, Y, W, H, bracketColor, opacity);

    C.CurX = oldX;
    C.CurY = oldY;
    C.CurYL = oldYL;
    C.Style = oldStyle;
    C.DrawColor = oldColor;
}

private function DrawFrameCornerBrackets(Canvas C, float X, float Y, float W, float H, Color bracketColor, float opacity)
{
    local float cornerSize, thickness, outset, outerWidth, outerHeight;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local Color oldColor;

    cornerSize = FClamp(W*0.02, 18.0, 30.0);
    thickness = 2.0;
    outset = thickness;
    outerWidth = W + 2.0*outset;
    outerHeight = H + 2.0*outset;
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldStyle = C.Style;
    oldColor = C.DrawColor;

    C.SetOrigin(X - outset, Y - outset);
    C.SetClip(outerWidth, outerHeight);
    C.Style = 5;
    C.DrawColor = bracketColor;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(0.0, 0.0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', cornerSize, thickness, 0, 0, 1, 1);
    C.SetPos(0.0, 0.0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', thickness, cornerSize, 0, 0, 1, 1);
    C.SetPos(outerWidth - cornerSize, outerHeight - thickness);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', cornerSize, thickness, 0, 0, 1, 1);
    C.SetPos(outerWidth - thickness, outerHeight - cornerSize);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', thickness, cornerSize, 0, 0, 1, 1);

    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldColor;
}

private function DrawBracketedKeyHint(Canvas C, string label, float X, float Y, float scale, float opacity)
{
    local string leftBracket, word, rightBracket;
    local float leftWidth, wordWidth, rightWidth, leftHeight, wordHeight, rightHeight, textHeight, tileWidth;
    local float oldX, oldY, oldYL;
    local byte oldStyle;
    local Color oldColor;

    if (Len(label) >= 2 && Left(label, 1) == "[" && Right(label, 1) == "]") {
        leftBracket = Left(label, 1);
        word = Mid(label, 1, Len(label) - 2);
        rightBracket = Right(label, 1);
    } else {
        word = label;
    }

    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    C.TextSize(leftBracket, leftWidth, leftHeight);
    C.TextSize(word, wordWidth, wordHeight);
    C.TextSize(rightBracket, rightWidth, rightHeight);
    textHeight = FMax(leftHeight, FMax(wordHeight, rightHeight));
    tileWidth = leftWidth + wordWidth + rightWidth + 16.0*scale;

    C.Style = 5;
    C.DrawColor = C.MakeColor(29, 70, 95, byte(255.0*opacity));
    C.SetPos(X - 8.0*scale, Y - 2.0*scale);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', tileWidth, textHeight + 4.0*scale, 0, 0, 1, 1);

    C.DrawColor = C.MakeColor(241, 246, 252, byte(255.0*opacity));
    C.SetPos(X, Y);
    C.DrawTextClipped(leftBracket);
    C.DrawColor = C.MakeColor(232, 181, 72, byte(255.0*opacity));
    C.SetPos(X + leftWidth, Y);
    C.DrawTextClipped(word);
    C.DrawColor = C.MakeColor(241, 246, 252, byte(255.0*opacity));
    C.SetPos(X + leftWidth + wordWidth, Y);
    C.DrawTextClipped(rightBracket);

    C.CurX = oldX;
    C.CurY = oldY;
    C.CurYL = oldYL;
    C.Style = oldStyle;
    C.DrawColor = oldColor;
}

private function float GetWorldMarkerOpacity(float viewerDistance, float cameraDistance)
{
    return FMin(FClamp((viewerDistance - 24.0)/104.0, 0.0, 1.0),
        FClamp((1536.0 - cameraDistance)/768.0, 0.0, 1.0));
}

private function RenderLevelMarker(
    Canvas C,
    vector screen,
    string title,
    float opacity,
    float scale,
    optional string useHint)
{
    local float X, Y, W, H, textWidth, textHeight, iconSize, oldX, oldY, oldYL, hintWidth, unused;
    local byte oldStyle;
    local Font oldFont;
    local Color oldColor;
    local bool bOldCenter;

    if (screen.X < 8.0 || screen.X > C.ClipX - 8.0 || screen.Y > C.ClipY - 4.0) {
        return;
    }

    oldFont = C.Font;
    C.Font = GetScreenFont(C, scale);
    if (useHint != "") {
        C.TextSize(useHint, hintWidth, unused);
        hintWidth += 24.0*scale;
    }
    title = class'BTStaticUtils'.static.FitMessageText(C, title, FMin(264.0*scale, C.ClipX*0.4) - 36.0*scale - hintWidth);
    if (title == "") {
        C.Font = oldFont;
        return;
    }

    C.TextSize(title, textWidth, textHeight);
    iconSize = FMax(14.0*scale, textHeight);
    W = 22.0*scale + iconSize + textWidth + hintWidth;
    H = iconSize + 10.0*scale;
    X = FClamp(screen.X - W*0.5, 6.0, C.ClipX - W - 6.0);
    Y = screen.Y - H - 12.0*scale;
    if (Y < 6.0) {
        C.Font = oldFont;
        return;
    }

    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    bOldCenter = C.bCenter;
    C.bCenter = false;
    C.Style = 5;

    DrawMarkerPanel(C, X, Y, W, H, opacity, C.MakeColor(40, 137, 185, 255));

    C.DrawColor = C.MakeColor(232, 181, 72, byte(255.0*opacity));
    C.SetPos(screen.X - scale, Y + H);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 2.0*scale, 10.0*scale, 0, 0, 1, 1);
    C.SetPos(screen.X - 2.0*scale, screen.Y - 2.0*scale);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 4.0*scale, 4.0*scale, 0, 0, 1, 1);

    C.DrawColor = class'HUD'.default.WhiteColor;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(X + 8.0*scale, Y + 5.0*scale);
    C.DrawTileClipped(Texture'AchievementCategoryMapChallenges', iconSize, iconSize, 0, 0, 64, 64);
    C.DrawColor = #0xF1F6FCFF;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(X + 14.0*scale + iconSize, Y + (H - textHeight)*0.5);
    C.DrawTextClipped(title);
    if (useHint != "") {
        DrawBracketedKeyHint(C, useHint, X + W - hintWidth + 8.0*scale,
            Y + (H - textHeight)*0.5, scale, opacity);
    }

    C.CurX = oldX;
    C.CurY = oldY;
    C.CurYL = oldYL;
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    C.Font = oldFont;
    C.bCenter = bOldCenter;
}

private function RenderLevelActors(Canvas C, PlayerController player, float scale)
{
    local BTClient_LevelReplication level;
    local BTCheckpointReplicationInfo checkpointInfo;

    local vector CamPos, viewDirection, screen;
    local rotator CamRot;
    local float dist, nearestDistance, now, remaining, opacity;
    local vector Dir, hitLocation, hitNormal;
    local string levelTitle, detail, useHint;
    local bool bShowLocalHints, bShowCheckpointMarker, bHasLevelTeleporter;

    bShowLocalHints = player.Pawn != none && player.Pawn.Health > 0
        && MRI.CR != none && SpectatedClient == MRI.CR && !player.PlayerReplicationInfo.bOnlySpectator;
    checkpointInfo = none;
    if (SpectatedClient != none) {
        checkpointInfo = SpectatedClient.CPRI;
    }
    bShowCheckpointMarker = Pawn(player.ViewTarget) != none && checkpointInfo != none
        && checkpointInfo.bCheckpointHasLocation;
    nearestDistance = MaxLevelInfoDistance;

    C.GetCameraLocation( CamPos, CamRot );
    viewDirection = vector(CamRot);

    for (level = MRI.BaseLevel; level != none; level = level.nextLevel) {
        if (level.MyTeleporter == none) {
            continue;
        }
        bHasLevelTeleporter = true;

        // Only render the active level if the player has an active level.
        // a bit lazy here as not to repeat code :D
        if (ActiveLevel != none && level != ActiveLevel)
        {
            continue;
        }

        if (bShowCheckpointMarker
            && VSize(level.MyTeleporter.Location - checkpointInfo.CheckpointLocation) <= 64.0) {
            continue;
        }

        Dir = level.MyTeleporter.Location - CamPos;
        Dist = VSize( Dir );

        if (bShowLocalHints) {
            nearestDistance = FMin(nearestDistance, VSize(level.MyTeleporter.Location - player.Pawn.Location));
        }

        opacity = GetWorldMarkerOpacity(VSize(level.MyTeleporter.Location - player.ViewTarget.Location), Dist);
        if (Dist <= 0.0 || opacity <= 0.0) {
            continue;
        }
        Dir /= Dist;
        if ((Dir Dot viewDirection) <= 0.6) {
            continue;
        }

        screen = C.WorldToScreen(level.MyTeleporter.Location);
        levelTitle = class'BTStaticUtils'.static.FormatTrialLevelTitle(level.GetLevelName());
        if (bShowLocalHints && VSize(level.MyTeleporter.Location - player.Pawn.Location) < MaxLevelInfoDistance) {
            UpdateLevelUseKey(player, player.Level.TimeSeconds);
            RenderLevelMarker(C, screen, levelTitle, opacity, scale, LevelUseKey);
        } else {
            RenderLevelMarker(C, screen, levelTitle, opacity, scale);
        }
    }

    if (bShowCheckpointMarker) {
        Dir = checkpointInfo.CheckpointLocation - CamPos;
        Dist = VSize(Dir);
        if (Dist > 0.0 && Dist < 1536.0) {
            opacity = GetWorldMarkerOpacity(VSize(checkpointInfo.CheckpointLocation - player.ViewTarget.Location), Dist);
            Dir /= Dist;
            if (opacity > 0.0 && (Dir Dot viewDirection) > 0.6
                && player.Trace(hitLocation, hitNormal, checkpointInfo.CheckpointLocation, CamPos, false) == none) {
                screen = C.WorldToScreen(checkpointInfo.CheckpointLocation);
                useHint = "";
                if (bShowLocalHints) {
                    UpdateLevelUseKey(player, player.Level.TimeSeconds);
                    if (LevelUseKey != "" && (MRI.CR.IsAtCheckpointResumeSpawn(player.Pawn)
                        || (checkpointInfo.bCheckpointHistoryEnabled
                            && VSize(checkpointInfo.CheckpointLocation - player.Pawn.Location) < MaxLevelInfoDistance))) {
                        useHint = LevelUseKey;
                    }
                }
                RenderCheckpointMarker(C, screen, checkpointInfo, opacity, scale, useHint);
            }
        }
    }

    if (!bShowLocalHints) {
        bLevelPodNoticePending = false;
        return;
    }

    now = player.Level.TimeSeconds;
    if (LocalPlayingLevel != none) {
        levelTitle = class'BTStaticUtils'.static.FormatTrialLevelTitle(LocalPlayingLevel.GetLevelName());
        remaining = LevelEntryNoticeUntil - now;
        if (remaining > 0.0 && levelTitle != "") {
            bLevelPodNoticePending = false;
            opacity = FClamp(FMin((LevelEntryNoticeDuration - remaining)/LevelEntryNoticeFadeIn,
                remaining/LevelEntryNoticeFadeOut), 0.0, 1.0);
            RenderLevelNotice(C, scale, "Now playing", levelTitle, opacity);
            return;
        }
    }

    if (ActiveLevel == none && MRI.MapLevel == none && MRI.BaseLevel != none) {
        bLevelPodNoticePending = false;
        if (GUIController(player.Player.GUIController).ActivePage == none
            && !player.IsInState('GameEnded') && !player.IsInState('RoundEnded')) {
            UpdateLevelUseKey(player, now);
            detail = "Press Esc and choose Levels";
            if (bHasLevelTeleporter) {
                detail = "Walk to a teleporter or use Esc > Levels";
            }
            if (LevelUseKey != "") {
                RenderLevelNotice(C, scale, "Choose a level", "Open Levels at spawn", 1.0, LevelUseKey, detail);
            } else {
                RenderLevelNotice(C, scale, "Choose a level", detail, 1.0);
            }
        }
        return;
    }

    if (MRI.CR.IsAtCheckpointResumeSpawn(player.Pawn)) {
        UpdateLevelUseKey(player, now);
        if (LevelUseKey != "") {
            bLevelPodNoticePending = false;
            RenderLevelNotice(C, scale, "Saved checkpoint", "Open checkpoint menu", 1.0,
                LevelUseKey, "", true, checkpointInfo != none && checkpointInfo.bMapCheckpoint);
            return;
        }
    }

    if (nearestDistance >= MaxLevelInfoDistance) {
        bLevelPodNoticePending = false;
        return;
    }
    UpdateLevelUseKey(player, now);

    if (ActiveLevel != none) {
        levelTitle = class'BTStaticUtils'.static.FormatTrialLevelTitle(ActiveLevel.GetLevelName());
        detail = "Switch levels or return to the hub";
        if (levelTitle != "") {
            levelTitle = "Playing:" @ levelTitle;
        } else {
            levelTitle = "Trial in progress";
        }
    } else {
        levelTitle = "Choose a level";
        detail = "Open Level Selection";
    }
    if (LevelUseKey == "") {
        detail = "Open Levels from the Escape menu";
    }
    opacity = 1.0 - nearestDistance/MaxLevelInfoDistance;
    if (ActiveLevel != none) {
        if (!bLevelPodNoticePending) {
            bLevelPodNoticePending = true;
            LevelPodNoticeRevealAt = now + LevelPodNoticeDelay;
        }
        if (now < LevelPodNoticeRevealAt) {
            return;
        }
        opacity = FMin(opacity, FClamp((now - LevelPodNoticeRevealAt)/LevelPodNoticeFadeIn, 0.0, 1.0));
    } else {
        bLevelPodNoticePending = false;
    }
    RenderLevelNotice(C, scale, levelTitle, detail, opacity, LevelUseKey);
}

private function RenderCheckpointMarker(
    Canvas C,
    vector screen,
    BTCheckpointReplicationInfo checkpointInfo,
    float opacity,
    float scale,
    string useKey)
{
    local string title, statusText, deleteHint, useHint, countText;
    local float X, Y, W, H, textWidth, textHeight, statusWidth, statusHeight;
    local float deleteWidth, deleteHeight, useWidth, useHeight, contentX, contentWidth;
    local float iconSize, discSize, leaderHeight, countWidth, countHeight, textY, oldX, oldY, oldYL;
    local float titleMaxWidth, statusMaxWidth, titleRowWidth;
    local byte oldStyle;
    local Font oldFont, titleFont, hintFont;
    local Color oldColor, discColor;
    local bool bOldCenter;

    if (checkpointInfo == none || screen.X < 8.0 || screen.X > C.ClipX - 8.0 || screen.Y > C.ClipY - 4.0) {
        return;
    }

    title = "Checkpoint";
    if (checkpointInfo.bCheckpointPractice) {
        title = "Practice";
    }
    if (checkpointInfo.CheckpointNumber > 0) {
        title @= "#" $ checkpointInfo.CheckpointNumber;
    }
    statusText = "Checkpoint active";
    if (checkpointInfo.bCheckpointPractice) {
        statusText = "No records or triggers";
        if (checkpointInfo.bCheckpointWillRespawn) {
            statusText = "Respawn here";
        }
    } else if (checkpointInfo.CheckpointLivesRemaining == 0) {
        statusText = "Checkpoint depleted";
    } else if (checkpointInfo.bCheckpointWillRespawn) {
        statusText = "Respawn here on elimination";
    }
    if (SpectatedClient == MRI.CR) {
        deleteHint = "[Delete]";
    }
    if (useKey != "") {
        useHint = useKey;
    }
    if (useHint != "") {
        deleteHint = "";
    }
    if (checkpointInfo.bCheckpointHasLocation || checkpointInfo.bCheckpointPractice
        || checkpointInfo.CheckpointNumber > 0 || checkpointInfo.CheckpointUses > 0) {
        if (checkpointInfo.CheckpointLivesRemaining >= 0) {
            countText = string(checkpointInfo.CheckpointLivesRemaining);
        } else {
            countText = string(checkpointInfo.CheckpointUses);
        }
    }

    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    oldFont = C.Font;
    bOldCenter = C.bCenter;

    W = FMin(320.0*scale, C.ClipX*0.48);
    discSize = 20.0*scale;

    hintFont = class'BTClient_Resources'.static.GetScaledHUDTextFont(C, C.SmallFont, scale);
    titleFont = GetScreenFont(C, scale);
    C.Font = titleFont;
    C.TextSize(title, textWidth, textHeight);
    iconSize = FMax(16.0*scale, textHeight);
    contentX = 14.0*scale + iconSize;
    contentWidth = W - contentX - 12.0*scale;

    C.Font = titleFont;
    deleteHint = class'BTStaticUtils'.static.FitMessageText(C, deleteHint, contentWidth*0.42);
    C.TextSize(deleteHint, deleteWidth, deleteHeight);
    useHint = class'BTStaticUtils'.static.FitMessageText(C, useHint, contentWidth*0.42);
    C.TextSize(useHint, useWidth, useHeight);

    C.Font = titleFont;
    titleMaxWidth = contentWidth;
    if (useWidth > 0.0) {
        titleMaxWidth -= useWidth + 26.0*scale;
    } else if (deleteWidth > 0.0) {
        titleMaxWidth -= deleteWidth + 26.0*scale;
    }
    title = class'BTStaticUtils'.static.FitMessageText(C, title, titleMaxWidth);
    C.TextSize(title, textWidth, textHeight);
    iconSize = FMax(16.0*scale, textHeight);

    C.Font = hintFont;
    statusMaxWidth = contentWidth;
    statusText = class'BTStaticUtils'.static.FitMessageText(C, statusText, statusMaxWidth);
    C.TextSize(statusText, statusWidth, statusHeight);
    titleRowWidth = textWidth;
    if (useWidth > 0.0) {
        titleRowWidth += useWidth + 24.0*scale;
    } else if (deleteWidth > 0.0) {
        titleRowWidth += deleteWidth + 24.0*scale;
    }
    W = FMin(W, contentX + FMax(titleRowWidth, statusWidth) + 12.0*scale);
    H = FMax(40.0*scale, textHeight + statusHeight + 15.0*scale);
    X = FClamp(screen.X - W*0.5, 6.0, C.ClipX - W - 6.0);
    Y = screen.Y - H - 6.0*scale - discSize;
    if (Y < 6.0) {
        C.CurX = oldX;
        C.CurY = oldY;
        C.CurYL = oldYL;
        C.Style = oldStyle;
        C.DrawColor = oldColor;
        C.Font = oldFont;
        C.bCenter = bOldCenter;
        return;
    }

    textY = Y + (H - textHeight - statusHeight - 5.0*scale)*0.5;
    C.bCenter = false;
    C.Style = 5;
    discColor = class'BTClient_Resources'.default.CheckpointDiscColor;
    if (checkpointInfo.bMapCheckpoint) {
        discColor = class'BTClient_Resources'.default.MapCheckpointDiscColor;
    }
    DrawMarkerPanel(C, X, Y, W, H, opacity, discColor);

    leaderHeight = FMax(0.0, screen.Y - discSize*0.5 - (Y + H));
    C.DrawColor = C.MakeColor(232, 181, 72, byte(255.0*opacity));
    if (checkpointInfo.bMapCheckpoint) {
        C.DrawColor = discColor;
        C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    }
    C.SetPos(screen.X - scale, Y + H);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 2.0*scale, leaderHeight, 0, 0, 1, 1);

    C.DrawColor = discColor;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(screen.X - discSize*0.5, screen.Y - discSize*0.5);
    C.DrawTile(Texture'CheckpointDiscIcon', discSize, discSize, 0, 0, 64, 64);
    if (countText != "") {
        C.Font = hintFont;
        C.TextSize(countText, countWidth, countHeight);
        C.DrawColor = class'Canvas'.static.MakeColor(6, 21, 37, 255);
        C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
        C.SetPos(screen.X - countWidth*0.5 + scale, screen.Y - countHeight*0.5 + scale);
        C.DrawTextClipped(countText);
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
        C.SetPos(screen.X - countWidth*0.5, screen.Y - countHeight*0.5);
        C.DrawTextClipped(countText);
    }

    C.Font = titleFont;
    C.DrawColor = class'HUD'.default.WhiteColor;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(X + 8.0*scale, Y + (H - iconSize)*0.5);
    C.DrawTile(Texture'AchievementCategoryMapChallenges', iconSize, iconSize, 0, 0, 64, 64);
    C.DrawColor = #0xF1F6FCFF;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(X + contentX, textY);
    C.DrawTextClipped(title);

    C.Font = titleFont;
    if (deleteHint != "") {
        DrawBracketedKeyHint(C, deleteHint, X + contentX + textWidth + 16.0*scale,
            textY + (textHeight - deleteHeight)*0.5, scale, opacity);
    }
    C.Font = hintFont;
    C.DrawColor = #0xBBD2E4FF;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(X + contentX, textY + textHeight + 5.0*scale);
    C.DrawTextClipped(statusText);
    if (useHint != "") {
        C.Font = titleFont;
        DrawBracketedKeyHint(C, useHint, X + contentX + textWidth + 16.0*scale,
            textY + (textHeight - useHeight)*0.5, scale, opacity);
    }

    C.CurX = oldX;
    C.CurY = oldY;
    C.CurYL = oldYL;
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    C.Font = oldFont;
    C.bCenter = bOldCenter;
}

private function UpdateLevelUseKey(PlayerController player, float now)
{
    if (now >= NextUseKeyLookup) {
        LevelUseKey = Eval(player.ConsoleCommand("BINDINGTOKEY Use") != "", "[Use]", "");
        NextUseKeyLookup = now + 1.0;
    }
}

final static function int GetFontSize(Canvas C)
{
    return class'BTClient_Resources'.static.GetScreenFontIndex(C);
}

final static function Font GetScreenFont(Canvas C, optional float hudScale)
{
    return class'BTClient_Resources'.static.GetHUDTextFont(GetFontSize(C), hudScale);
}

private function RenderPathTimers(Canvas C, PlayerController player, float scale)
{
    local BTClient_GhostMarker Marking;
    local vector Scr, ArrowBounds;
    local float XL, YL, yPadding;
    local float T, YT, lastRenderTimePct, lastRenderTimeDelta;
    local string S;
    local vector Dir, X, Y, Z, CamPos, mX, mY;
    local rotator CamRot;
    local float Dist, markDir;
    local float recordElapsed;

    const MAX_MARKING_DIST = 2048f;
    const MAX_MARKING_TIMER_DIST = 1024f;
    const MAX_MARKING_NEAR_DIST = 256f;
    const MAX_MARKING_CHECK_DIST = 128f;

    recordElapsed = GetElapsedRecordTime();
    C.GetCameraLocation(CamPos, CamRot);
    GetAxes(CamRot, X, Y, Z);

    C.Style = 5;
    foreach player.DynamicActors(class'BTClient_GhostMarker', Marking) {
        Dir = Marking.Location - CamPos;
        Dist = VSize( Dir );
        if (Dist > MAX_MARKING_DIST) {
            continue;
        }

        markDir = (vector(Marking.Rotation) dot X);
        if (markDir < 0.0) {
            continue;
        }

        lastRenderTimeDelta = player.Level.TimeSeconds - Marking.LastRenderTimeX;

        Dir /= Dist;
        // only render if this location is not outside the player view.
        if ((Dir dot X) > 0.6) {
            const TIMER_SPACING = 64.0;
            // Allow some spacing for an overlap
            if (Dist > MAX_MARKING_TIMER_DIST - TIMER_SPACING) {
                Scr = C.WorldToScreen(Marking.Location);
                C.DrawColor = class'Canvas'.static.MakeColor(155, 216, 235, 255);
                C.DrawColor.A = 255f*(1f - Dist/MAX_MARKING_DIST);
                C.SetPos(Scr.X - 2.0*scale, Scr.Y - 2.0*scale);
                C.DrawTileClipped(Texture'Engine.WhiteTexture', 4.0*scale, 4.0*scale, 0, 0, 1, 1);

                continue;
            }

            T = Marking.MarkerRecordTime;
            YT = T - recordElapsed;
            if (YT >= 0f) {
                S = "-"$FormatTimeCompact(YT, true, true);
                C.DrawColor = TimePositiveColor;
            }
            else {
                S = "+"$FormatTimeCompact(-YT, true, true);
                C.DrawColor = TimeNegativeColor;
            }

            if (BTConfig.bRenderPathTimerIndex) {
                S @= "#" $ Marking.MoveIndex+1;
            }

            if (Dist <= MAX_MARKING_NEAR_DIST) {
                lastRenderTimePct = FMin(lastRenderTimeDelta/0.3f, 1.0f);
                Scr.X = Marking.LastRenderScr.X*(1.0 - lastRenderTimePct) + (C.ClipX*0.5*lastRenderTimePct);
                Scr.Y = Marking.LastRenderScr.Y*(1.0 - lastRenderTimePct) + (C.ClipY*0.4*lastRenderTimePct);
                C.DrawColor.A = 255f*(Dist/MAX_MARKING_NEAR_DIST);
            }
            else {
                Scr = C.WorldToScreen(Marking.Location);
                C.DrawColor.A = 255f - 255f*(Dist/MAX_MARKING_TIMER_DIST);
            }

            RecordTimeTextSize(C, S, XL, YL,,, scale);
            DrawRecordTimeText(C, Scr.X - XL*0.5, Scr.Y - YL*0.5, S, C.DrawColor, 0.0, 0.0, false, true, scale);

            if (BTConfig.bShowGhostMarkerArrows) {
                GetAxes(Marking.Rotation, mX, mY, z);
                MarkerArrow.Rotation.Yaw = Atan(Normal(mX).X, Normal(mY).Y) * 32768.0 / PI;
                ArrowBounds.X = Scr.X - YL*0.5;
                ArrowBounds.Y = Scr.Y - YL*1.5 - 4.0*scale;
                ArrowBounds.Z = YL;
                MarkerArrowRects[MarkerArrowRects.Length] = ArrowBounds;
                C.SetPos(ArrowBounds.X, ArrowBounds.Y);
                C.DrawTile(MarkerArrow, YL, YL, 0.0, 0.0, 128f, 128f);
            }

            Marking.LastRenderScr = Scr;
            Marking.LastRenderTimeX = player.Level.TimeSeconds;
            Marking.LastRecordTimeDelta = YT;
        } else if (lastRenderTimeDelta <= 2.0) {
            YT = Marking.LastRecordTimeDelta;
            if (YT >= 0f) {
                S = "-"$FormatTimeCompact(YT, true);
                C.DrawColor = TimeCheckColor;
            }
            else {
                S = "+"$FormatTimeCompact(-YT, true);
                C.DrawColor = TimeNegativeColor;
            }

            if (BTConfig.bRenderPathTimerIndex) {
                S @= "#" $ Marking.MoveIndex+1;
            }

            lastRenderTimePct = FMin(lastRenderTimeDelta, 1.0f);
            Scr.X = C.ClipX*0.5;
            Scr.Y = C.ClipY*0.4*(1.0 - lastRenderTimePct) + (C.ClipY*0.35 - yPadding)*lastRenderTimePct;
            C.DrawColor.A = 255f*FMin(Dist/MAX_MARKING_NEAR_DIST, 1.0 - lastRenderTimePct);

            RecordTimeTextSize(C, S, XL, YL,,, scale);
            DrawRecordTimeText(C, Scr.X - XL*0.5, Scr.Y - YL*0.5, S, C.DrawColor, 0.0, 0.0, false, true, scale);

            yPadding += YL + 8.0*scale;
        }
    }
    C.Style = 1;
}

private function RenderTitle(Canvas C, PlayerController player, float scale)
{
    local xPawn P;
    local vector Scre, CamLoc, X, Y, Z, Dir;
    local rotator CamRot;
    local float Dist, titleTime;
    local BTClient_ClientReplication CRI;

    titleTime = player.Level.TimeSeconds;
    C.GetCameraLocation(CamLoc, CamRot);
    GetAxes(CamRot, X, Y, Z);
    foreach player.DynamicActors( Class'xPawn', P )
    {
        if( P == player.ViewTarget
            || P.IsA('Monster')
            || P.bHidden
            || P.bDeleteMe
            || P.bDeRes)
        {
            continue;
        }

        Dir = P.Location - CamLoc;
        Dist = VSize( Dir );
        if (Dist <= 0.0 || Dist > player.TeamBeaconMaxDist || !player.FastTrace(P.Location, CamLoc))
        {
            continue;
        }

        // Don't render pawns behind me!
        Dir /= Dist;
        if( !((Dir Dot X) > 0.6) )
        {
            continue;
        }

        if( Dist < (player.TeamBeaconPlayerInfoMaxDist * 0.4f) )
        {
            CRI = Class'BTClient_ClientReplication'.static.GetCRI(P.PlayerReplicationInfo);
            if( CRI == None )
            {
                continue;
            }

            if( CRI.Title == "" || !CRI.bIsPremiumMember)
            {
                continue;
            }

            Scre = C.WorldToScreen(P.Location - vect(0,0,1)*P.CollisionHeight);
            DrawWorldTitle(C, Scre, CRI, scale, titleTime);
        }
    }
}

private function DrawWorldTitle(Canvas C, vector screen, BTClient_ClientReplication client, float scale, float time)
{
    local float width, height, textWidth, textHeight, cycle, offset, x, y, padding, maxTextWidth;
    local float oldOrgX, oldOrgY, oldClipX, oldClipY, oldX, oldY, oldYL;
    local bool bScroll, bOldCenter, bOldForceAlpha;
    local byte oldStyle;
    local Color oldColor;
    local Font oldFont;
    local string title;

    if (screen.X < 4.0 || screen.X > C.ClipX - 4.0 || screen.Y < 4.0 || screen.Y > C.ClipY - 4.0) {
        return;
    }

    title = client.Title;
    oldFont = C.Font;
    // Match the small font used by the ghost nameplate above the pawn.
    C.Font = class'BTClient_Resources'.static.GetScaledHUDTextFont(C, C.SmallFont, scale);
    C.TextSize(title, textWidth, textHeight);
    padding = 8.0*scale;
    maxTextWidth = FMin(520.0*scale, C.ClipX*0.80) - 2.0*padding;
    if (maxTextWidth <= 0.0) {
        C.Font = oldFont;
        return;
    }
    bScroll = client.PersonalTitleEffectType == TET_Scroll && textWidth > maxTextWidth;
    width = FMin(textWidth, maxTextWidth);
    if (!bScroll) {
        title = class'BTStaticUtils'.static.FitMessageText(C, title, width);
        C.TextSize(title, textWidth, textHeight);
        width = textWidth;
    }
    if (width <= 0.0) {
        C.Font = oldFont;
        return;
    }
    height = FMax(12.0*scale, textHeight) + 10.0*scale;
    width += 2.0*padding;
    x = FClamp(screen.X - width*0.5, 6.0, C.ClipX - width - 6.0);
    y = screen.Y + 8.0*scale;
    if (y + height > C.ClipY - 4.0) {
        C.Font = oldFont;
        return;
    }

    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    bOldCenter = C.bCenter;
    bOldForceAlpha = C.bForceAlpha;

    C.bCenter = false;
    C.bForceAlpha = false;
    DrawMarkerPanel(C, x, y, width, height, 1.0, C.MakeColor(40, 137, 185, 255));
    C.Style = 5;
    C.DrawColor = C.MakeColor(232, 181, 72, 255);
    C.SetPos(screen.X - scale, screen.Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 2.0*scale, 8.0*scale, 0, 0, 1, 1);
    C.DrawColor = class'BTStaticUtils'.static.ApplyTitleEffectColor(
        client.PersonalTitleEffectColor, client.PersonalTitleEffectType, time);
    if (bScroll) {
        cycle = textWidth + 16.0*scale;
        offset = time*28.0*scale;
        offset -= float(int(offset/cycle))*cycle;
        C.SetOrigin(oldOrgX + x + padding, oldOrgY + y + (height - textHeight)*0.5);
        C.SetClip(width - 2.0*padding, textHeight + 1.0);
        C.SetPos(-offset, 0.0);
        C.DrawTextClipped(title);
        C.SetPos(cycle - offset, 0.0);
        C.DrawTextClipped(title);
        C.SetOrigin(oldOrgX, oldOrgY);
        C.SetClip(oldClipX, oldClipY);
    } else {
        C.SetPos(x + padding, y + (height - textHeight)*0.5 + 2.0*scale);
        C.DrawTextClipped(title);
    }

    C.Style = oldStyle;
    C.DrawColor = oldColor;
    C.bForceAlpha = bOldForceAlpha;
    C.bCenter = bOldCenter;
    C.Font = oldFont;
    C.SetPos(oldX, oldY);
    C.CurYL = oldYL;
}

private function RenderCompetitiveLayer(Canvas C, float scale)
{
    local float XL, YL;
    local float gameScore, redPct, bluePct;
    local float StartX, StartY, SizeX;
    local string S;

    // Simulate the CurrentObjective widget position!
    C.Font = class'BTClient_Resources'.static.GetScaledHUDTextFont(C, myHUD.GetMediumFont(C.ClipX), scale);
    C.TextSize( "Team Balance", XL, YL );

    SizeX = FMin(C.ClipX*0.65, FMax(C.ClipX*0.15*scale, XL));
    StartX = C.ClipX * 0.5f - SizeX * 0.5f;
    StartY = YL + YL;

    C.Style = 1;
    C.DrawColor = class'HUD'.default.GreenColor;
    C.SetPos( StartX, StartY );
    C.DrawTile( BackgroundTexture, SizeX, YL, 0, 0, 256, 256 );

    gameScore = MRI.Level.GRI.Teams[0].Score + MRI.Level.GRI.Teams[1].Score;
    if( gameScore >= 0f )
    {
        redPct = MRI.Level.GRI.Teams[0].Score / gameScore;
        bluePct = MRI.Level.GRI.Teams[1].Score / gameScore;

        // Draw red's pct
        S = FormatTimeCompact( MRI.TeamTime[0] ) @ "-" @ string(int(MRI.Level.GRI.Teams[0].Score));
        C.TextSize( S, XL, YL );
        C.DrawColor = class'HUD_Assault'.static.GetTeamColor( 0 );
        C.SetPos( StartX - XL - 8*scale, StartY );
        C.Style = 3;
        C.DrawText( S );

        C.SetPos( StartX, StartY );
        C.Style = 1;
        C.DrawTile( BackgroundTexture, SizeX * (1f - bluePct), YL, 0, 0, 256, 256 );

        // Draw blue's pct
        S = string(int(MRI.Level.GRI.Teams[1].Score)) @ "-" @ FormatTimeCompact( MRI.TeamTime[1] );
        C.TextSize( S, XL, YL );
        C.DrawColor = class'HUD_Assault'.static.GetTeamColor( 1 );
        C.SetPos( StartX + SizeX + 8*scale, StartY );
        C.Style = 3;
        C.DrawText( S );

        C.SetPos( StartX + (SizeX - SizeX * (1f - redPct)), StartY );
        C.Style = 1;
        C.DrawTile( BackgroundTexture, SizeX * (1f - redPct), YL, 0, 0, 256, 256 );
    }

    C.Style = 3;
    S = "Team Balance";
    C.TextSize( S, XL, YL );
    C.SetPos( StartX + SizeX * 0.5 - XL * 0.5, StartY );
    C.DrawColor = class'HUD'.default.WhiteColor;
    C.DrawText( S );

    // Draw border
    C.CurX = StartX;
    C.DrawColor = class'HUD'.default.GrayColor;
    C.DrawColor.A = 100;
    class'BTLevelCompletedMessage'.static.DrawHorizontal( C, StartY-2, SizeX );
    class'BTLevelCompletedMessage'.static.DrawHorizontal( C, StartY+YL, SizeX );
    C.CurY -= 2;
    class'BTLevelCompletedMessage'.static.DrawVertical( C, StartX, YL+4 );
    class'BTLevelCompletedMessage'.static.DrawVertical( C, StartX+SizeX, YL+4 );
}

const TABLE_PADDING = 4;
const HEADER_GUTTER = 2;
const COLUMN_MARGIN = 2;
const COLUMN_PADDING_X = 4;
const COLUMN_PADDING_Y = 2;
const ROW_MARGIN = 2;

final static function DrawLayer( Canvas C, float x, float y, float width, float height )
{
    C.SetPos( x, y );
    C.DrawTile( default.BackgroundTexture, width, height, 0, 0, 256, 256 );
    C.SetPos( x, y ); // Reset pushment from DrawTile
}

final static function DrawHeaderTile( Canvas C, float x, float y, float width, float height )
{
    C.DrawColor = Class'BTClient_STY2SectionHeaderTop'.default.ImgColors[0];
    C.Style = 5;
    DrawLayer( C, x, y, width, height );
    C.Style = 1;
}

final static function DrawHeaderText(Canvas C, float x, float y, string title, optional float scale)
{
    if (scale <= 0.0) {
        scale = 1.0;
    }
    C.SetPos(x + COLUMN_PADDING_X*scale, y + COLUMN_PADDING_Y*scale);
    C.DrawColor = class'BTClient_STY2SectionHeaderTop'.default.FontColors[0];
    C.DrawText(title, false);
    C.SetPos(x, y);
}

final static function DrawColumnTile( Canvas C, float x, float y, float width, float height, optional byte style )
{
    if (style == 0) {
        style = 3;
    }
    C.Style = style;
    DrawLayer( C, x, y, width, height );
    C.Style = 1;
}

final static function DrawColumnText( Canvas C, float x, float y, string title )
{
    C.SetPos( x + COLUMN_MARGIN, y + COLUMN_MARGIN );
    C.DrawText( title, false );
    C.SetPos( x, y ); // Reset pushment from DrawText
}

final function Vector DrawElement(
    Canvas C, float x, float y,
    string title,
    optional coerce string value,
    optional bool bCenter,
    optional float minWidth,
    optional float scaling,
    optional Color textColor,
    optional Color tileColor,
    optional Color iconColor,
    optional Texture icon)
{
    local float xl, yl, valueXL;
    local float iconSize, rowHeight, textOffsetY;
    local Vector v;
    local string s;

    if( minWidth == 0 )
    {
        minWidth = 120;
    }

    if( scaling == 0.0 )
    {
        scaling = 1.0;
    }

    if( value != "" )
    {
        s = title $ " " $ value;
        C.TextSize( %value, valueXL, yl );
    }
    else
    {
        s = title;
    }
    C.TextSize( %s, xl, yl );
    xl = Max( xl, minWidth );
    if (icon != none) {
        iconSize = Max(yl, 18.0*scaling);
    }
    rowHeight = Max(yl, iconSize);
    textOffsetY = (rowHeight - yl)*0.5;
    v.X = xl + COLUMN_PADDING_X*2*scaling;
    v.Y = rowHeight + COLUMN_PADDING_Y*2*scaling;
    if( tileColor.A == 0 )
    {
        C.DrawColor = WidgetTileColor;
    }
    else
    {
        C.DrawColor = tileColor;
    }
    if( bCenter )
    {
        x = x - v.X*0.5;
    }

    C.Style = 3;
    DrawLayer(C, x, y, v.X, v.Y);
    C.Style = 1;

    if( value != "" )
    {
        C.SetPos(x + COLUMN_PADDING_X*scaling, y + COLUMN_PADDING_Y*scaling + COLUMN_MARGIN*scaling);
    }
    else
    {
        C.TextSize( %title, valueXL, yl );
        C.SetPos(x + xl*0.5 - valueXL*0.5 + COLUMN_PADDING_X*scaling, y + COLUMN_PADDING_Y*scaling + COLUMN_MARGIN*scaling);
    }

    if (icon != none) {
        C.DrawColor = iconColor;
        C.Style = 2;
        C.DrawTile(icon, iconSize, iconSize, 0, 0, icon.USize, icon.VSize);
        C.Style = 1;
    }
    else {
        if (value == "" && textColor.A != 0) {
            C.DrawColor = textColor;
        } else {
            C.DrawColor = #0xEEEEEEFF;
        }
        C.DrawTextClipped(title, false);
    }

    if( value != "" )
    {
        C.SetPos(x + xl - valueXL + COLUMN_PADDING_X*scaling, y + textOffsetY + COLUMN_PADDING_Y*scaling + COLUMN_MARGIN*scaling);
        if( textColor.A == 0 )
        {
            C.DrawColor = #0xCCCCCCEFF;
        }
        else
        {
            C.DrawColor = textColor;
        }
        C.DrawTextClipped( value, false );
    }
    if( bCenter )
    {
        x = x + v.X*0.5;
    }
    C.SetPos( x, y ); // Reset pushment from DrawText

    return v;
}

final function DrawElementTile( Canvas C, float x, float y, float width, float height )
{
    DrawWidgetLayer(C, x, y, width + COLUMN_PADDING_X*2, height + COLUMN_PADDING_Y*2, 1.0);
    C.Style = 1;
}

static final function DrawWidgetLayer(
    Canvas C,
    float x,
    float y,
    float width,
    float height,
    float opacity)
{
    local byte oldStyle;

    oldStyle = C.Style;
    C.Style = 3;
    C.DrawColor = default.WidgetTileColor;
    C.DrawColor.R = byte(C.DrawColor.R*opacity);
    C.DrawColor.G = byte(C.DrawColor.G*opacity);
    C.DrawColor.B = byte(C.DrawColor.B*opacity);
    DrawLayer(C, x, y, width, height);
    C.Style = oldStyle;
}

final static function DrawElementPart( Canvas C, float x, float y, string title, optional Color textColor )
{
    C.SetPos( x, y + COLUMN_PADDING_Y + COLUMN_MARGIN );
    if( textColor.A == 0 )
    {
        C.DrawColor = #0xFFFFFFFF;
    }
    else
    {
        C.DrawColor = textColor;
    }
    C.DrawText( title, false );
    C.SetPos( x, y ); // Reset pushment from DrawText
}

final static function DrawElementText( Canvas C, float x, float y, string title )
{
    C.SetPos( x + COLUMN_PADDING_X, y + COLUMN_PADDING_Y + COLUMN_MARGIN );
    C.DrawColor = #0xFFFFFFFF;
    C.DrawText( title, false );
    C.SetPos( x, y ); // Reset pushment from DrawText
}

final static function DrawElementValue( Canvas C, float x, float y, string title, optional Color textColor )
{
    C.SetPos( x - COLUMN_PADDING_X, y + COLUMN_PADDING_Y + COLUMN_MARGIN );
    if( textColor.A == 0 )
    {
        C.DrawColor = #0xFFFFFFFF;
    }
    else
    {
        C.DrawColor = textColor;
    }
    C.DrawTextClipped( title );
    C.SetPos( x, y ); // Reset pushment from DrawText
}

private function RenderFooter(Canvas C, float scale)
{
    // PRE-RENDERED
    local float tableX, tableY;
    local float tableWidth, tableHeight;
    local float drawX, drawY;
    local float fontXL, fontYL;

    // Temporary string measures.
    local float xl, yl, width, height;
    local string s;

    // PRE-RENDERING
    C.TextSize( "T", fontXL, fontYL );

    tableWidth = C.ClipX;
    tableHeight = fontYL*3 + (ROW_MARGIN*2 + HEADER_GUTTER)*scale;

    tableX = 0;
    tableY = C.ClipY - tableHeight;

    // Progressing render position, starting from the absolute table's position.
    drawX = tableX + (TABLE_PADDING*scale);
    drawY = tableY;

    // Press F12 or Escape to hide this.
    s = RankingKeyMsg @ RankingHideMsg;
    C.TextSize( s, xl, yl );
    width = xl;
    height = (tableHeight - (TABLE_PADDING*scale))*0.5;
    drawX = tableWidth - (TABLE_PADDING*scale) - xl;
    drawY = tableY + tableHeight - height - (TABLE_PADDING*scale);
    C.DrawColor = #0x0072C680;
    DrawColumnTile( C, drawX, drawY, width, height, 5 );
    DrawHeaderText(C, drawX, drawY + COLUMN_PADDING_Y*scale, s, scale);
}

function PreRender( Canvas C )
{
    TimePositiveColor = GetFadingColor(default.TimePositiveColor);
    TimeNegativeColor = GetFadingColor(default.TimeNegativeColor);
    TimeCheckColor = GetFadingColor(default.TimeCheckColor);
}

const RewardNoticeEnterDuration = 0.32;
const RewardNoticeExitDuration = 0.42;

private function RenderRewardNotices(Canvas C, float scale)
{
    local int i, visibleCount;
    local float now, y, width, height, lifetime, oldX, oldY;
    local float remaining, entering, exiting, offset;
    local Plane oldModulate;
    local float oldOrgX, oldOrgY, oldClipX, oldClipY;
    local float noticeX, noticeY, noticeWidth, noticeHeight, bottomMargin, stackHeight;
    local Info eventInfo;
    local BTAchievementEventInfo achievement;
    local BTTrophyEventInfo trophy;
    local BTClient_ClientReplication client;

    client = MRI.CR;
    if (client == none || client.RewardNotices.Length == 0) {
        return;
    }

    now = client.Level.TimeSeconds;
    while (i < client.RewardNotices.Length) {
        eventInfo = client.RewardNotices[i].EventInfo;
        if (eventInfo == none || eventInfo.bDeleteMe
            || (client.RewardNotices[i].ExpiresAt > 0 && now >= client.RewardNotices[i].ExpiresAt)) {
            if (eventInfo != none && !eventInfo.bDeleteMe) {
                eventInfo.Destroy();
            }
            client.RewardNotices.Remove(i, 1);
        } else {
            ++i;
        }
    }
    if (client.RewardNotices.Length == 0) {
        return;
    }

    noticeWidth = C.ClipX*FMin(0.90, 0.36*scale);
    noticeX = C.ClipX*0.98 - noticeWidth;
    noticeY = C.ClipY*0.36;
    noticeHeight = C.ClipY*0.61;
    bottomMargin = C.ClipY*0.05;
    visibleCount = Min(client.RewardNotices.Length, Clamp(int((noticeHeight - bottomMargin)/(140*scale)), 1, 3));
    stackHeight = (visibleCount - 1)*8*scale;
    for (i = 0; i < visibleCount; ++i) {
        if (BTTrophyEventInfo(client.RewardNotices[i].EventInfo) != none) {
            stackHeight += 104*scale;
        } else {
            stackHeight += 132*scale;
        }
    }

    oldX = C.CurX;
    oldY = C.CurY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldModulate = C.ColorModulate;
    C.SetClip(noticeWidth, noticeHeight);
    y = FMax(0.0, noticeHeight - bottomMargin - stackHeight);

    for (i = 0; i < visibleCount; ++i) {
        eventInfo = client.RewardNotices[i].EventInfo;
        achievement = BTAchievementEventInfo(eventInfo);
        trophy = BTTrophyEventInfo(eventInfo);
        if (achievement != none) {
            lifetime = class'BTUI_AchievementState'.default.Lifetime;
        } else {
            lifetime = class'BTUI_TrophyState'.default.Lifetime;
        }
        if (client.RewardNotices[i].ExpiresAt == 0) {
            client.RewardNotices[i].ExpiresAt = now + lifetime;
            if (achievement != none) {
                achievement.PlayNotificationSound();
            } else if (trophy != none) {
                trophy.PlayNotificationSound();
            }
        }
        remaining = client.RewardNotices[i].ExpiresAt - now;
        entering = FClamp((lifetime - remaining)/RewardNoticeEnterDuration, 0.0, 1.0);
        exiting = 1.0 - FClamp(remaining/RewardNoticeExitDuration, 0.0, 1.0);
        // Ease out on arrival and accelerate away on departure.
        offset = noticeWidth*(Square(1.0 - entering) + Square(exiting));
        C.ColorModulate.W = oldModulate.W*entering*(1.0 - exiting);
        C.SetOrigin(oldOrgX + noticeX + offset, oldOrgY + noticeY);
        C.SetPos(0, y);
        if (achievement != none) {
            class'BTUI_AchievementState'.static.RenderComplexMessage(C, width, height,,,,, achievement);
        } else {
            class'BTUI_TrophyState'.static.RenderComplexMessage(C, width, height,,,,, trophy);
        }
        y += height + 8*scale;
    }

    C.ColorModulate = oldModulate;
    C.SetOrigin(oldOrgX, oldOrgY);
    C.SetClip(oldClipX, oldClipY);
    C.SetPos(oldX, oldY);
}

private function DrawGhostSpectatorRecordsWidget(
    Canvas C,
    PlayerController player,
    float y,
    float recordWidth,
    float scale)
{
    local BTClient_Ghost ghost;
    local BTClient_ClientReplication client;
    local int i, rank;
    local string playerName;
    local float recordTime;
    local Texture countryFlag;
    local BTClient_LevelReplication.sLevelPlayerRecord row;
    local float x, width;
    local float oldX, oldY, oldYL;
    local byte oldStyle;
    local bool bOldCenter, bAddViewedGhost, bViewedRecord, bPersonalBest;
    local Color oldColor;

    client = MRI.CR;
    ghost = BTClient_Ghost(player.ViewTarget);
    if (ghost != none && !ghost.bDeleteMe) {
        bAddViewedGhost = ghost.ReplayRank > 0 && ghost.ReplayRecordTime > 0.0;
    } else if (player.Pawn == none || player.ViewTarget != player.Pawn) {
        return;
    }

    if (client.GhostSpectatorRecords.Length == 0 && !bAddViewedGhost) {
        return;
    }

    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    bOldCenter = C.bCenter;
    C.bCenter = false;

    width = recordWidth;
    if (width <= 0) {
        width = GetHUDRecordWidth(C, scale);
    }
    x = C.ClipX - width - COLUMN_PADDING_X*scale;

    for (i = 0; i < client.GhostSpectatorRecords.Length || bAddViewedGhost; ++i) {
        if (i < client.GhostSpectatorRecords.Length) {
            rank = client.GhostSpectatorRecords[i].Rank;
            playerName = client.GhostSpectatorRecords[i].PlayerName;
            recordTime = client.GhostSpectatorRecords[i].RecordTime;
            countryFlag = client.GhostSpectatorRecords[i].CountryFlag;
            bPersonalBest = client.GhostSpectatorRecords[i].bPersonalBest;
            bViewedRecord = ghost != none
                && client.GhostSpectatorRecords[i].MapIndex == ghost.ReplayMapIndex
                && client.GhostSpectatorRecords[i].PlayerId == ghost.ReplayPlayerId;
        } else {
            rank = ghost.ReplayRank;
            playerName = ghost.ReplayPlayerName;
            recordTime = ghost.ReplayRecordTime;
            countryFlag = ghost.GetReplayCountryFlag();
            bPersonalBest = ghost.bPersonalBest;
            bViewedRecord = true;
        }
        if (bViewedRecord) {
            bAddViewedGhost = false;
        }

        row.Rank = rank;
        row.PlayerName = playerName;
        row.RecordTime = recordTime;
        y = DrawHUDRecordRow(C, row, x, y, width, scale, bPersonalBest, countryFlag, true, bViewedRecord);
    }

    C.CurX = oldX;
    C.CurY = oldY;
    C.CurYL = oldYL;
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    C.bCenter = bOldCenter;
}

function PostRender( Canvas C )
{
    local string S;
    local float XL,YL;
    local int i, j, YLength, FLength, spectatedPlayerId;
    local float YP, XP;
    local float XP1;
    local PlayerController player;
    local bool bUseBottomDodgeSlot, bShowCompletionMedals;
    local float ghostRecordsY, recordWidth, recordsHUDScale, worldHUDScale, hudScale;
    local float statusHUDScale, notificationsHUDScale;
    local float completionBottom;
    local Font screenFont, worldFont, statusFont;
    local BTLevelCompletionEventInfo completionNotice;

    player = ViewportOwner.Actor;
    if (MRI != none && MRI.CR != none) {
        if (MRI.CR.QuickStartCountdown > 0) {
            DrawQuickStartCountdown(C, player);
        } else if (MRI.CR.bShowCheckpointLifeNotice) {
            DrawCheckpointLifeNotice(C, player);
        }
    }
    if( player.myHUD.bShowScoreBoard
        || player.myHUD.bHideHUD
        || MRI == None
        || player.PlayerReplicationInfo == None )
        return;

    screenFont = GetScreenFont(C);
    C.Font = screenFont;
    MarkerArrowRects.Length = 0;
    worldHUDScale = BTConfig.GetHUDScale(player, BTConfig.WorldMarkersHUDScale);
    worldFont = GetScreenFont(C, worldHUDScale);
    if (myHUD != none) {
        C.Font = worldFont;
        for( i = 0; i < myHUD.Overlays.Length; ++ i ) {
            if( myHUD.Overlays[i] == none ) {
                myHUD.Overlays.Remove( i --, 1 );
            }
        }

        if( MRI.bKeyMap ) {
            RenderKeys( C, player );
        }

        if (player.ViewTarget != none) {
            RenderLevelActors(C, player, worldHUDScale);
        }

        if( !MRI.bSoloMap && BTConfig.bShowZoneActors ) {
            RenderZoneActors( C, player );
        }

        if (BTConfig.bRenderPathTimers && ActiveLevel != none) {
            RenderPathTimers(C, player, worldHUDScale);
        }
        C.Font = screenFont;
    }

    if( MRI.CR == none )
        return;

    C.Font = worldFont;
    RenderTitle(C, player, worldHUDScale);
    C.Font = screenFont;
    notificationsHUDScale = BTConfig.GetHUDScale(player, BTConfig.NotificationsHUDScale);
    RenderRewardNotices(C, notificationsHUDScale);
    statusHUDScale = BTConfig.GetHUDScale(player, BTConfig.StatusHUDScale);
    statusFont = GetScreenFont(C, statusHUDScale);
    C.Font = statusFont;

    // COMPETITIVE HUD
    if( MRI.bCompetitiveMode )
    {
        RenderCompetitiveLayer(C, statusHUDScale);
        C.Font = statusFont;
    }

    // TextBox code
    j = MRI.CR.Text.Length;
    if( j > 0 )
    {
        C.TextSize( "T", xl, yl );

        YLength = yl*j + (j*3 + TABLE_PADDING)*statusHUDScale;
        FLength = C.ClipY*0.5 - YLength*0.5;

        XP = C.ClipX*0.125;
        YP = FLength;

        XP1 = C.ClipX;
        C.SetPos( XP, YP - TABLE_PADDING*statusHUDScale );
        C.DrawColor = BTConfig.CTable;
        C.Style = 1;
        C.DrawTile( BackgroundTexture, C.ClipX*0.75, YLength + TABLE_PADDING*statusHUDScale, 0, 0, 256, 256 );

        // Draw the packets
        YP += TABLE_PADDING*statusHUDScale;
        for( i = 0; i < j; ++ i )
        {
            C.SetPos( XP + TABLE_PADDING*2*statusHUDScale, YP + i*yl );
            if( i == 0 )
            {
                C.TextSize( %MRI.CR.Text[i], xl, yl );
                C.DrawColor = Class'BTClient_STY2SectionHeaderTop'.default.ImgColors[0];
                DrawColumnTile( C, C.CurX, C.CurY, xl + 4*statusHUDScale, yl + 2*statusHUDScale, 5 );
                DrawHeaderText(C, C.CurX, C.CurY, MRI.CR.Text[i], statusHUDScale);
            }
            else
            {
                C.DrawColor = class'HUD'.default.WhiteColor;
                C.DrawText( MRI.CR.Text[i] );
            }

            YP += 3*statusHUDScale;
        }
        C.ClipX = XP1;

        RenderFooter(C, statusHUDScale);
    }
    C.Font = screenFont;

    bUseBottomDodgeSlot = BTConfig.bDisplayDodgeTiming && BTConfig.DodgeTimerPosition == DTP_AboveSpeed
        && MRI.RecordState == RS_Active && Pawn(player.ViewTarget) != none;
    if (!bUseBottomDodgeSlot && (BTConfig.bDisplayDodgeTiming || BTConfig.bShowDodgeDirectionalArrows)) {
        RenderDodgeTiming(C, player, C.ClipY*BottomHUDStart);
    }
    if (SpeedMeter != none && (BTConfig.bDisplayJumpTiming || BTConfig.bShowDoubleJumpWindow)) {
        RenderJumpTiming(C, player);
    }

    if (player.Level.GRI.IsA('InvasionGameReplicationInfo')) {
        return;
    }

    if (SpectatedClient != none) {
        spectatedPlayerId = SpectatedClient.PlayerId;
    }
    completionNotice = MRI.CR.GetCompletionNotice(spectatedPlayerId, CompletionFrameDelta);
    DrawCompletionOverlay(C, player, completionNotice);
    if (completionNotice != none) {
        completionBottom = class'BTLevelCompletedMessage'.static.Draw(C, completionNotice, C.ClipY*0.242, notificationsHUDScale);
    }

    bShowCompletionMedals = MRI.CR.CompletionMedalMask != 0 && player.Level.TimeSeconds < MRI.CR.CompletionMedalsUntil;

    MRI.CR.CompletionRewardY = completionBottom + 6.0*notificationsHUDScale;
    if (bShowCompletionMedals && MRI.RecordState == RS_Active) {
        MRI.CR.CompletionRewardY = FMax(C.ClipY*0.33, completionBottom + 6.0*notificationsHUDScale)
            + (FClamp(C.ClipY*0.032, 18.0, 42.0)*2.5 + 28.0)*notificationsHUDScale;
    }

    ghostRecordsY = 8.0;
    if (MRI.RecordState == RS_Active) {
        bTimerPaused = player.IsInState('GameEnded') || player.IsInState('RoundEnded')
            || (MRI.bSoloMap && SpectatedClient.RunTimer.bStopped);

        if (HUD_Assault(myHUD) == none || !HUD_Assault(myHUD).ShouldShowObjectiveBoard()) {
            recordsHUDScale = BTConfig.GetHUDScale(player, BTConfig.RecordsHUDScale);
            C.Font = GetScreenFont(C, recordsHUDScale);
            ghostRecordsY = DrawRecordsWidget(C, recordsHUDScale, recordWidth) + 16.0*recordsHUDScale;
            DrawGhostSpectatorRecordsWidget(C, player, ghostRecordsY, recordWidth, recordsHUDScale);
            C.Font = screenFont;
        }

        if (!bTestRun) {
            DrawTimerWidget(C);
        }

        if (bShowCompletionMedals) {
            DrawCompletionMedals(C, MRI.CR, FMax(C.ClipY*0.33, completionBottom + 6.0*notificationsHUDScale), notificationsHUDScale);
        }
    }

    if (MRI.RecordState == RS_Active) {
        if( bTestRun )
        {
            hudScale = BTConfig.GetHUDScale(player, BTConfig.RunTimerHUDScale);
            C.Font = class'BTClient_Resources'.static.GetScaledHUDTextFont(C, myHUD.GetMediumFont(C.ClipX*0.75), hudScale);

            if( bPauseTest )
                C.DrawColor = C.Default.DrawColor;
            else C.DrawColor = class'HUD'.default.WhiteColor;

            DrawTextWithBackground(C, FormatTime(ElapsedTime, false, true), C.DrawColor, C.ClipX*0.5, C.ClipY*0.75, hudScale);
            C.Font = screenFont;
            return;
        }

        RenderHUDElements(C, statusHUDScale, statusFont);
        DrawHUDTestEndMsg(C, player, notificationsHUDScale, screenFont);
    }
    else
    {
        C.Font = GetScreenFont(C, notificationsHUDScale);
        switch( MRI.RecordState )
        {
            case RS_Succeed:
                DrawElement(C, C.ClipX*0.5, C.ClipY*(YOffsetScale + 0.05), MRI.EndMsg, "", true, FMin(C.ClipX*0.65*notificationsHUDScale, C.ClipX*0.94), 4.5*notificationsHUDScale, TimePrimaryColor);
                break;

            case RS_Failure:
                S = MRI.EndMsg;
                DrawElement( C, C.ClipX*0.5, C.ClipY*(YOffsetScale + 0.05), S, "", true, FMin(C.ClipX*0.65*notificationsHUDScale, C.ClipX*0.94), 4.5*notificationsHUDScale, TimeNegativeColor );
                break;

            case RS_QuickStart:
                if (MRI.EndMsg != "") {
                    DrawElement(C, C.ClipX*0.5, C.ClipY*0.8, MRI.EndMsg, "", true,
                        FMin(C.ClipX*0.65*notificationsHUDScale, C.ClipX*0.94),
                        4.5*notificationsHUDScale, class'HUD'.default.TurqColor);
                }
                break;
        }
        C.Font = screenFont;
        if (bShowCompletionMedals) {
            DrawCompletionMedals(C, MRI.CR,
                FMax(C.ClipY*(YOffsetScale + 0.20), completionBottom + 6.0*notificationsHUDScale),
                notificationsHUDScale);
        }
        DrawHUDTestEndMsg(C, player, notificationsHUDScale, screenFont);
    }
}

private function DrawQuickStartCountdown(Canvas C, PlayerController player)
{
    local float age, progress, flash, fade, size, oldScaleX, oldScaleY, oldX, oldY, oldYL, scale;
    local Color tint, oldColor;
    local Font oldFont;
    local byte oldStyle;
    local bool bOldCenter, bOldForceAlpha;

    age = player.Level.TimeSeconds - MRI.CR.QuickStartTickAt;
    if (age < 0.0 || age >= 1.0) {
        MRI.CR.QuickStartCountdown = 0;
        return;
    }
    if (myHUD == none) {
        return;
    }

    scale = FClamp(BTConfig.GetHUDScale(player, BTConfig.NotificationsHUDScale), 0.75, 1.5);
    progress = FClamp(age/0.55, 0.0, 1.0);
    size = 1.0 + 0.35*(1.0 - progress)*(1.0 - progress);
    flash = FClamp(1.0 - age/0.16, 0.0, 1.0);
    fade = FClamp((1.0 - age)/0.30, 0.0, 1.0);
    tint = class'BTStaticUtils'.default.RacingBestTimeColor;
    tint.G = byte(FMin(255.0, float(tint.G) + 46.0*flash));
    tint.B = byte(FMin(255.0, float(tint.B) + 151.0*flash));
    tint.A = byte(255.0*FClamp((1.0 - age)/0.16, 0.0, 1.0));

    oldFont = C.Font;
    oldColor = C.DrawColor;
    oldStyle = C.Style;
    oldScaleX = C.FontScaleX;
    oldScaleY = C.FontScaleY;
    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    bOldCenter = C.bCenter;
    bOldForceAlpha = C.bForceAlpha;

    C.Font = class'BTClient_Resources'.static.GetRecordTimeFont(C, 3.0, true, scale);
    C.FontScaleX = size;
    C.FontScaleY = size;
    C.Style = 5;
    C.bCenter = false;
    C.bForceAlpha = false;
    DrawTextWithBackground(C, string(MRI.CR.QuickStartCountdown), tint,
        C.ClipX*0.5, C.ClipY*0.5, scale, false, true, fade);

    C.Font = oldFont;
    C.DrawColor = oldColor;
    C.Style = oldStyle;
    C.FontScaleX = oldScaleX;
    C.FontScaleY = oldScaleY;
    C.bCenter = bOldCenter;
    C.bForceAlpha = bOldForceAlpha;
    C.SetPos(oldX, oldY);
    C.CurYL = oldYL;
}

private function DrawCheckpointLifeNotice(Canvas C, PlayerController player)
{
    local float age, opacity, flash, scale, x, y, width, height, detailWidth, detailHeight;
    local float oldX, oldY, oldYL, iconSize, gap, rowWidth;
    local byte oldStyle;
    local bool bOldCenter, bOldForceAlpha;
    local Color oldColor, accent;
    local Font oldFont, detailFont, headlineFont;
    local string headline, detail;

    age = player.Level.TimeSeconds - MRI.CR.CheckpointLifeNoticeAt;
    if (age < 0.0 || age >= 3.65) {
        MRI.CR.bShowCheckpointLifeNotice = false;
        return;
    }

    scale = FClamp(BTConfig.GetHUDScale(player, BTConfig.NotificationsHUDScale), 0.75, 1.5);
    opacity = FClamp(age/0.08, 0.0, 1.0)*FClamp((3.65 - age)/0.38, 0.0, 1.0);
    flash = FClamp(1.0 - age/0.28, 0.0, 1.0);
    if (MRI.CR.bCheckpointLifeEarned) {
        headline = "+1 checkpoint life";
        accent = C.MakeColor(255, 215 + int(40.0*flash), 102 + int(120.0*flash), byte(255.0*opacity));
    } else {
        headline = "Checkpoint used";
        accent = C.MakeColor(179, 223, 242, byte(255.0*opacity));
    }
    if (!MRI.CR.bCheckpointLifeEarned && MRI.CR.CheckpointLifeNoticeCount == 0) {
        headline = "Checkpoint depleted";
        detail = "";
    } else {
        detail = string(MRI.CR.CheckpointLifeNoticeCount)
            @ Eval(MRI.CR.CheckpointLifeNoticeCount == 1, "life remaining", "lives remaining");
    }

    oldFont = C.Font;
    oldColor = C.DrawColor;
    oldStyle = C.Style;
    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    bOldCenter = C.bCenter;
    bOldForceAlpha = C.bForceAlpha;
    C.Style = 5;
    C.bCenter = false;
    C.bForceAlpha = false;

    headlineFont = GetScreenFont(C, scale*1.35);
    detailFont = GetScreenFont(C, scale*0.9);
    C.Font = detailFont;
    C.TextSize(detail, detailWidth, detailHeight);
    C.Font = headlineFont;
    C.TextSize(headline, width, height);
    iconSize = height*1.3;
    gap = 7.0*scale;
    rowWidth = FMax(width + iconSize + gap, detailWidth) + 32.0*scale;
    y = C.ClipY*0.54 + 10.0*scale*flash;
    x = (C.ClipX - width - iconSize - gap)*0.5;
    DrawFadedWidgetLayer(C, (C.ClipX - rowWidth)*0.5, y - 6.0*scale,
        rowWidth, height + detailHeight + 16.0*scale, opacity);
    C.DrawColor = accent;
    C.SetPos(x, y + (height - iconSize)*0.5);
    C.DrawTileClipped(Texture'CheckpointDiscIcon', iconSize, iconSize, 0, 0, 64, 64);
    C.SetPos(x + iconSize + gap, y);
    C.DrawTextClipped(headline);
    C.Font = detailFont;
    C.DrawColor = C.MakeColor(231, 240, 248, byte(255.0*opacity));
    C.SetPos((C.ClipX - detailWidth)*0.5, y + height + 3.0*scale);
    C.DrawTextClipped(detail);

    C.Font = oldFont;
    C.DrawColor = oldColor;
    C.Style = oldStyle;
    C.bCenter = bOldCenter;
    C.bForceAlpha = bOldForceAlpha;
    C.SetPos(oldX, oldY);
    C.CurYL = oldYL;
}

private function DrawCompletionOverlay(
    Canvas C,
    PlayerController player,
    BTLevelCompletionEventInfo completionNotice)
{
    local float elapsed, remaining, opacity;
    local float oldX, oldY, oldYL;
    local Color oldColor;
    local byte oldStyle;

    if (completionNotice == none || completionNotice.InstigatorPlayerId <= 0
        || ((MRI.CR == none || MRI.CR.PlayerId != completionNotice.InstigatorPlayerId)
            && (SpectatedClient == none || SpectatedClient.PlayerId != completionNotice.InstigatorPlayerId))) {
        return;
    }

    elapsed = player.Level.TimeSeconds - completionNotice.StartedAt;
    remaining = completionNotice.ExpiresAt - player.Level.TimeSeconds;
    opacity = FMin(
        FClamp(elapsed/0.20f, 0.0f, 1.0f),
        FClamp(remaining/0.45f, 0.0f, 1.0f)
    )*0.20f;
    if (opacity <= 0.0f) {
        return;
    }

    oldColor = C.DrawColor;
    oldStyle = C.Style;
    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;

    C.Style = player.ERenderStyle.STY_Alpha;
    C.DrawColor = class'HUD'.default.BlackColor;
    C.DrawColor.A = byte(255.0f*opacity);
    C.SetPos(0.0f, 0.0f);
    C.DrawTile(Texture'Engine.WhiteTexture', C.ClipX, C.ClipY, 0, 0, 1, 1);

    C.DrawColor = oldColor;
    C.Style = oldStyle;
    C.SetPos(oldX, oldY);
    C.CurYL = oldYL;
}

private function DrawHUDTestEndMsg(Canvas C, PlayerController player, float scale, Font restoreFont)
{
    if (MRI.CR.HUDTestEndMsgUntil <= player.Level.TimeSeconds) {
        return;
    }

    C.Font = GetScreenFont(C, scale);
    DrawElement(C, C.ClipX*0.5, C.ClipY*(YOffsetScale + 0.05), MRI.CR.HUDTestEndMsg, "", true,
        FMin(C.ClipX*0.65*scale, C.ClipX*0.94), 4.5*scale, TimePrimaryColor);
    C.Font = restoreFont;
}

private function DrawCompletionMedals(Canvas C, BTClient_ClientReplication client, float y, float scale)
{
    local int landedMask, impactMask, i;
    local float medalHeight, elapsed, stackLeft, stackWidth;
    local float textWidth, textHeight, gap, stackCenterY, opacity;
    local Color headingColor, medalTint;
    local Font oldFont;
    local Color oldColor;
    local byte oldStyle;
    local PlayerController localPlayer;
    local bool bFirstMedalImpact;

    medalHeight = FClamp(C.ClipY*0.032, 18.0, 42.0)*scale;
    if (client.CompletionNewMedals != 0) {
        opacity = FClamp((client.CompletionMedalsUntil - client.Level.TimeSeconds)/0.6, 0.0, 1.0);
        headingColor = #0xB8D1E3FF;
        headingColor.A = byte(255.0*opacity);
        medalTint = class'HUD'.default.WhiteColor;
        medalTint.A = headingColor.A;
        oldFont = C.Font;
        oldColor = C.DrawColor;
        oldStyle = C.Style;
        C.Font = class'BTClient_Resources'.static.GetScaledHUDTextFont(C, myHUD.GetMediumFont(C.ClipX*0.35), scale);
        C.TextSize("New medals earned", textWidth, textHeight);
        C.Style = 5;
        C.DrawColor = WidgetTileColor;
        C.DrawColor.A = byte(120.0*opacity);
        DrawTextWithBackground(C, "New medals earned", headingColor, C.ClipX*0.5, y + textHeight*0.5 + 4.0*myHUD.ResScaleY*scale, scale);
        y += textHeight + (8.0*myHUD.ResScaleY + 4.0)*scale;
        C.Style = oldStyle;
        C.DrawColor = oldColor;

        elapsed = client.Level.TimeSeconds - client.CompletionMedalsStartedAt;
        stackLeft = C.ClipX*0.35;
        stackWidth = C.ClipX*0.30;
        if (client.CompletionMedalsEarned > 0 && client.CompletionMedalTotal >= client.CompletionMedalsEarned) {
            stackWidth = medalHeight*2.9;
            gap = FMax(6.0*scale, medalHeight*0.20);
            C.Font = class'BTClient_Resources'.static.GetScaledHUDTextFont(C, myHUD.GetMediumFont(C.ClipX*0.55), scale);
            C.TextSize(Decimal(client.CompletionMedalTotal) @ "+" $ client.CompletionMedalsEarned, textWidth, textHeight);
            stackLeft = (C.ClipX - stackWidth - gap - textWidth)*0.5;
            stackCenterY = y + medalHeight*(0.5 + 0.09*class'BTStaticUtils'.static.CountEarnedRecordMedals(client.CompletionMedalMask));
            class'BTLevelCompletedMessage'.static.DrawProgressCount(
                C,
                stackLeft + stackWidth + gap,
                stackCenterY,
                client.CompletionMedalTotal,
                client.CompletionMedalsEarned,
                elapsed,
                0.34 + 0.30*(client.CompletionMedalsEarned - 1),
                headingColor.A,
                scale);
        }
        C.Font = oldFont;
        landedMask = class'BTStaticUtils'.static.DrawAnimatedRecordMedalStack(
            C,
            client.CompletionMedalMask,
            client.CompletionNewMedals,
            stackLeft,
            y,
            stackWidth,
            medalHeight,
            medalTint,
            elapsed,
            0.30,
            0.34);

        impactMask = landedMask & client.CompletionNewMedals & ~client.CompletionMedalImpactMask;
        if (impactMask != 0) {
            bFirstMedalImpact = client.CompletionMedalImpactMask == 0;
            client.CompletionMedalImpactMask = byte(client.CompletionMedalImpactMask | impactMask);
            if (ViewportOwner != none) {
                localPlayer = ViewportOwner.Actor;
            }
            if (bFirstMedalImpact && localPlayer != none) {
                class'BTClient_Resources'.static.TriggerMedalGleam(localPlayer);
            }
            if (class'BTClient_Config'.static.FindSavedData().bPlaySetCue) {
                if (localPlayer != none) {
                    for (i = 0; i < 8; ++i) {
                        if ((impactMask & (1 << i)) != 0) {
                            localPlayer.ClientPlaySound(
                                class'BTClient_Resources'.default.RecordMedalImpactSound,
                                true,
                                0.45,
                                SLOT_Misc);
                        }
                    }
                }
            }
        }
        return;
    }

    class'BTStaticUtils'.static.DrawRecordMedals(
        C,
        client.CompletionMedalMask,
        C.ClipX*0.35,
        y,
        C.ClipX*0.30,
        medalHeight,
        class'HUD'.default.WhiteColor,
        client.CompletionNewMedals);
}

private function RenderHUDElements(Canvas C, float statusHUDScale, Font statusFont)
{
    // PRE-RENDERED
    local float drawX, drawY;

    // Temporary string measures.
    local float xl, yl;
    local Vector v;
    local Font oldFont;
    local string s;
    local int i;
    local bool bShowResume;
    local float movementHUDScale, speedHeight, landingHeight;
    local Pawn viewedPawn;

    bShowResume = SpectatedClient != none && SpectatedClient == MRI.CR && SpectatedClient.bCanResumeCheckpoint
        && ViewportOwner.Actor.ViewTarget == ViewportOwner.Actor.Pawn;

    oldFont = C.Font;
    C.Font = statusFont;
    drawX = COLUMN_PADDING_X*statusHUDScale;
    drawY = (C.ClipY * 0.5);
    C.Style = 1;
    C.TextSize( "9", xl, yl );

    if( SpectatedClient.ProhibitedCappingPawn != none )
    {
        // Draw Level and percent
        S = "Boost";
        drawY += DrawElement( C, drawX, drawY, s,,, 120*statusHUDScale, statusHUDScale,, PositiveColor ).Y*1.2;
    }

    if( SpectatedClient.BTWage > 0 )
    {
        // Draw Level and percent
        S = "Wagering";
        drawY += DrawElement( C, drawX, drawY, s, string(SpectatedClient.BTWage),, 120*statusHUDScale, statusHUDScale,, #0xFF00FFFF ).Y*1.2;
    }

    // Draw Level and percent
    if (BTConfig.bDisplayPlayerExperience)
    {
        S = "Level";
        v = DrawElement( C, drawX, drawY, s, SpectatedClient.BTLevel,, 120*statusHUDScale, statusHUDScale);
        if( SpectatedClient.BTExperience > SpectatedClient.LastRenderedBTExperience )
        {
            SpectatedClient.BTExperienceChangeTime = SpectatedClient.Level.TimeSeconds;

            if( SpectatedClient.BTLevel < SpectatedClient.LastRenderedBTLevel )
            {
                SpectatedClient.BTExperienceDiff = -(1.0f - SpectatedClient.BTExperience + SpectatedClient.LastRenderedBTExperience) * 100f;
            }
            else
            {
                SpectatedClient.BTExperienceDiff = (SpectatedClient.BTExperience - SpectatedClient.LastRenderedBTExperience) * 100f;
            }
        }
        else if( SpectatedClient.BTLevel > SpectatedClient.LastRenderedBTLevel )
        {
            SpectatedClient.BTExperienceChangeTime = SpectatedClient.Level.TimeSeconds;
            SpectatedClient.BTExperienceDiff = (1.0f - SpectatedClient.LastRenderedBTExperience + SpectatedClient.BTExperience) * 100f;
        }

        C.DrawColor = #0x00AA0088;
        DrawLayer( C, drawX, drawY, v.x*SpectatedClient.BTExperience, v.y );
        SpectatedClient.LastRenderedBTExperience = SpectatedClient.BTExperience;
        SpectatedClient.LastRenderedBTLevel = SpectatedClient.BTLevel;

        if( SpectatedClient.Level.TimeSeconds - SpectatedClient.BTExperienceChangeTime <= 1.5f && SpectatedClient.BTExperienceDiff != 0f )
        {
            C.SetPos( drawX + v.x, drawY + v.y*0.5 - YL*0.5);
            if( SpectatedClient.BTExperienceDiff > 0 )
            {
                C.DrawColor = PositiveColor;
                C.DrawText( "+ " $ SpectatedClient.BTExperienceDiff $ "%" );
            }
            else if( SpectatedClient.BTExperienceDiff < 0 )
            {
                C.DrawColor = NegativeColor;
                C.DrawText( "- " $ -SpectatedClient.BTExperienceDiff $ "%" );
            }
        }
        drawY += v.y*1.2;
    }

    // render team status on right side of hud centered vertically.
    if( MRI.Teams[0].Name != "" )
    {
        drawX = C.ClipX*0.5;
        drawY = C.ClipY*0.6;
        if( SpectatedClient.EventTeamIndex == -1 )
        {
            drawY +=DrawElement( C, drawX, drawY, "Please vote for a team in the store!",, true, 200*statusHUDScale, statusHUDScale, class'HUD'.default.WhiteColor, #0x44444488 ).Y*1.2;

            drawY +=DrawElement( C, drawX, drawY, "Earn points for a team by improving records!",, true, 200*statusHUDScale, statusHUDScale, class'HUD'.default.WhiteColor, #0x88884488 ).Y*1.2;

            drawY +=DrawElement( C, drawX, drawY, "Members whom have supported its team will receive rewards!",, true, 200*statusHUDScale, statusHUDScale, class'HUD'.default.WhiteColor, #0x88884488 ).Y*1.2;
        }

        drawX = C.ClipX - 250*statusHUDScale;
        drawY = C.ClipY*0.5 - arraycount(MRI.Teams)*(YL*(COLUMN_PADDING_Y*2)*1.2);
        for( i = 0; i < arraycount(MRI.Teams); ++ i )
        {
            if( MRI.Teams[i].Name == "" )
                continue;

            s = MRI.Teams[i].Name $ "[" $ MRI.Teams[i].Voters $ "]";
            if( SpectatedClient.EventTeamIndex == i )
            {
                s = ">" @ s;
            }
            drawY += DrawElement( C, drawX, drawY, s, MRI.Teams[i].Points,, 200*statusHUDScale, statusHUDScale, class'HUD'.default.WhiteColor, #0xFF224488 ).Y*1.2;
        }
    }

    C.Font = oldFont;

    viewedPawn = Pawn(ViewportOwner.Actor.ViewTarget);
    if (SpeedMeter != none) {
        viewedPawn = class'BTClient_SpeedMeter'.static.GetMovementPawn(ViewportOwner.Actor);
    }
    if (viewedPawn != none) {
        movementHUDScale = BTConfig.GetHUDScale(ViewportOwner.Actor, BTConfig.MovementHUDScale);
        if (BTConfig.bDisplayFireRate) {
            RenderWeaponCooldown(C, ViewportOwner.Actor);
        }

        drawY = C.ClipY*BottomHUDStart;

        if (SpectatedClient != none && (bShowResume || (SpectatedClient.CPRI != none
            && (SpectatedClient.CPRI.bCheckpointHasLocation || SpectatedClient.CPRI.bSpawnedAtCheckpoint))))
        {
            C.Font = statusFont;
            drawY += RenderCheckpointWidget(C, drawY, bShowResume, statusHUDScale)*1.2;
            C.Font = oldFont;
        }

        if (BTConfig.bDisplayDodgeTiming && BTConfig.DodgeTimerPosition == DTP_AboveSpeed) {
            drawY += RenderDodgeTiming(C, ViewportOwner.Actor, drawY, true);
        }

        if (SpeedMeter != none) {
            speedHeight = SpeedMeter.Draw(C, viewedPawn, drawY, movementHUDScale, BTConfig);
            if (BTConfig.bDisplayLandingDistance || BTConfig.bDisplayJumpTiming) {
                landingHeight = SpeedMeter.GetLandingDistanceRowHeight(C, movementHUDScale,
                    LandingDistanceRowSize*GetHUDResolutionScale(C)*movementHUDScale);
                drawY += speedHeight;
                if (speedHeight > 0.0) {
                    drawY += 4.0*movementHUDScale;
                }
                SpeedMeter.DrawLandingMetrics(C, viewedPawn, drawY, landingHeight, movementHUDScale, BTConfig);
            }
        }
    }
}

private function float RenderCheckpointWidget(Canvas C, float drawY, bool bShowResume, float scale)
{
    local BTCheckpointReplicationInfo checkpointInfo;
    local string countText, label;
    local Color discColor;
    local float x, rowWidth, rowHeight, textWidth, textHeight, verticalInset;
    local float iconSize, iconX, iconY, counterWidth, counterHeight, counterX, gap;
    local bool bShowLives;

    label = "Checkpoint";
    discColor = class'BTClient_Resources'.default.CheckpointDiscColor;
    if (bShowResume) {
        label = "Resume";
    } else if (SpectatedClient != none) {
        checkpointInfo = SpectatedClient.CPRI;
    }
    if (checkpointInfo != none && (checkpointInfo.CheckpointNumber > 0
        || checkpointInfo.bCheckpointHasLocation
        || checkpointInfo.bCheckpointPractice
        || checkpointInfo.bCheckpointWillRespawn
        || checkpointInfo.CheckpointUses > 0)) {
        if (checkpointInfo.bCheckpointPractice) {
            label = "Practice";
        }
        if (checkpointInfo.CheckpointLivesRemaining >= 0) {
            if (checkpointInfo.CheckpointLivesRemaining == 0) {
                label = "Checkpoint depleted";
            } else {
                countText = string(checkpointInfo.CheckpointLivesRemaining)
                    @ Eval(checkpointInfo.CheckpointLivesRemaining == 1, "life", "lives");
                bShowLives = true;
            }
        } else {
            countText = string(checkpointInfo.CheckpointUses);
        }
        if (checkpointInfo.bMapCheckpoint) {
            discColor = class'BTClient_Resources'.default.MapCheckpointDiscColor;
        }
    }

    C.TextSize(label, textWidth, textHeight);
    iconSize = FMax(textHeight, 18.0*scale);
    if (countText != "") {
        C.TextSize(countText, counterWidth, counterHeight);
        if (!bShowLives) {
            iconSize = FMax(iconSize, FMax(counterWidth, counterHeight) + 4.0*scale);
        }
    }
    gap = 4.0*scale;
    rowWidth = FMax(200.0*scale, iconSize + gap + textWidth) + COLUMN_PADDING_X*2*scale;
    if (bShowLives) {
        rowWidth = FMax(rowWidth, textWidth + 2.0*(FMax(iconSize, counterWidth) + gap + COLUMN_PADDING_X*scale));
    }
    rowHeight = FMax(textHeight, iconSize) + COLUMN_PADDING_Y*2*scale;
    x = (C.ClipX - rowWidth)*0.5;
    verticalInset = COLUMN_MARGIN*scale;
    iconX = x + COLUMN_PADDING_X*scale;
    iconY = drawY + (rowHeight - iconSize)*0.5 + verticalInset;

    DrawFadedWidgetLayer(C, x, drawY, rowWidth, rowHeight, 1.0);

    C.Style = 2;
    C.DrawColor = discColor;
    C.SetPos(iconX, iconY);
    C.DrawTile(Texture'CheckpointDiscIcon', iconSize, iconSize, 0, 0, 64, 64);

    C.Style = 1;
    if (bShowLives) {
        C.DrawColor = C.MakeColor(195, 230, 251, 255);
        C.SetPos(x + rowWidth - COLUMN_PADDING_X*scale - counterWidth,
            drawY + (rowHeight - counterHeight)*0.5 + verticalInset);
        C.DrawTextClipped(countText);
    } else if (countText != "") {
        counterX = iconX + (iconSize - counterWidth)*0.5;
        C.DrawColor = #0x061525FF;
        C.SetPos(counterX + 1.0, iconY + (iconSize - counterHeight)*0.5 + 1.0);
        C.DrawTextClipped(countText);
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.SetPos(counterX, iconY + (iconSize - counterHeight)*0.5);
        C.DrawTextClipped(countText);
    }
    C.DrawColor = class'HUD'.default.WhiteColor;
    C.SetPos(FMax(iconX + iconSize + gap, x + (rowWidth - textWidth)*0.5),
        drawY + (rowHeight - textHeight)*0.5 + verticalInset);
    C.DrawTextClipped(label);
    return rowHeight;
}

private function float GetHUDRecordWidth(Canvas C, float scale)
{
    local float labelWidth, labelHeight, timeWidth, timeHeight;

    C.TextSize(class'BTStaticUtils'.default.PersonalBestLabel, labelWidth, labelHeight);
    RecordTimeTextSize(C, Eval(BTConfig.bShowHUDRecordDeltas, "+00:00.000", "00:00.000"), timeWidth, timeHeight,,, scale);
    return FMin(C.ClipX - COLUMN_PADDING_X*2*scale, FMax(284.0*scale, labelWidth + timeWidth + 120.0*scale));
}

private function float DrawRecordsWidget(Canvas C, float scale, out float recordWidth)
{
    local BTClient_LevelReplication.sPersonalLevelRecords personalRecords;
    local BTClient_LevelReplication.sLevelPlayerRecord row;
    local BTClient_LevelReplication.sPodium podium;
    local float x, y, now, testFlashAlpha, referenceTime, personalReferenceTime;
    local int place, flashIndex;
    local bool bPersonalOnPodium, bOldCenter;

    now = ViewportOwner.Actor.Level.TimeSeconds;
    if (HUDRecordFlashLevel != ActiveLevel) {
        HUDRecordFlashLevel = ActiveLevel;
        bHUDRecordFlashBaselineInitialized = false;
        HUDRecordFlashBaselineAt = now + HUDRecordFlashBaselineDelay;
        ResetHUDRecordFlashTracking();
    }
    for (flashIndex = 0; flashIndex < ArrayCount(HUDRecordFlashRows); ++flashIndex) {
        HUDRecordFlashRows[flashIndex].bSeen = false;
    }
    if (!bHUDRecordFlashBaselineInitialized && now >= HUDRecordFlashBaselineAt) {
        bHUDRecordFlashBaselineInitialized = true;
    }
    if (MRI.CR.HUDTestRecordFlashUntil > now) {
        testFlashAlpha = FClamp((MRI.CR.HUDTestRecordFlashUntil - now)/HUDRecordFlashDuration, 0.0, 1.0);
    }

    bOldCenter = C.bCenter;
    C.bCenter = false;
    recordWidth = GetHUDRecordWidth(C, scale);
    x = C.ClipX - recordWidth - COLUMN_PADDING_X*scale;
    y = COLUMN_PADDING_Y*scale;

    if (ActiveLevel != none) {
        // Keep the podium and personal neighbors from the same server update.
        if (MRI.CR.PersonalLevelRecords.MapIndex == ActiveLevel.MapIndex) {
            personalRecords = MRI.CR.PersonalLevelRecords;
            podium = personalRecords.Podium;
        } else {
            podium = ActiveLevel.Podium;
        }
        if (BTConfig.bShowHUDRecordDeltas) {
            referenceTime = podium.First.RecordTime;
            personalReferenceTime = personalRecords.PersonalBest.RecordTime;
        }

        for (place = 0; place < class'BTClient_LevelReplication'.default.TopRecordPlaces; ++place) {
            switch (place) {
                case 0: row = podium.First; break;
                case 1: row = podium.Second; break;
                case 2: row = podium.Third; break;
            }
            if (row.Rank <= 0) {
                break;
            }
            bPersonalOnPodium = bPersonalOnPodium || row.RecordTime == personalRecords.PersonalBest.RecordTime;
            y = DrawHUDRecordRow(C, row, x, y, recordWidth, scale,,,,,
                GetHUDRecordGapReference(row.RecordTime, personalRecords.PersonalBest.RecordTime, referenceTime),
                FMax(TrackHUDRecordRow(row, now), testFlashAlpha));
        }

        if (!bPersonalOnPodium && personalRecords.PersonalBest.Rank > 0) {
            if (y > COLUMN_PADDING_Y*scale) {
                y += 6.0*scale;
            }
            if (BTConfig.bShowPersonalBestNeighbors && personalRecords.Better.Rank > 0) {
                y = DrawHUDRecordRow(C, personalRecords.Better, x, y, recordWidth, scale,,,,,
                    personalReferenceTime, FMax(TrackHUDRecordRow(personalRecords.Better, now), testFlashAlpha));
            }
            y = DrawHUDRecordRow(C, personalRecords.PersonalBest, x, y, recordWidth, scale, true,,,,,
                FMax(TrackHUDRecordRow(personalRecords.PersonalBest, now), testFlashAlpha));
            if (BTConfig.bShowPersonalBestNeighbors && personalRecords.Worse.Rank > 0) {
                y = DrawHUDRecordRow(C, personalRecords.Worse, x, y, recordWidth, scale,,,,,
                    personalReferenceTime, FMax(TrackHUDRecordRow(personalRecords.Worse, now), testFlashAlpha));
            }
        }
    }

    C.bCenter = bOldCenter;
    return y;
}

private function ResetHUDRecordFlashTracking()
{
    local int i;

    for (i = 0; i < ArrayCount(HUDRecordFlashRows); ++i) {
        HUDRecordFlashRows[i].bTracked = false;
        HUDRecordFlashRows[i].bSeen = false;
    }
}

private function float TrackHUDRecordRow(BTClient_LevelReplication.sLevelPlayerRecord row, float now)
{
    local sHUDRecordFlashState flashState;
    local int i, slot;
    local bool bFound;

    slot = -1;
    for (i = 0; i < ArrayCount(HUDRecordFlashRows); ++i) {
        if (HUDRecordFlashRows[i].bTracked
            && HUDRecordFlashRows[i].PlayerName == row.PlayerName
            && HUDRecordFlashRows[i].CountryCode == row.CountryCode) {
            slot = i;
            bFound = true;
            break;
        }
        if (slot < 0 && (!HUDRecordFlashRows[i].bTracked || !HUDRecordFlashRows[i].bSeen)) {
            slot = i;
        }
    }
    if (slot < 0) {
        return 0.0;
    }

    flashState = HUDRecordFlashRows[slot];
    if (!bFound) {
        flashState.PlayerName = row.PlayerName;
        flashState.CountryCode = row.CountryCode;
        flashState.RecordTime = row.RecordTime;
        flashState.FlashUntil = 0.0;
        flashState.bTracked = true;
        if (bHUDRecordFlashBaselineInitialized) {
            flashState.FlashUntil = now + HUDRecordFlashDuration;
        }
    } else if (flashState.RecordTime != row.RecordTime) {
        flashState.RecordTime = row.RecordTime;
        flashState.FlashUntil = 0.0;
        if (bHUDRecordFlashBaselineInitialized) {
            flashState.FlashUntil = now + HUDRecordFlashDuration;
        }
    }
    flashState.bSeen = true;
    HUDRecordFlashRows[slot] = flashState;

    return FClamp((flashState.FlashUntil - now)/HUDRecordFlashDuration, 0.0, 1.0);
}

private function float GetHUDRecordGapReference(float recordTime, float personalBestTime, float referenceTime)
{
    if (recordTime == personalBestTime) {
        return 0.0;
    }
    return referenceTime;
}

private function DrawTimerWidget(Canvas C)
{
    local float targetTime, timeLeft, timerX, timerY, timerWidth, timerHeight;
    local float tickDistance, tickPulse, hudScale;
    local string timeText;
    local bool bTimerStartChanged;
    local Color timeColor, tickColor;
    local byte oldStyle;
    local Font oldFont;

    bTimerStartChanged = ElapsedTimerMatchStartTime != MRI.MatchStartTime
        || ElapsedTimerClientMatchStartTime != MRI.CR.ClientMatchStartTime;
    if (!bTimerPaused || (MRI.bSoloMap && SpectatedClient.RunTimer.bStopped)
        || ElapsedTimerLevel != ActiveLevel || ElapsedTimerClient != SpectatedClient
        || bTimerStartChanged) {
        ElapsedTimerLevel = ActiveLevel;
        ElapsedTimerClient = SpectatedClient;
        ElapsedTimerMatchStartTime = MRI.MatchStartTime;
        ElapsedTimerClientMatchStartTime = MRI.CR.ClientMatchStartTime;
        ElapsedTimer = GetElapsedRecordTime();
    }

    if (BTConfig.bTimeCountDown && ActiveLevel != none) {
        targetTime = GetCountdownTargetTime();
    }
    if (targetTime > 0.0) {
        timeLeft = targetTime - ElapsedTimer;
        timeText = FormatTimeInverted(timeLeft, false, true);
        timeColor = TimePositiveColor;
        if (BTConfig.bTimeCountDown) {
            if (BTConfig.bBaseTimeLeftOnPersonal && SpectatedClient != none
                && SpectatedClient.PersonalTime > 0.0) {
                timeColor = GetFadingColor(class'BTStaticUtils'.default.PersonalBestColor);
            } else {
                timeColor = GetFadingColor(class'BTStaticUtils'.default.RacingBestTimeColor);
            }
        }
        if (timeLeft < 0.0) {
            timeColor = TimeNegativeColor;
        }
        tickDistance = Ceil(timeLeft) - timeLeft;
        tickPulse = 0.0;
        if (timeLeft <= 10.0 && timeLeft > -0.25) {
            tickPulse = FMax(0.0, 1.0 - tickDistance/0.25);
        }
        if (tickPulse > 0.0) {
            tickColor = TimeTickColor;
            timeColor.R = byte(float(timeColor.R) + (float(tickColor.R) - timeColor.R)*tickPulse);
            timeColor.G = byte(float(timeColor.G) + (float(tickColor.G) - timeColor.G)*tickPulse);
            timeColor.B = byte(float(timeColor.B) + (float(tickColor.B) - timeColor.B)*tickPulse);
        }
    } else {
        timeText = FormatTimeCompact(ElapsedTimer, false, true);
        timeColor = class'HUD'.default.WhiteColor;
    }

    hudScale = BTConfig.GetHUDScale(ViewportOwner.Actor, BTConfig.RunTimerHUDScale);
    oldStyle = C.Style;
    C.Style = 5;
    oldFont = C.Font;
    C.Font = class'BTClient_Resources'.static.GetRecordTimeFont(C, 1.5,, hudScale);
    C.TextSize(timeText, timerWidth, timerHeight);
    timerX = C.ClipX*0.5;
    timerY = C.ClipY*0.105;
    AvoidTimerMarkerArrows(
        C,
        (timerWidth + 64.0*myHUD.ResScaleX*hudScale)*0.5,
        (timerHeight + 8.0*myHUD.ResScaleY*hudScale)*0.5,
        timerX,
        timerY
    );
    C.DrawColor = WidgetTileColor;
    C.DrawColor.A = 120; // obj bg has 150
    DrawTextWithBackground(C, timeText, timeColor, timerX, timerY, hudScale, false, true);
    DrawTimerObjectiveArrow(C, timerX - timerWidth*0.5 - timerHeight*0.8, timerY, timerHeight);
    C.Font = oldFont;
    C.Style = oldStyle;

    if (BTConfig.bTimeCountDown && targetTime > 0.0 && !bTimerPaused
        && ElapsedTimer >= 0.0 && ElapsedTimer < CountdownTargetLabelLifetime) {
        DrawCountdownTargetLabel(C, timerX, timerY, timerWidth, timerHeight, hudScale);
    }
}

private function DrawTimerObjectiveArrow(Canvas C, float x, float y, float height)
{
    local HUD_Assault assaultHUD;
    local PlayerController player;
    local Actor target, cameraActor;
    local vector cameraLocation, direction, forward, right, point, center;
    local rotator cameraRotation;
    local float angle, size, thickness, step;
    local int i;
    local Color oldColor;

    player = ViewportOwner.Actor;
    assaultHUD = HUD_Assault(player.myHUD);
    if (assaultHUD == none || !assaultHUD.bShow3DArrow) {
        return;
    }

    // Keep it none, as it may have acquired a new instance.
    if (assaultHUD.OBJPointingArrow != none &&
        assaultHUD.OBJPointingArrow.DrawType != DT_None) {
        assaultHUD.OBJPointingArrow.bHidden = true;
        assaultHUD.OBJPointingArrow.SetDrawType(DT_None);
    }

    target = assaultHUD.CurrentObjective;
    if (assaultHUD.ASGRI != none && assaultHUD.ASGRI.GameObject != none
        && assaultHUD.ASGRI.GameObject.HolderPRI != player.PlayerReplicationInfo) {
        target = assaultHUD.ASGRI.GameObject;
    }
    if (target == none) {
        return;
    }
    player.PlayerCalcView(cameraActor, cameraLocation, cameraRotation);
    direction = target.Location - cameraLocation;
    direction.Z = 0.0;
    if (VSize(direction) < 1.0) {
        return;
    }
    angle = float(Normalize(rotator(direction) - cameraRotation).Yaw)*PI/32768.0;
    forward.X = Sin(angle);
    forward.Y = -Cos(angle);
    right.X = -forward.Y;
    right.Y = forward.X;
    center.X = x;
    center.Y = y;
    size = FMax(3.0, height*0.36);
    thickness = FMax(1.0, height*0.10);
    oldColor = C.DrawColor;
    C.DrawColor.R = 158;
    C.DrawColor.G = 218;
    C.DrawColor.B = 230;
    C.DrawColor.A = 235;
    for (i = 0; i <= 6; ++i) {
        step = float(i)/6.0;
        point = center + forward*(size*(1.0 - 1.65*step));
        C.SetPos(point.X - thickness*0.5, point.Y - thickness*0.5);
        C.DrawTile(Texture'Engine.WhiteTexture', thickness, thickness, 0, 0, 1, 1);
        if (i <= 3) {
            C.SetPos(point.X + right.X*size*step - thickness*0.5, point.Y + right.Y*size*step - thickness*0.5);
            C.DrawTile(Texture'Engine.WhiteTexture', thickness, thickness, 0, 0, 1, 1);
            C.SetPos(point.X - right.X*size*step - thickness*0.5, point.Y - right.Y*size*step - thickness*0.5);
            C.DrawTile(Texture'Engine.WhiteTexture', thickness, thickness, 0, 0, 1, 1);
        }
    }
    C.DrawColor = oldColor;
}

private function DrawCountdownTargetLabel(Canvas C, float timerX, float timerY, float timerWidth, float timerHeight, float hudScale)
{
    local Color labelColor, oldDrawColor;
    local float elapsed, fade, flash, labelX, labelY, labelWidth, labelHeight;
    local float bodyX, bodyY, bodyWidth, bodyHeight, paddingX, paddingY;
    local float arrowPitch, arrowGap, arrowX, arrowY;
    local bool bLabelBelowTimer;
    local float oldCurX, oldCurY, oldCurYL;
    local Font oldFont;
    local byte oldStyle;
    local string labelText;

    elapsed = ElapsedTimer;
    if (BTConfig.bBaseTimeLeftOnPersonal && SpectatedClient != none
        && SpectatedClient.PersonalTime > 0.0) {
        labelText = class'BTStaticUtils'.default.PersonalBestLabel;
        labelColor = class'BTStaticUtils'.default.PersonalBestColor;
    } else {
        labelText = "Best Time";
        labelColor = class'BTStaticUtils'.default.RacingBestTimeColor;
    }

    fade = FMax(0.0, 1.0 - elapsed/CountdownTargetLabelLifetime);
    flash = FMax(0.0, 1.0 - elapsed/CountdownTargetLabelFlashDuration);
    labelColor.R = byte(float(labelColor.R) + (255.0 - labelColor.R)*flash);
    labelColor.G = byte(float(labelColor.G) + (255.0 - labelColor.G)*flash);
    labelColor.B = byte(float(labelColor.B) + (255.0 - labelColor.B)*flash);
    labelColor.A = byte(float(labelColor.A)*fade);

    oldFont = C.Font;
    oldDrawColor = C.DrawColor;
    oldStyle = C.Style;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldCurYL = C.CurYL;
    C.Font = class'BTClient_Resources'.static.GetScaledHUDTextFont(C, myHUD.GetMediumFont(C.ClipX*0.35), hudScale);
    C.TextSize(labelText, labelWidth, labelHeight);

    paddingX = 4.0*myHUD.ResScaleX*hudScale;
    paddingY = 1.5*myHUD.ResScaleY*hudScale;
    arrowPitch = FMax(1.0, Round(labelHeight*0.085));
    arrowGap = FMax(3.0, 5.0*myHUD.ResScaleX*hudScale);
    arrowX = timerX + timerWidth*0.5 + arrowGap + 2.0*arrowPitch;
    arrowY = timerY;
    labelX = arrowX + 2.0*arrowPitch + arrowGap;
    labelY = timerY - labelHeight*0.5;
    bodyX = arrowX - 2.0*arrowPitch - paddingX;
    if (labelX + labelWidth + paddingX > C.ClipX - 2.0*arrowGap) {
        bLabelBelowTimer = true;
        labelX = timerX - labelWidth*0.5;
        labelY = timerY + timerHeight*0.5 + 2.0*arrowGap + 4.0*arrowPitch;
        bodyX = labelX - paddingX;
        arrowX = timerX;
        arrowY = labelY - paddingY - 2.0*arrowPitch;
    }

    bodyY = labelY - paddingY;
    bodyWidth = labelX + labelWidth + paddingX - bodyX;
    bodyHeight = labelHeight + paddingY*2.0;

    DrawModernTimerBackdrop(C, bodyX, bodyY, bodyWidth, bodyHeight, fade, flash);

    C.DrawColor = labelColor;
    DrawMovementArrow(C, Round(arrowX), Round(arrowY), arrowPitch, !bLabelBelowTimer, false, 1.0);

    labelX = Round(labelX);
    labelY = Round(labelY);
    C.DrawColor = class'HUD'.default.BlackColor;
    C.DrawColor.A = labelColor.A;
    C.SetPos(labelX + 1.0, labelY + 1.0);
    C.DrawTextClipped(labelText, false);
    C.DrawColor = labelColor;
    C.SetPos(labelX, labelY);
    C.DrawTextClipped(labelText, false);
    C.Font = oldFont;
    C.DrawColor = oldDrawColor;
    C.Style = oldStyle;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.CurYL = oldCurYL;
}

private function AvoidTimerMarkerArrows(
    Canvas C,
    float halfWidth,
    float halfHeight,
    out float timerX,
    out float timerY)
{
    local int i;
    local vector arrow;
    local float leftX, rightX, belowY, gap;
    local bool bCanMoveLeft, bCanMoveRight;

    leftX = timerX;
    rightX = timerX;
    belowY = timerY;
    gap = 4.0*myHUD.ResScaleX;
    for (i = 0; i < MarkerArrowRects.Length; ++i) {
        arrow = MarkerArrowRects[i];
        if (timerX - halfWidth >= arrow.X + arrow.Z || timerX + halfWidth <= arrow.X) {
            continue;
        }
        belowY = FMax(belowY, arrow.Y + arrow.Z + halfHeight + gap);
        if (timerY - halfHeight < arrow.Y + arrow.Z && timerY + halfHeight > arrow.Y) {
            leftX = FMin(leftX, arrow.X - halfWidth - gap);
            rightX = FMax(rightX, arrow.X + arrow.Z + halfWidth + gap);
        }
    }
    if (leftX == timerX) {
        return;
    }

    bCanMoveLeft = leftX >= halfWidth
        && !TimerWidgetOverlapsMarkerArrow(leftX, timerY, halfWidth, halfHeight);
    bCanMoveRight = rightX <= C.ClipX - halfWidth
        && !TimerWidgetOverlapsMarkerArrow(rightX, timerY, halfWidth, halfHeight);
    if (bCanMoveLeft && (!bCanMoveRight || timerX - leftX <= rightX - timerX)) {
        timerX = leftX;
    } else if (bCanMoveRight) {
        timerX = rightX;
    } else {
        timerY = belowY;
    }
}

private function bool TimerWidgetOverlapsMarkerArrow(
    float timerX,
    float timerY,
    float halfWidth,
    float halfHeight)
{
    local int i;
    local vector arrowBounds;

    for (i = 0; i < MarkerArrowRects.Length; ++i) {
        arrowBounds = MarkerArrowRects[i];
        if (timerX - halfWidth < arrowBounds.X + arrowBounds.Z
            && timerX + halfWidth > arrowBounds.X
            && timerY - halfHeight < arrowBounds.Y + arrowBounds.Z
            && timerY + halfHeight > arrowBounds.Y) {
            return true;
        }
    }
    return false;
}

private function UpdateCountdownTickEvent()
{
    local float targetTime, timeLeft;
    local int tickSecond;
    local Actor viewTarget;
    local PlayerController player;

    if (!BTConfig.bTimeCountDown
        || MRI.RecordState != RS_Active || ActiveLevel == none
        || (MRI.bSoloMap && SpectatedClient == none)) {
        ResetCountdownTickEvent();
        return;
    }

    targetTime = GetCountdownTargetTime();
    if (targetTime <= 0.0) {
        ResetCountdownTickEvent();
        return;
    }

    if (CountdownTickLevel != ActiveLevel || CountdownTickClient != SpectatedClient
        || LastCountdownTargetTime != targetTime) {
        CountdownTickLevel = ActiveLevel;
        CountdownTickClient = SpectatedClient;
        LastCountdownTargetTime = targetTime;
        bHasCountdownTickSecond = false;
    }

    player = ViewportOwner.Actor;
    bTimerPaused = player == none;
    if (player != none) {
        bTimerPaused = player.IsInState('GameEnded') || player.IsInState('RoundEnded');
    }
    if (MRI.bSoloMap && (SpectatedClient == none || SpectatedClient.RunTimer.bStopped)) {
        bTimerPaused = true;
    }
    if (bTimerPaused) {
        return;
    }

    timeLeft = targetTime - GetElapsedRecordTime();
    tickSecond = Ceil(timeLeft);
    if (!bHasCountdownTickSecond || timeLeft > LastCountdownTimeLeft + 0.5) {
        LastCountdownTickSecond = tickSecond;
        LastCountdownTimeLeft = timeLeft;
        bHasCountdownTickSecond = true;
        return;
    }

    LastCountdownTimeLeft = timeLeft;
    if (tickSecond >= LastCountdownTickSecond) {
        return;
    }
    LastCountdownTickSecond = tickSecond;

    if (!BTConfig.bPlayTickSounds || timeLeft <= -0.91 || timeLeft > 10.0) {
        return;
    }

    viewTarget = ViewportOwner.Actor.ViewTarget;
    if (viewTarget == none) {
        return;
    }
    if (CountdownSoundLevel != MRI.Level) {
        CountdownSoundLevel = MRI.Level;
        bHasCountdownSoundTime = false;
    }
    if (bHasCountdownSoundTime && MRI.Level.TimeSeconds >= LastCountdownSoundTime
        && MRI.Level.TimeSeconds - LastCountdownSoundTime < 0.75) {
        return;
    }

    LastCountdownSoundTime = MRI.Level.TimeSeconds;
    bHasCountdownSoundTime = true;
    if (timeLeft < 0.21) {
        viewTarget.PlayOwnedSound(Class'BTClient_Resources'.default.LastTickSound, SLOT_Interact, 255);
    } else {
        viewTarget.PlayOwnedSound(Class'BTClient_Resources'.default.TickSound, SLOT_Interact, 255);
    }
}

private function ResetCountdownTickEvent()
{
    bHasCountdownTickSecond = false;
    LastCountdownTargetTime = 0.0;
    LastCountdownTimeLeft = 0.0;
    CountdownTickLevel = none;
    CountdownTickClient = none;
}

private function float DrawHUDRecordRow(
    Canvas C,
    BTClient_LevelReplication.sLevelPlayerRecord row,
    float x,
    float y,
    float width,
    float scale,
    optional bool bPersonalBest,
    optional Texture flag,
    optional bool bGhost,
    optional bool bViewedGhost,
    optional float referenceTime,
    optional float flashAlpha)
{
    local string rankText, playerName, timeText;
    local float rankWidth, textHeight, timeWidth, timeHeight, height;
    local float flagWidth, flagHeight, nameX, timeX, iconRight, iconSize, medalWidth, medalHeight, ghostSize;
    local bool bShowGhostIcon, bShowCheckpointIcon, bGhostInFlagSlot;
    local Color timeColor, nameColor;

    rankText = string(row.Rank);
    playerName = row.PlayerName;
    timeColor = class'BTStaticUtils'.static.GetHUDRecordTimeColor(row.Rank, row.bCheckpointTime, bPersonalBest);
    if (referenceTime > 0.0 && row.Rank > 1 && !bPersonalBest && row.RecordTime != referenceTime) {
        if (row.RecordTime < referenceTime) {
            timeText = "-" $ FormatTimeCompact(referenceTime - row.RecordTime);
            timeColor = class'BTStaticUtils'.default.RecordDeltaFasterColor;
        } else {
            timeText = "+" $ FormatTimeCompact(row.RecordTime - referenceTime);
            timeColor = class'BTStaticUtils'.default.RecordDeltaSlowerColor;
        }
    } else {
        timeText = FormatTimeCompact(row.RecordTime);
    }
    C.TextSize("00", rankWidth, textHeight);
    RecordTimeTextSize(C, timeText, timeWidth, timeHeight,,, scale);
    height = FMax(textHeight, timeHeight) + 8.0*scale;
    iconSize = FMax(textHeight, 12.0*scale);
    iconRight = x + width - 8.0*scale;
    bGhostInFlagSlot = bGhost && !BTConfig.bShowRecordIcons;
    bShowGhostIcon = BTConfig.bShowRecordIcons && (bGhost || row.bHasGhost);
    bShowCheckpointIcon = BTConfig.bShowRecordIcons && row.bCheckpointTime;
    timeX = iconRight - timeWidth;
    if (BTConfig.bShowRecordIcons) {
        timeX -= iconSize + 11.0*scale;
        medalHeight = FMin(iconSize*0.78, height - 2.0*scale);
        medalWidth = medalHeight*3.75 + 2.0*scale;
        // Reserve a full stack and both indicators so every row shares the same time column.
        timeX -= medalWidth;
    }
    nameColor = class'HUD'.default.WhiteColor;
    if (bPersonalBest) {
        playerName = class'BTStaticUtils'.default.PersonalBestLabel;
        nameColor = class'BTStaticUtils'.default.PersonalBestColor;
    }

    DrawElementTile(C, x, y, width - COLUMN_PADDING_X*2, height - COLUMN_PADDING_Y*2);
    if (flashAlpha > 0.0) {
        C.Style = 5;
        C.DrawColor = RecordRowFlashColor;
        C.DrawColor.A = byte(72.0*flashAlpha);
        C.SetPos(x, y);
        C.DrawTile(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);
        C.Style = 1;
    }
    C.DrawColor = #0xBBD2E4FF;
    if (bViewedGhost) {
        C.DrawColor = #0x2CCF9AFF;
    }
    C.SetPos(Round(x + 8.0*scale), Round(y + (height - textHeight)*0.5));
    C.DrawTextClipped(rankText);

    C.TextSize(rankText, flagWidth, flagHeight);
    nameX = x + 15.0*scale + FMax(rankWidth, flagWidth);
    class'BTClient_CountryFlags'.static.GetCountryFlagSize(textHeight/scale, flagWidth, flagHeight);
    flagWidth *= scale;
    flagHeight *= scale;
    if (bGhostInFlagSlot) {
        ghostSize = FMin(iconSize, flagWidth);
        class'BTStaticUtils'.static.DrawRecordIndicators(
            C, nameX + (flagWidth + ghostSize)*0.5, y + (height - ghostSize)*0.5, ghostSize, true, false);
    } else if (!bPersonalBest) {
        if (flag == none) {
            flag = GetHUDRecordFlag(row.CountryCode);
        }
        if (flag != none) {
            C.DrawColor = class'HUD'.default.WhiteColor;
            C.SetPos(nameX, y + (height - flagHeight)*0.5);
            C.DrawTile(flag, flagWidth, flagHeight, 0, 0, 128, 96);
        }
    }
    nameX += flagWidth + 6.0*scale;
    playerName = class'BTStaticUtils'.static.FitMessageText(C, playerName, timeX - nameX - 6.0*scale,, bPersonalBest);
    C.DrawColor = nameColor;
    C.SetPos(Round(nameX), Round(y + (height - textHeight)*0.5));
    C.DrawTextClipped(playerName);
    DrawRecordTimeText(C, timeX, y + (height - timeHeight)*0.5 + scale, timeText, timeColor, 0.0, 0.0, false, false, scale);

    if (BTConfig.bShowRecordIcons && row.MedalMask != 0) {
        medalWidth = class'BTStaticUtils'.static.GetCompactMedalWidth(row.MedalMask, medalHeight);
        class'BTStaticUtils'.static.DrawRecordMedals(
            C,
            row.MedalMask,
            iconRight - medalWidth,
            y + (height - medalHeight)*0.5,
            medalWidth,
            medalHeight,
            class'HUD'.default.WhiteColor,
            0,
            true);
        iconRight -= medalWidth;
    }
    if (bShowGhostIcon || bShowCheckpointIcon) {
        class'BTStaticUtils'.static.DrawRecordIndicators(
            C,
            iconRight,
            y + (height - iconSize)*0.5,
            iconSize,
            bShowGhostIcon,
            bShowCheckpointIcon);
    }

    return y + height + COLUMN_PADDING_Y*scale;
}

private function Texture GetHUDRecordFlag(string countryCode)
{
    local int i;
    local sHUDRecordFlag entry;

    if (countryCode == "") {
        return none;
    }
    for (i = 0; i < HUDRecordFlags.Length; ++i) {
        if (HUDRecordFlags[i].CountryCode == countryCode) {
            return HUDRecordFlags[i].Flag;
        }
    }

    entry.CountryCode = countryCode;
    entry.Flag = class'BTClient_CountryFlags'.static.LoadCountryFlag(countryCode);
    HUDRecordFlags.Length = i + 1;
    HUDRecordFlags[i] = entry;
    return entry.Flag;
}

private function float GetElapsedRecordTime()
{
    if (MRI.bSoloMap || BTClient_GhostReplication(SpectatedClient) != none) {
        return MRI.CR.GetRunTimerElapsed(SpectatedClient);
    }
    return FMax(0, MRI.Level.TimeSeconds - (MRI.MatchStartTime - MRI.CR.ClientMatchStartTime));
}

static final function RecordTimeTextSize(
    Canvas C,
    string text,
    out float width,
    out float height,
    optional float ResolutionScale,
    optional bool bBold,
    optional float hudScale)
{
    RecordTimeTextSizeInternal(C, text, width, height, ResolutionScale, bBold, false, hudScale);
}

static final function MenuRecordTimeTextSize(
    Canvas C,
    string text,
    out float width,
    out float height,
    optional float ResolutionScale,
    optional bool bBold
)
{
    RecordTimeTextSizeInternal(C, text, width, height, ResolutionScale, bBold, true, 1.0);
}

private static final function RecordTimeTextSizeInternal(
    Canvas C,
    string text,
    out float width,
    out float height,
    float ResolutionScale,
    bool bBold,
    bool bUseMenuFont,
    float hudScale)
{
    local Font oldFont;
    local float oldCurX, oldCurY, oldCurYL;

    oldFont = C.Font;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldCurYL = C.CurYL;
    if (bUseMenuFont) {
        C.Font = class'BTClient_Resources'.static.GetMenuRecordTimeFont(C, ResolutionScale, bBold);
        C.StrLen(text, width, height);
    } else {
        C.Font = class'BTClient_Resources'.static.GetRecordTimeFont(C, ResolutionScale, bBold, hudScale);
        C.TextSize(text, width, height);
    }
    C.Font = oldFont;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.CurYL = oldCurYL;
}

private static final function bool UsesShimmeringTimerAtlas(Font font)
{
    return font != none && (font.Name == 'BTTimerFont24' || font.Name == 'BTTimerFont29');
}

static final function DrawRecordTimeText(
    Canvas C,
    float X,
    float Y,
    string text,
    Color textColor,
    optional float clipWidth,
    optional float ResolutionScale,
    optional bool bBold,
    optional bool bKeepSubpixelPosition,
    optional float hudScale)
{
    DrawRecordTimeTextInternal(
        C, X, Y, text, textColor, clipWidth, ResolutionScale, bBold, bKeepSubpixelPosition, false, hudScale
    );
}

static final function DrawMenuRecordTimeText(
    Canvas C,
    float X,
    float Y,
    string text,
    Color textColor,
    optional float clipWidth,
    optional float ResolutionScale,
    optional bool bBold,
    optional bool bKeepSubpixelPosition
)
{
    DrawRecordTimeTextInternal(
        C, X, Y, text, textColor, clipWidth, ResolutionScale, bBold, bKeepSubpixelPosition, true, 1.0
    );
}

static final function DrawMenuRecordTimeDelta(Canvas C, float timeEndX, float right, float y, float height, float delta)
{
    local float x, availableWidth, textWidth, textHeight;
    local string text;
    local Color tint;

    x = Round(timeEndX + 4.0);
    availableWidth = FMin(C.ClipX, right) - x;
    if (delta == 0.0 || availableWidth <= 0.0) {
        return;
    }

    text = Eval(delta < 0.0, "(-", "(+") $ FormatTimeCompact(Abs(delta), true) $ ")";
    MenuRecordTimeTextSize(C, text, textWidth, textHeight);
    if (textWidth <= availableWidth) {
        if (delta < 0.0) {
            tint = class'BTStaticUtils'.default.RecordDeltaFasterColor;
        } else {
            tint = class'BTStaticUtils'.default.RecordDeltaSlowerColor;
        }
        DrawMenuRecordTimeText(C, x, y + (height - textHeight)*0.5, text, tint, availableWidth);
    }
}

private static final function DrawRecordTimeTextInternal(
    Canvas C,
    float X,
    float Y,
    string text,
    Color textColor,
    float clipWidth,
    float ResolutionScale,
    bool bBold,
    bool bKeepSubpixelPosition,
    bool bUseMenuFont,
    float hudScale)
{
    local Font oldFont;
    local Color oldDrawColor;
    local float oldClipX, oldCurX, oldCurY, oldCurYL, drawX, drawY;
    local bool oldNoSmooth;

    oldFont = C.Font;
    oldDrawColor = C.DrawColor;
    oldNoSmooth = C.bNoSmooth;
    oldClipX = C.ClipX;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldCurYL = C.CurYL;
    if (bUseMenuFont) {
        C.Font = class'BTClient_Resources'.static.GetMenuRecordTimeFont(C, ResolutionScale, bBold);
    } else {
        C.Font = class'BTClient_Resources'.static.GetRecordTimeFont(C, ResolutionScale, bBold, hudScale);
    }
    if (UsesShimmeringTimerAtlas(C.Font)) {
        C.bNoSmooth = true;
    }
    C.DrawColor = textColor;
    if( clipWidth > 0 )
        C.ClipX = FMin(oldClipX, X + clipWidth);
    drawX = X;
    drawY = Y;
    // Static bitmap text can shimmer when its atlas origin lands between screen pixels.
    if (!bKeepSubpixelPosition) {
        drawX = Round(drawX);
        drawY = Round(drawY);
    }
    C.SetPos(drawX, drawY);
    C.DrawTextClipped(text, false);
    C.Font = oldFont;
    C.DrawColor = oldDrawColor;
    C.bNoSmooth = oldNoSmooth;
    C.ClipX = oldClipX;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.CurYL = oldCurYL;
}

private function BTClient_LevelReplication GetCurrentLevel()
{
    if( SpectatedClient == none )
    {
        return MRI.MapLevel;
    }

    if( SpectatedClient.PlayingLevel != none )
    {
        return SpectatedClient.PlayingLevel;
    }
    return MRI.MapLevel;
}

private function float GetTopTime()
{
    if( ActiveLevel == none )
        return 0.00;

    return ActiveLevel.TopTime;
}

private function float GetCountdownTargetTime()
{
    if (BTConfig.bBaseTimeLeftOnPersonal) {
        if (SpectatedClient != none && SpectatedClient.PersonalTime > 0.0) {
            return SpectatedClient.PersonalTime;
        }
        return 0.0;
    }
    return GetTopTime();
}

private function float GetTimeLeft()
{
    local float targetTime;

    targetTime = GetCountdownTargetTime();
    if (targetTime <= 0.0) {
        targetTime = GetTopTime();
    }

    if (MRI.bSoloMap) {
        return targetTime - GetElapsedRecordTime();
    }
    return targetTime - (MRI.Level.TimeSeconds - (MRI.MatchStartTime - MRI.CR.ClientMatchStartTime));
}

// Enhanced copy of HUD_Assault.uc
static final function DrawFadedWidgetLayer(
    Canvas C,
    float x,
    float y,
    float width,
    float height,
    float opacity)
{
    local byte oldStyle;

    oldStyle = C.Style;
    C.Style = 5;
    C.DrawColor = default.WidgetTileColor;
    C.DrawColor.A = byte(120.0*opacity);
    DrawFadedBackdrop(C, x, y, width, height);
    C.Style = oldStyle;
}

private static function DrawFadedBackdrop(Canvas C, float x, float y, float width, float height)
{
    C.SetPos(x, y);
    C.DrawTile(Texture'HudContent.Generic.HUD', width, height, 168, 211, 166, 44);
}

private static function DrawModernTimerBackdrop(
    Canvas C,
    float x,
    float y,
    float width,
    float height,
    float opacity,
    optional float flash)
{
    local byte oldStyle;
    local Color oldColor;

    if (width <= 0.0 || height <= 0.0 || opacity <= 0.0) {
        return;
    }

    oldStyle = C.Style;
    oldColor = C.DrawColor;
    C.Style = 5;
    C.DrawColor = #0x000000FF;
    C.DrawColor.A = byte((60.0 + 18.0*flash)*opacity);
    C.SetPos(x, y);
    C.DrawTile(Texture'TimerBackdropGradient', width, height, 0.0, 0.0, 512.0, 64.0);

    C.DrawColor = oldColor;
    C.Style = oldStyle;
}

private function DrawTextWithBackground(
    Canvas C,
    string Text,
    Color TextColor,
    float XO,
    float YO,
    float hudScale,
    optional bool bAvoidMarkerArrows,
    optional bool bModernBackdrop,
    optional float modernBackdropOpacity)
{
    local float XL, YL, XL2, YL2;
    local float textX, textY, backdropOpacity;
    local bool oldNoSmooth;

    oldNoSmooth = C.bNoSmooth;
    if (UsesShimmeringTimerAtlas(C.Font)) {
        C.bNoSmooth = true;
    }
    C.TextSize( Text, XL, YL );

    XL2 = XL + 64.0*myHUD.ResScaleX*hudScale;
    YL2 = YL + 8.0*myHUD.ResScaleY*hudScale;
    if (bAvoidMarkerArrows) {
        AvoidTimerMarkerArrows(C, XL2*0.5, YL2*0.5, XO, YO);
    }
    textX = Round(XO - XL*0.5);
    textY = Round(YO - YL*0.5);

    if (bModernBackdrop) {
        backdropOpacity = FClamp(modernBackdropOpacity, 0.0, 1.0);
        if (modernBackdropOpacity <= 0.0) {
            backdropOpacity = 1.0;
        }
        DrawModernTimerBackdrop(C, XO - XL2*0.5, YO - YL2*0.5, XL2, YL2, backdropOpacity);
    } else {
        DrawFadedBackdrop(C, XO - XL2*0.5, YO - YL2*0.5, XL2, YL2);
    }

    C.DrawColor = Class'HUD'.default.BlackColor;
    C.DrawColor.A = TextColor.A;
    C.SetPos(textX + 1.0, textY + 1.0);
    C.DrawTextClipped( Text, false );
    C.CurX -= 1;
    C.CurY -= 1;
    C.DrawColor = TextColor;
    C.SetPos(textX, textY);
    C.DrawTextClipped( Text, false );
    C.bNoSmooth = oldNoSmooth;
}

// Match the sign convention used by the race timer and record deltas.
static final function string FormatTimeInverted(float time, optional bool forceFull, optional bool bLive)
{
    if (time >= 0.0) {
        return "-" $ FormatTime(time, forceFull, bLive);
    }

    return "+" $ FormatTime(-time, forceFull, bLive);
}

static final function string FormatTime(float time, optional bool forceFull, optional bool bLive)
{
    return FormatTimeFields(time, forceFull || class'BTClient_Config'.static.FindSavedData().bDisplayFullTime, false, bLive);
}

static final function string StrlNoMS( int time )
{
    local string HourString, MinuteString, SecondString, Output;
    local int Minutes, Hours, Seconds;

    Seconds = Abs(time);
    Minutes = Seconds / 60;
    Hours   = Minutes / 60;
    Seconds = Seconds - (Minutes * 60);
    Minutes = Minutes - (Hours * 60);

    if (Seconds < 10)
        SecondString = "0"$Seconds;
    else
        SecondString = string(Seconds);

    if (Minutes < 10)
        MinuteString = "0"$Minutes;
    else
        MinuteString = string(Minutes);

    if (Hours < 10)
        HourString = "0"$Hours;
    else
        HourString = string(Hours);

    if( Class'BTClient_Config'.static.FindSavedData().bDisplayFullTime )
    {
        if( time < 0 )
            return "-"$HourString$":"$MinuteString$":"$SecondString;
        else return HourString$":"$MinuteString$":"$SecondString;
    }
    else
    {
        if( Hours != 0 )
            Output = HourString$":";

        // Commented out, let's always display the "00:" as that immediately signals this a timer.
        // if( Minutes != 0 )
            Output $= MinuteString$":";

        if( time < 0 )
            return "-"$Output$SecondString;
        else return Output$SecondString;
    }
}

static final function string FormatTimeCompact(float time, optional bool filterMinutePart, optional bool bLive)
{
    return FormatTimeFields(time, false, filterMinutePart, bLive);
}

private static function string FormatTimeFields(float time, bool bFull, bool bFilterMinutes, bool bLive)
{
    local float magnitude;
    local int ticks, wholeSeconds, hours, minutes, seconds, fraction;
    local string output;

    magnitude = Abs(time);
    if (bLive) {
        ticks = int(magnitude*100.0);
        wholeSeconds = ticks/100;
        fraction = ticks % 100;
    } else {
        wholeSeconds = int(magnitude);
        // Rounding preserves the last digit of stored hundredths and float differences.
        fraction = Round((magnitude - wholeSeconds)*1000.0);
        if (fraction == 1000) {
            ++wholeSeconds;
            fraction = 0;
        }
    }

    hours = wholeSeconds/3600;
    minutes = (wholeSeconds/60) % 60;
    seconds = wholeSeconds % 60;
    if (time < 0.0) {
        output = "-";
    }
    if (bFull || hours > 0) {
        if (hours < 10) {
            output $= "0";
        }
        output $= string(hours) $ ":";
    }
    if (bFull || hours > 0 || minutes > 0 || !bFilterMinutes) {
        output $= Right("0" $ string(minutes), 2) $ ":";
    }

    output $= Right("0" $ string(seconds), 2) $ ".";
    if (bLive) {
        return output $ Right("0" $ string(fraction), 2);
    }

    return output $ Right("00" $ string(fraction), 3);
}

static final function string UnixDateToString(int timestamp)
{
    local int date[3];

    if (timestamp == 0) {
        return "N/A";
    }

    class'BTUnixTime'.static.ToDate(timestamp, date[2], date[1], date[0]);
    return FixDate(date);
}

private static function string FixDate( int Date[3] )
{
    local string dayText, monthName;

    if( Date[0] <= 0 || Date[1] < 1 || Date[1] > 12 || Date[2] <= 0 )
        return "N/A";

    switch( Date[1] )
    {
        case 1: monthName = "jan"; break;
        case 2: monthName = "feb"; break;
        case 3: monthName = "mar"; break;
        case 4: monthName = "apr"; break;
        case 5: monthName = "may"; break;
        case 6: monthName = "jun"; break;
        case 7: monthName = "jul"; break;
        case 8: monthName = "aug"; break;
        case 9: monthName = "sep"; break;
        case 10: monthName = "oct"; break;
        case 11: monthName = "nov"; break;
        case 12: monthName = "dec"; break;
    }

    if( Date[0] < 10 )
        dayText = "0" $ string(Date[0]);
    else dayText = string(Date[0]);

    return dayText $ " " $ monthName $ " " $ string(Date[2]);
}

#include classes/BTColorHashUtil.uci
#include classes/BTColorStripUtil.uci
#include classes/BTStringColorUtils.uci
#include classes/BTStringDecimalUtil.uci

defaultproperties
{
    begin object class=TexRotator name=oMarkerArrow
        Material=Texture'AS_FX_TX.HUD.Objective_Primary_Indicator'
        UOffset=64
        VOffset=64
    end object
    MarkerArrow=oMarkerArrow

    WidgetTileColor=(B=18,G=12,R=12,A=255)
    RecordRowFlashColor=(R=88,G=188,B=220,A=255)

    PositiveColor=(R=25,G=204,B=25,A=255)
    TimePositiveColor=(R=66,G=210,B=66,A=255)

    NegativeColor=(R=204,G=25,B=25,A=255)
    TimeNegativeColor=(R=210,G=66,B=66,A=255)

    CheckColor=(R=99,G=80,B=223,A=255)
    TimeCheckColor=(R=99,G=80,B=223,A=255)

    TimeTickColor=(R=255,G=255,B=0,A=255)
    TimePrimaryColor=(R=204,G=204,B=25,A=255)

    YOffsetScale=0.6
    BackgroundTexture=Texture'BTScoreBoardBG'

    bVisible=True
    bRequiresTick=True

    RankingKeyMsg="Escape/%KEY%"
    RankingHideMsg="to show/hide this"
}
