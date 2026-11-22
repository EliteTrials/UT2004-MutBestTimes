//==============================================================================
// Copyright (C) 2005-2026 Eliot and .:..:. All Rights Reserved.
//
// This class handles the widgets on the HUD, the F12 tables and any interaction with BTimes.
//==============================================================================
class BTClient_Interaction extends Interaction;

const BTClientBuildRevision = 9;

#exec obj load file="UT2003Fonts.utx"
#exec obj load file="Textures/ClientBTimes.utx" package="ClientBTimesVX"
#exec obj load file="Textures/CountryFlagsUT2K4.utx" package="ClientBTimesVX" group="CountryFlags"
// Not localized so that changes will take affect for everyone, if a new version changes these...
// Besides i'm not gonna write them for all languages anyway?
var private const
    string
    RecordTimeMsg,
    RecordHolderMsg,
    RecordTimeLeftMsg,
    RecordEmptyMsg,
    RecordHubMsg,
    RecordTimeElapsed,
    RankingHideMsg;

var private string
    RankingKeyMsg,
    OldKey;

var private BTClient_MutatorReplicationInfo     MRI;                                // Set by BTClient_MutatorReplicationInfo
var private HUD                                 myHUD;
var private BTClient_Config                     BTConfig;                            // Object to Config, set on Initialized()
var private BTClient_ClientReplication          SpectatedClient;                    // Set by PostRender(), used for showing the record timer of other players...
var private BTClient_LevelReplication           ActiveLevel;
var private BTClient_LevelReplication           LocalPlayingLevel;
var private float                               LevelEntryNoticeUntil, NextUseKeyLookup;
var private string                              LevelUseKey;
var private UT2K4Tab_PlayerLoginControls        LocalGamePanel;

var private array<Pickup> KeyPickupsList;

var private Color
    WidgetTileColor;

var private Color
    PositiveColor,
    NegativeColor,
    CheckColor;

var private Color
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
    LastTime,
    DrawnTimer;

var private bool bTimerPaused, bSoundTicking;

var private const Texture BackgroundTexture;
var private const TexRotator MarkerArrow;

var private bool bTimeViewTarget;

// DODGEPERK DATA
var private Actor LastBase;
var private Actor.EPhysics LastPhysicsState;
var private Actor.EDoubleClickDir LastDoubleClickDir;
var private float LastDodgeTime;
var private float LastLandedTime;
var private float LastPerformedDodgeTime;
var private bool bPerformedDodge;
var private bool bPreDodgeReady;
var private bool bDodgeReady;
var private bool bPromodeWasPerformed;

// SHOOTPERK DATA
var private float PreFireTime, NextFireTime;
var private bool bFireReady, bCanFire;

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

exec function TradeMoney( string playerName, int amount )
{
    BT( "TradeMoney" @ playerName @ amount );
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

exec function ShowBestTimes()
{
    local string FPage;

    FPage = MRI.RankingPage;
    if( FPage != "" )
    {
        if( InStr( FPage, "http://" ) != -1 )
        {
            ConsoleCommand( "EndFullScreen" );
            ConsoleCommand( "open"@FPage );
            return;
        }

        FPage = "http://"$FPage;
        ConsoleCommand( "EndFullScreen" );
        ConsoleCommand( "open"@FPage );
    }
    else SendConsoleMessage( "Sorry ShowBestTimes is not available on this server!" );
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

exec function RemoveCheckpoint()
{
    BT( "RemoveCheckpoint" );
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

exec function SpeedRun()
{
    BTConfig.bUseAltTimer = !BTConfig.bUseAltTimer;
    SendConsoleMessage( "SpeedRun:"$BTConfig.bUseAltTimer );
    BTConfig.SaveConfig();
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

function bool KeyEvent( out EInputKey Key, out EInputAction Action, float Delta )
{
    // Wait until the game's state is completely replicated.
    if( MRI == none || MRI.CR == none )
        return false;

    if( Action == IST_Press )
    {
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
            BTConfig.ScreenFontSize = Min( ++ BTConfig.ScreenFontSize, 6 );
            return true;
        }
        else if( Key == IK_GreyMinus )
        {
            BTConfig.ScreenFontSize = Max( -- BTConfig.ScreenFontSize, -5 );
            return true;
        }
    }
    return false;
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

    if (MRI.CR.CPRI != none && MRI.CR.CPRI.IsNearCheckpoint(ViewportOwner.Actor.Pawn)) {
        RemoveCheckpoint();
        return true;
    }

    // The server respawns the player at their checkpoint when one is active.
    ViewportOwner.Actor.ConsoleCommand("Suicide");
    return true;
}

private function bool TryOpenUseMenu(EInputKey key)
{
    local PlayerController player;
    local BTLevelPod levelPod;
    local string keyName;

    player = ViewportOwner.Actor;
    if (player.Pawn == none || player.Pawn.Health <= 0) {
        return false;
    }

    keyName = player.ConsoleCommand("KEYNAME" @ int(key));
    if (keyName == "" || !(player.ConsoleCommand("KEYBINDING" @ keyName) ~= "Use")) {
        return false;
    }

    // Check manually, because bCanUse might be set to false, thus those actors cannot receive its UsedBy event.

    if (MRI.CR.CPRI != none && MRI.CR.CPRI.IsNearCheckpointHistory(player.Pawn)) {
        MRI.CR.ClientOpenCheckpointMenu();
        return true;
    }

    if (MRI.CR.IsAtCheckpointResumeSpawn(player.Pawn)) {
        MRI.CR.ClientOpenCheckpointMenu();
        return true;
    }

    foreach player.Pawn.TouchingActors(class'BTLevelPod', levelPod) {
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

static function ApplyCompactScrollBars(GUIComponent component, GUIController controller)
{
    local GUIMultiComponent multiComponent;
    local int i;

    if (component == none) {
        return;
    }

    ApplyCompactScrollBar(GUIScrollBarBase(component), controller);

    multiComponent = GUIMultiComponent(component);
    if (multiComponent != none) {
        for (i = 0; i < multiComponent.Controls.Length; ++i) {
            ApplyCompactScrollBars(multiComponent.Controls[i], controller);
        }
    }
}

static function ApplyCompactScrollBar(GUIScrollBarBase scrollBar, GUIController controller)
{
    local GUIVertScrollButton upButton, downButton;
    local GUIGripButtonBase gripButton;
    local GUIScrollZoneBase scrollZone;
    local float widthReduction;

    if (scrollBar == none || scrollBar.Orientation != ORIENT_Vertical) {
        return;
    }

    if (scrollBar.WinWidth > 0.014) {
        widthReduction = scrollBar.WinWidth - 0.014;
        scrollBar.WinLeft += widthReduction;
        scrollBar.WinWidth = 0.014;
    }

    if (controller == none) {
        return;
    }

    controller.RegisterStyle(class'BTClient_STY_ScrollGrip', true);
    controller.RegisterStyle(class'BTClient_STY_ScrollZone', true);
    controller.RegisterStyle(class'BTClient_STY_VertUpButton', true);
    controller.RegisterStyle(class'BTClient_STY_VertDownButton', true);

    gripButton = scrollBar.MyGripButton;
    if (gripButton != none) {
        gripButton.StyleName = "BTVertGrip";
        gripButton.Style = controller.GetStyle(gripButton.StyleName, gripButton.FontScale);
    }

    scrollZone = scrollBar.MyScrollZone;
    if (scrollZone != none) {
        scrollZone.StyleName = "BTScrollZone";
        scrollZone.Style = controller.GetStyle(scrollZone.StyleName, scrollZone.FontScale);
    }

    upButton = GUIVertScrollButton(scrollBar.MyDecreaseButton);
    if (upButton != none) {
        upButton.StyleName = "BTVertUpButton";
        upButton.Style = controller.GetStyle(upButton.StyleName, upButton.FontScale);
        upButton.Graphic = none;
        upButton.ImageIndex = -1;
    }

    downButton = GUIVertScrollButton(scrollBar.MyIncreaseButton);
    if (downButton != none) {
        downButton.StyleName = "BTVertDownButton";
        downButton.Style = controller.GetStyle(downButton.StyleName, downButton.FontScale);
        downButton.Graphic = none;
        downButton.ImageIndex = -1;
    }
}

event Tick( float DeltaTime )
{
    local xPawn p;
    local LinkedReplicationInfo LRI;
    local BTClient_LevelReplication lastActiveLevel;

    // Wait for replication
    if( ViewportOwner.Actor.PlayerReplicationInfo != none )
    {
        if( BTConfig != none && (BTConfig.bProfesionalMode || bPromodeWasPerformed) )
        {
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
                    continue;
                }

                if( !p.bHidden )
                {
                    p.SoundVolume = 0;
                    p.bHidden = true;
                    bPromodeWasPerformed = true;
                }
                else if( !BTConfig.bProfesionalMode && bPromodeWasPerformed )
                {
                    p.SoundVolume = p.default.SoundVolume;
                    p.bHidden = false;
                }
            }

            if( bPromodeWasPerformed && !BTConfig.bProfesionalMode )
            {
                bPromodeWasPerformed = false;
            }
        }

        // See if client is spectating someone!
        SpectatedClient = none;
        P = xPawn(ViewportOwner.Actor.ViewTarget);
        if( p != none && p != ViewportOwner.Actor.Pawn )
        {
            if( p != none && p.PlayerReplicationInfo != none )
            {
                for( LRI = p.PlayerReplicationInfo.CustomReplicationInfo; LRI != none; LRI = LRI.NextReplicationInfo )
                {
                    if( BTClient_ClientReplication(LRI) != none )
                    {
                        SpectatedClient = BTClient_ClientReplication(LRI);
                        break;
                    }
                }
            }
        }

        // Look for our ClientReplication object
        if( MRI.CR == none )
        {
            for( LRI = ViewportOwner.Actor.PlayerReplicationInfo.CustomReplicationInfo; LRI != none; LRI = LRI.NextReplicationInfo )
            {
                if( BTClient_ClientReplication(LRI) != none )
                {
                    MRI.CR = BTClient_ClientReplication(LRI);
                    MRI.CR.MRI = MRI;
                    break;
                }
            }
        }

        // Not spectating anyone, assign to myself!
        if( SpectatedClient == none )
        {
            SpectatedClient = MRI.CR;
        }

        if (MRI != none)
        {
            if( MRI.CR.bAllowDodgePerk )
            {
                PerformDodgePerk();
            }

            if (true)
            {
                PerformShootPerk();
            }
        }

        SpectatedClient.LastPawn = p;

        lastActiveLevel = ActiveLevel;
        ActiveLevel = GetCurrentLevel();
        if (MRI.CR != none && LocalPlayingLevel != MRI.CR.PlayingLevel) {
            LocalPlayingLevel = MRI.CR.PlayingLevel;
            LevelEntryNoticeUntil = ViewportOwner.Actor.Level.TimeSeconds + LevelEntryNoticeDuration;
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
    }

    if( !bMenuModified )
        ModifyMenu();

    ReplaceVotingMenu();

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
    bTimeViewTarget = !bTimeViewTarget;
}

private function PerformDodgePerk()
{
    local Pawn p;
    local bool bDodgePossible;
    local Actor.EPhysics phy;
    local Actor.EDoubleClickDir dir;
    local name anim;
    local float animFrame, animRate;

    if( bTimeViewTarget )
    {
        p = Pawn(ViewportOwner.Actor.ViewTarget);
    }
    else
    {
        p = ViewportOwner.Actor.Pawn;
    }
    if( p == none )
        return;

    if( SpectatedClient.LastPawn != p )
    {
        bPerformedDodge = false;
        LastLandedTime = ViewportOwner.Actor.Level.TimeSeconds;
        LastDodgeTime = ViewportOwner.Actor.Level.TimeSeconds;
        LastDoubleClickDir = DClick_None;
        LastPhysicsState = PHYS_None;
        LastBase = none;
        bPreDodgeReady = true;
        bDodgeReady = true;
    }

    phy = p.Physics;
    if( MRI.CR.bAllowDodgePerk )
    {
        bDodgePossible = ((phy == PHYS_Falling && p.bCanWallDodge) || phy == PHYS_Walking) && !p.bIsCrouched && !p.bWantsToCrouch;
        bPreDodgeReady = (ViewportOwner.Actor.Level.TimeSeconds-LastLandedTime)/ViewportOwner.Actor.Level.TimeDilation >= 0.10 && !bPerformedDodge && bDodgePossible;
        bDodgeReady = (ViewportOwner.Actor.Level.TimeSeconds-LastLandedTime)/ViewportOwner.Actor.Level.TimeDilation >= 0.35 && !bPerformedDodge && bDodgePossible;
    }

    if( (LastPhysicsState != PHYS_Walking && phy == PHYS_Walking) || (bTimeViewTarget && p.Base != LastBase) )
    {
        //ViewportOwner.Actor.ClientMessage( "Land!" );
        PerformedLanding( p );
    }

    dir = xPawn(p).CurrentDir;
    p.GetAnimParams(0, anim, animFrame, animRate); // for simulated pawns.
    if( (bTimeViewTarget && !bPerformedDodge && (dir > DCLICK_None || InStr(Caps(anim), "DODGE") != -1)) || dir > DCLICK_None )
    {
        PerformedDodge( p );
        xPawn(p).CurrentDir = DCLICK_None;
    }

    LastPhysicsState = phy;
    LastBase = p.Base;
}

private function PerformedDodge( Pawn other )
{
    bPerformedDodge = true;
    LastPerformedDodgeTime = ViewportOwner.Actor.Level.TimeSeconds - LastLandedTime;
    LastDodgeTime = ViewportOwner.Actor.Level.TimeSeconds;
}

private function PerformedLanding( Pawn other )
{
    if( bPerformedDodge )
    {
        LastLandedTime = ViewportOwner.Actor.Level.TimeSeconds;
        bPerformedDodge = false;
    }
    LastDoubleClickDir = DCLICK_None;
}

private function Vector RenderDodgeReady( Canvas C, float drawY )
{
    local string s;
    local float xl, yl;

    if( !bPreDodgeReady )
    {
        s = string(LastPerformedDodgeTime/ViewportOwner.Actor.Level.TimeDilation)$"s";
    }
    else
    {
        s = (ViewportOwner.Actor.Level.TimeSeconds - LastLandedTime)/ViewportOwner.Actor.Level.TimeDilation$"s";
    }

    if( bDodgeReady )
    {
        C.DrawColor = TimePositiveColor;
    }
    else if( !bPreDodgeReady )
    {
        C.DrawColor = class'HUD'.default.TurqColor;
    }
    else
    {
        C.DrawColor = TimeNegativeColor;
    }
    C.StrLen( s, xl, yl );
    return DrawElement( C, C.ClipX*0.5, drawY, Mid(GetEnum( enum'EDoubleClickDir', ViewportOwner.Actor.DoubleClickDir ), 7), s, true, 200, 1.0, C.DrawColor );
}

private function PerformShootPerk()
{
    local Pawn p;
    local Weapon weapon;

    p = Pawn(ViewportOwner.Actor.ViewTarget);
    if( p == none )
        return;

    weapon = p.Weapon;
    bFireReady = weapon != none && weapon.ClientState == WS_ReadyToFire;
    if (weapon != none) {
        PreFireTime = weapon.GetFireMode(0).PreFireTime;
        NextFireTime = weapon.GetFireMode(0).NextFireTime;
    }
    bCanFire = bFireReady && (NextFireTime - ViewportOwner.Actor.Level.TimeSeconds) <= 0;
}

private function Vector RenderFireReady( Canvas C, float drawY )
{
    local string s;
    local float xl, yl;

    if( bCanFire )
    {
        C.DrawColor = TimePositiveColor;
    }
    else if ( bFireReady )
    {
        C.DrawColor = class'HUD'.default.TurqColor;
    }
    else
    {
        C.DrawColor = TimeNegativeColor;
    }
    s = (NextFireTime - ViewportOwner.Actor.Level.TimeSeconds)/ViewportOwner.Actor.Level.TimeDilation$"s";
    C.StrLen( s, xl, yl );
    return DrawElement( C, C.ClipX*0.5, drawY, "Fire", s, true, 200, 1.0, C.DrawColor );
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
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_Footer', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_Label', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY2EditBox', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_ComboList', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_ComboButton', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_CheckBox', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY2SectionHeaderTop', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_Button', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_TabButton', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_CloseButton', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_ContextMenu', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_ScrollZone', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_ScrollGrip', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_VertUpButton', true );
    GUIController(ViewportOwner.GUIController).RegisterStyle( class'BTClient_STY_VertDownButton', true );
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

final function ObjectsInitialized( BTClient_MutatorReplicationInfo mutRep )
{
    local Pickup Key;

    MRI = mutRep;
    myHUD = ViewportOwner.Actor.myHUD;

    if( MRI != None )
    {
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
}

private function ReplaceVotingMenu()
{
    local GUIController c;
    local VotingReplicationInfo vri;
    local int menuIndex;

    vri = VotingReplicationInfo(ViewportOwner.Actor.VoteReplicationInfo);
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
    local BTClient_Menu myMenu;
    local BTClient_RankingsPanel rankingsPanel;
    local BTGUI_LevelSelectionPanel levelsPanel;
    local BTGUI_Store storeMenu;

    Menu = UT2K4PlayerLoginMenu(GUIController(ViewportOwner.Actor.Player.GUIController).FindPersistentMenuByName( UnrealPlayer(ViewportOwner.Actor).LoginMenuClass ));
    if( Menu != none )
    {
        Menu.BackgroundRStyle = MSTY_None;
        Menu.i_FrameBG.Image = Texture(DynamicLoadObject( "2k4Menus.NewControls.Display99", Class'Texture', True ));
        Menu.c_Main.Controller.RegisterStyle( Class'BTClient_STY_AdvancedButton', True );

        if (ViewportOwner.Actor.Level.NetMode == NM_Standalone) {
            LocalGamePanel = UT2K4Tab_PlayerLoginControls(Menu.c_Main.FindPanelClass(class'UT2K4Tab_PlayerLoginControls'));
            if (LocalGamePanel != none) {
                LocalGamePanel.OnPreDraw = DrawLocalGamePanel;
            }
        }

        if (Menu.c_Main.TabIndex("Levels") == -1) {
            levelsPanel = BTGUI_LevelSelectionPanel(Menu.c_Main.InsertTab(
                0, "Levels", string(class'BTGUI_LevelSelectionPanel'),, "Browse and enter trial levels"
            ));
            if (levelsPanel != none) {
                levelsPanel.MyButton.StyleName = "AdvancedButton";
                levelsPanel.MyButton.Style = Menu.c_Main.Controller.GetStyle("AdvancedButton", levelsPanel.FontScale);
            }
        }

        storeMenu = BTGUI_Store(Menu.c_Main.AddTab( "Liandri Exchange", string(Class'BTGUI_Store'),, "Browse and purchase items from the Liandri Exchange" ));
        if( storeMenu != none )
        {
            storeMenu.MyButton.StyleName = "AdvancedButton";
            storeMenu.MyButton.Style = Menu.c_Main.Controller.GetStyle( "AdvancedButton", storeMenu.FontScale );
            storeMenu.PostInitPanel();
        }

        myMenu = BTClient_Menu(Menu.c_Main.AddTab( "Competitor", string(Class'BTClient_Menu'),, "Competitor Dossier" ));
        if( myMenu != none )
        {
            myMenu.MyButton.StyleName = "AdvancedButton";
            myMenu.MyButton.Style = Menu.c_Main.Controller.GetStyle( "AdvancedButton", myMenu.FontScale );
            myMenu.PostInitPanel();
        }

        rankingsPanel = BTClient_RankingsPanel(Menu.c_Main.AddTab( "Leaderboards", string(Class'BTClient_RankingsPanel'),, "View player rankings and map records" ));
        if( rankingsPanel != none )
        {
            rankingsPanel.MyButton.StyleName = "AdvancedButton";
            rankingsPanel.MyButton.Style = Menu.c_Main.Controller.GetStyle( "AdvancedButton", rankingsPanel.FontScale );
        }

        bMenuModified = true;
    }
}

event NotifyLevelChange()
{
    super.NotifyLevelChange();
    LocalGamePanel = none;
    MRI = none;
    myHUD = none;
    BTConfig = none;
    SpectatedClient = none;
    ActiveLevel = none;
    LocalPlayingLevel = none;
    LevelEntryNoticeUntil = 0.0;
    NextUseKeyLookup = 0.0;
    LevelUseKey = "";
    KeyPickupsList.Length = 0;
    LastBase = none;
    Master.RemoveInteraction( self );

    // Restore the objective completed message!
    class'Message_Awards'.default.bComplexString = true;
    class'Message_Awards'.default.PosY = 0.242;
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

                                C.StrLen( "End", XL, YL );
                                C.SetPos( Scre2.X - (XL*0.5), Scre2.Y - (YL*1.2) );
                                C.SetDrawColor( 0, 255, 0, 255 );
                                C.DrawText( S, True );
                            }
                        }
                    }

                    if( NextTP == None )
                        continue;

                    C.SetDrawColor( 0, 255, 0, 255 );
                    C.StrLen( "Start", XL, YL );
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

private function RenderLevelNotice(Canvas C, string title, string detail, float opacity, optional string keyLabel, optional string alternate)
{
    local float X, Y, W, H, titleWidth, titleHeight, detailWidth, detailHeight, keyWidth, textWidth;
    local float alternateWidth, alternateHeight;
    local float oldX, oldY, oldYL;
    local Font oldFont, titleFont;
    local Color oldColor;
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

    textWidth = FMin(520.0, C.ClipX*0.80) - 28.0;
    titleFont = class'UT2MidGameFont'.static.GetMidGameFont(C.SizeX);
    C.Font = titleFont;
    title = class'BTStaticUtils'.static.FitMessageText(C, title, textWidth);
    C.StrLen(title, titleWidth, titleHeight);

    C.Font = GetScreenFont(C);
    if (keyLabel != "") {
        keyLabel = class'BTStaticUtils'.static.FitMessageText(C, keyLabel, textWidth*0.38);
        C.StrLen(keyLabel, keyWidth, detailHeight);
        keyWidth += 24.0;
    }
    detail = class'BTStaticUtils'.static.FitMessageText(C, detail, textWidth - keyWidth);
    C.StrLen(detail, detailWidth, detailHeight);
    if (alternate != "") {
        alternate = class'BTStaticUtils'.static.FitMessageText(C, alternate, textWidth);
        C.StrLen(alternate, alternateWidth, alternateHeight);
        alternateHeight += 4;
    }

    W = FMax(alternateWidth, FMax(titleWidth, detailWidth + keyWidth)) + 28.0;
    H = titleHeight + detailHeight + alternateHeight + 24.0;
    X = (C.ClipX - W)*0.5;
    Y = C.ClipY*0.60 - H*0.5;
    C.Style = 5;
    C.DrawColor = #0x071A2AF4;
    C.DrawColor.A = byte(244.0*opacity);
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);
    C.DrawColor = #0x2CCF9AFF;
    C.DrawColor.A = byte(255.0*opacity);
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 3, H, 0, 0, 1, 1);

    C.Font = titleFont;
    C.DrawColor = #0xF1F6FCFF;
    C.DrawColor.A = byte(255.0*opacity);
    C.SetPos(X + 14, Y + 8);
    C.DrawTextClipped(title);
    C.Font = GetScreenFont(C);
    if (keyLabel != "") {
        C.DrawColor = #0x1D465FFF;
        C.DrawColor.A = byte(255.0*opacity);
        C.SetPos(X + 14, Y + titleHeight + 11);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', keyWidth - 8, detailHeight + 4, 0, 0, 1, 1);
        C.DrawColor = #0xF1F6FCFF;
        C.DrawColor.A = byte(255.0*opacity);
        C.SetPos(X + 22, Y + titleHeight + 13);
        C.DrawTextClipped(keyLabel);
    }
    C.DrawColor = #0xBBD2E4FF;
    C.DrawColor.A = byte(255.0*opacity);
    C.SetPos(X + 14 + keyWidth, Y + titleHeight + 13);
    C.DrawTextClipped(detail);
    if (alternate != "") {
        C.SetPos(X + 14, Y + titleHeight + detailHeight + 17);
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

private function float GetWorldMarkerOpacity(float viewerDistance, float cameraDistance)
{
    return FMin(FClamp((viewerDistance - 24.0)/104.0, 0.0, 1.0),
        FClamp((1536.0 - cameraDistance)/768.0, 0.0, 1.0));
}

private function RenderLevelMarker(Canvas C, vector screen, string title, bool bActive, float opacity)
{
    local float X, Y, W, H, textWidth, textHeight, iconSize, oldX, oldY, oldYL;
    local byte oldStyle;
    local Color oldColor, accent;
    local bool bOldCenter;

    if (screen.X < 8.0 || screen.X > C.ClipX - 8.0 || screen.Y > C.ClipY - 4.0) {
        return;
    }

    title = class'BTStaticUtils'.static.FitMessageText(C, title, FMin(264.0, C.ClipX*0.4) - 36.0);
    if (title == "") {
        return;
    }

    C.StrLen(title, textWidth, textHeight);
    iconSize = FMax(14.0, textHeight);
    W = 16.0 + iconSize + 6.0 + textWidth;
    H = iconSize + 10.0;
    X = FClamp(screen.X - W*0.5, 6.0, C.ClipX - W - 6.0);
    Y = screen.Y - H - 12.0;
    if (Y < 6.0) {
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

    accent = #0x55B2D3FF;
    if (bActive) {
        accent = #0x2CCF9AFF;
    }

    C.DrawColor = #0x071A2AED;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);
    C.DrawColor = accent;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 2, H, 0, 0, 1, 1);
    C.SetPos(screen.X - 1.0, Y + H);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 2, 10, 0, 0, 1, 1);
    C.SetPos(screen.X - 2.0, screen.Y - 2.0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 4, 4, 0, 0, 1, 1);

    C.DrawColor = class'HUD'.default.WhiteColor;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(X + 8.0, Y + 5.0);
    C.DrawTileClipped(Texture'AchievementCategoryMapChallenges', iconSize, iconSize, 0, 0, 64, 64);
    C.DrawColor = #0xF1F6FCFF;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(X + 14.0 + iconSize, Y + (H - textHeight)*0.5);
    C.DrawTextClipped(title);

    C.CurX = oldX;
    C.CurY = oldY;
    C.CurYL = oldYL;
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    C.bCenter = bOldCenter;
}

private function RenderLevelActors( Canvas C, PlayerController player )
{
    local BTClient_LevelReplication level;
    local BTCheckpointReplicationInfo checkpointInfo;

    local vector CamPos, viewDirection, screen;
    local rotator CamRot;
    local float dist, nearestDistance, now, remaining, opacity;
    local vector Dir, hitLocation, hitNormal;
    local string levelTitle, detail;
    local bool bShowLocalHints, bShowCheckpointMarker, bHasLevelTeleporter;

    if (player.ViewTarget == none) {
        return;
    }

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
        RenderLevelMarker(C, screen, levelTitle, level == ActiveLevel, opacity);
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
                RenderCheckpointMarker(C, screen, checkpointInfo, opacity,
                    SpectatedClient == MRI.CR && checkpointInfo.IsNearCheckpointHistory(player.Pawn));
            }
        }
    }

    if (!bShowLocalHints) {
        return;
    }

    now = player.Level.TimeSeconds;
    if (LocalPlayingLevel != none) {
        levelTitle = class'BTStaticUtils'.static.FormatTrialLevelTitle(LocalPlayingLevel.GetLevelName());
        remaining = LevelEntryNoticeUntil - now;
        if (remaining > 0.0 && levelTitle != "") {
            opacity = FClamp(FMin((LevelEntryNoticeDuration - remaining)/LevelEntryNoticeFadeIn,
                remaining/LevelEntryNoticeFadeOut), 0.0, 1.0);
            RenderLevelNotice(C, "Now playing", levelTitle, opacity);
            return;
        }
    }

    if (ActiveLevel == none && MRI.MapLevel == none && MRI.BaseLevel != none) {
        if (GUIController(player.Player.GUIController).ActivePage == none
            && !player.IsInState('GameEnded') && !player.IsInState('RoundEnded')) {
            UpdateLevelUseKey(player, now);
            detail = "Press Esc and choose Levels";
            if (bHasLevelTeleporter) {
                detail = "Walk to a teleporter or use Esc > Levels";
            }
            if (LevelUseKey != "") {
                RenderLevelNotice(C, "Choose a level", "Open Levels at spawn", 1.0, LevelUseKey, detail);
            } else {
                RenderLevelNotice(C, "Choose a level", detail, 1.0);
            }
        }
        return;
    }

    if (MRI.CR.IsAtCheckpointResumeSpawn(player.Pawn)) {
        UpdateLevelUseKey(player, now);
        if (LevelUseKey != "") {
            RenderLevelNotice(C, "Saved checkpoint", "Open checkpoint menu", 1.0, LevelUseKey);
            return;
        }
    }

    if (nearestDistance >= MaxLevelInfoDistance) {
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
    RenderLevelNotice(C, levelTitle, detail, 1.0 - nearestDistance/MaxLevelInfoDistance, LevelUseKey);
}

private function RenderCheckpointMarker(
    Canvas C,
    vector screen,
    BTCheckpointReplicationInfo checkpointInfo,
    float opacity,
    bool bShowHistoryAction
)
{
    local string title, statusText, deleteHint, historyHint, countText;
    local float X, Y, W, H, textWidth, textHeight, statusWidth, statusHeight;
    local float deleteWidth, deleteHeight, historyWidth, historyHeight, contentX, contentWidth;
    local float iconSize, discSize, leaderHeight, countWidth, countHeight, textY, oldX, oldY, oldYL;
    local float titleMaxWidth, statusMaxWidth;
    local byte oldStyle;
    local Font oldFont;
    local Color oldColor, accent;
    local bool bOldCenter;

    if (checkpointInfo == none || screen.X < 8.0 || screen.X > C.ClipX - 8.0 || screen.Y > C.ClipY - 4.0) {
        return;
    }

    title = "Checkpoint";
    if (checkpointInfo.CheckpointNumber > 0) {
        title @= "#" $ checkpointInfo.CheckpointNumber;
    }
    statusText = "Checkpoint active";
    if (checkpointInfo.bCheckpointPractice) {
        statusText = "Practice: no records or triggers";
        if (checkpointInfo.bCheckpointWillRespawn) {
            statusText = "Practice respawn here";
        }
    } else if (checkpointInfo.bCheckpointWillRespawn) {
        statusText = "Respawn here on elimination";
    }
    if (SpectatedClient == MRI.CR) {
        deleteHint = "Delete: clear";
    }
    if (bShowHistoryAction) {
        historyHint = "Use: history";
    }
    if (checkpointInfo.bCheckpointHasLocation || checkpointInfo.bCheckpointPractice
        || checkpointInfo.CheckpointNumber > 0 || checkpointInfo.CheckpointUses > 0) {
        countText = string(checkpointInfo.CheckpointUses);
    }

    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    oldFont = C.Font;
    bOldCenter = C.bCenter;

    W = FMin(320.0, C.ClipX*0.48);
    discSize = 20.0;
    contentX = 32.0;
    contentWidth = W - contentX - 12.0;

    C.Font = C.SmallFont;
    deleteHint = class'BTStaticUtils'.static.FitMessageText(C, deleteHint, contentWidth*0.42);
    C.StrLen(deleteHint, deleteWidth, deleteHeight);
    historyHint = class'BTStaticUtils'.static.FitMessageText(C, historyHint, contentWidth*0.42);
    C.StrLen(historyHint, historyWidth, historyHeight);

    C.Font = GetScreenFont(C);
    titleMaxWidth = contentWidth;
    if (deleteWidth > 0.0) {
        titleMaxWidth -= deleteWidth + 10.0;
    }
    title = class'BTStaticUtils'.static.FitMessageText(C, title, titleMaxWidth);
    C.StrLen(title, textWidth, textHeight);
    iconSize = FMax(16.0, textHeight);

    C.Font = C.SmallFont;
    statusMaxWidth = contentWidth;
    if (historyWidth > 0.0) {
        statusMaxWidth -= historyWidth + 10.0;
    }
    statusText = class'BTStaticUtils'.static.FitMessageText(C, statusText, statusMaxWidth);
    C.StrLen(statusText, statusWidth, statusHeight);
    H = FMax(40.0, textHeight + statusHeight + 12.0);
    X = FClamp(screen.X - W*0.5, 6.0, C.ClipX - W - 6.0);
    Y = screen.Y - H - 6.0 - discSize;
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

    textY = Y + (H - textHeight - statusHeight)*0.5 - 1.0;
    accent = #0x2CCF9AFF;
    if (checkpointInfo.bCheckpointPractice) {
        accent = #0xFFD17CFF;
    }

    C.bCenter = false;
    C.Style = 5;
    C.DrawColor = #0x071A2A99;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);
    C.DrawColor = accent;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 2.0, H, 0, 0, 1, 1);

    leaderHeight = FMax(0.0, screen.Y - discSize*0.5 - (Y + H));
    C.SetPos(screen.X - 1.0, Y + H);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 2.0, leaderHeight, 0, 0, 1, 1);

    C.DrawColor = class'BTClient_Resources'.default.CheckpointDiscColor;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(screen.X - discSize*0.5, screen.Y - discSize*0.5);
    C.DrawTile(Texture'CheckpointDiscIcon', discSize, discSize, 0, 0, 64, 64);
    if (countText != "") {
        C.Font = C.SmallFont;
        C.StrLen(countText, countWidth, countHeight);
        C.DrawColor = class'Canvas'.static.MakeColor(6, 21, 37, 255);
        C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
        C.SetPos(screen.X - countWidth*0.5 + 1.0, screen.Y - countHeight*0.5 + 1.0);
        C.DrawTextClipped(countText);
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
        C.SetPos(screen.X - countWidth*0.5, screen.Y - countHeight*0.5);
        C.DrawTextClipped(countText);
    }

    C.Font = GetScreenFont(C);
    C.DrawColor = class'HUD'.default.WhiteColor;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(X + 8.0, Y + (H - iconSize)*0.5);
    C.DrawTile(Texture'AchievementCategoryMapChallenges', iconSize, iconSize, 0, 0, 64, 64);
    C.DrawColor = #0xF1F6FCFF;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(X + contentX, textY);
    C.DrawTextClipped(title);

    C.Font = C.SmallFont;
    if (deleteHint != "") {
        C.DrawColor = #0x55BFDFFF;
        C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
        C.SetPos(X + W - deleteWidth - 10.0, textY + (textHeight - deleteHeight)*0.5);
        C.DrawTextClipped(deleteHint);
    }
    C.DrawColor = #0xBBD2E4FF;
    C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
    C.SetPos(X + contentX, textY + textHeight + 2.0);
    C.DrawTextClipped(statusText);
    if (historyHint != "") {
        C.DrawColor = #0x55BFDFFF;
        C.DrawColor.A = byte(float(C.DrawColor.A)*opacity);
        C.SetPos(X + W - historyWidth - 10.0, textY + textHeight + 2.0 + (statusHeight - historyHeight)*0.5);
        C.DrawTextClipped(historyHint);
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
        LevelUseKey = Repl(player.ConsoleCommand("BINDINGTOKEY Use"), ",", " / ");
        NextUseKeyLookup = now + 1.0;
    }
}

// Adapted code from HUD.uc->GetConsoleFont
final static function Font GetScreenFont( Canvas C )
{
    local int FontSize;

    FontSize = 7 - class'BTClient_Config'.static.FindSavedData().ScreenFontSize;
    if( C.ClipX < 640 )
        ++ FontSize;
    if( C.ClipX < 800 )
        ++ FontSize;
    if( C.ClipX < 1024 )
        ++ FontSize;
    if( C.ClipX < 1280 )
        ++ FontSize;
    if( C.ClipX < 1600 )
        ++ FontSize;
    return class'HUDBase'.static.LoadFontStatic( Min( 8, FontSize ) );
}

private function RenderPathTimers(Canvas C, PlayerController player)
{
    local BTClient_GhostMarker Marking;
    local vector Scr;
    local float XL, YL, yPadding;
    local float T, YT, lastRenderTimePct, lastRenderTimeDelta;
    local string S;
    local vector Dir, X, Y, Z, CamPos, mX, mY;
    local rotator CamRot;
    local float Dist, markDir;
    local float topTime;

    const MAX_MARKING_DIST = 2048f;
    const MAX_MARKING_TIMER_DIST = 1024f;
    const MAX_MARKING_NEAR_DIST = 256f;
    const MAX_MARKING_CHECK_DIST = 128f;

    topTime = GetTopTime();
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
                C.SetPos(Scr.X - 2f, Scr.Y - 2f);
                C.DrawTileClipped(Texture'Engine.WhiteTexture', 4f, 4f, 0, 0, 1, 1);

                continue;
            }

            T = topTime * (float(Marking.MoveIndex)/ActiveLevel.PrimaryGhostNumMoves);
            YT = T - (topTime - GetTimeLeft());
            if (YT >= 0f) {
                S = "-"$FormatTimeCompact(YT, true);
                C.DrawColor = TimePositiveColor;
            }
            else {
                S = "+"$FormatTimeCompact(-YT, true);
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

            RecordTimeTextSize(C, S, XL, YL);
            DrawRecordTimeText(C, Scr.X - XL*0.5, Scr.Y - YL*0.5, S, C.DrawColor);

            if (BTConfig.bShowGhostMarkerArrows) {
                GetAxes(Marking.Rotation, mX, mY, z);
                MarkerArrow.Rotation.Yaw = Atan(Normal(mX).X, Normal(mY).Y) * 32768 / PI;
                C.SetPos(Scr.X - YL*0.5, Scr.Y - YL*0.5 - YL - 4f);
                C.DrawTile(MarkerArrow, YL, YL, 0.0, 0.0, 128f, 128f);
            }

            Marking.LastRenderScr = Scr;
            Marking.LastRenderTimeX = player.Level.TimeSeconds;
            Marking.LastRecordTimeDelta = YT;
        } else if (lastRenderTimeDelta <= 2.0) {
            YT = Marking.LastRecordTimeDelta;
            if (YT >= 0f) {
                S = "-"$FormatTimeCompact(YT);
                C.DrawColor = TimeCheckColor;
            }
            else {
                S = "+"$FormatTimeCompact(-YT);
                C.DrawColor = TimeNegativeColor;
            }

            if (BTConfig.bRenderPathTimerIndex) {
                S @= "#" $ Marking.MoveIndex+1;
            }

            lastRenderTimePct = FMin(lastRenderTimeDelta, 1.0f);
            Scr.X = C.ClipX*0.5;
            Scr.Y = C.ClipY*0.4*(1.0 - lastRenderTimePct) + (C.ClipY*0.35 - yPadding)*lastRenderTimePct;
            C.DrawColor.A = 255f*FMin(Dist/MAX_MARKING_NEAR_DIST, 1.0 - lastRenderTimePct);

            RecordTimeTextSize(C, S, XL, YL);
            DrawRecordTimeText(C, Scr.X - XL*0.5, Scr.Y - YL*0.5, S, C.DrawColor);

            yPadding += YL+8f;
        }
    }
    C.Style = 1;
}

private function RenderTitle( Canvas C, PlayerController player )
{
    local xPawn P;
    local vector Scre, CamLoc, X, Y, Z, Dir;
    local rotator CamRot;
    local float Dist, XL, YL;
    local string s;
    local BTClient_ClientReplication CRI;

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

        C.GetCameraLocation( CamLoc, CamRot );
        Dir = P.Location - CamLoc;
        Dist = VSize( Dir );
        if( Dist > player.TeamBeaconMaxDist || !player.FastTrace( P.Location, CamLoc ) )
        {
            continue;
        }

        // Don't render pawns behind me!
        GetAxes( player.ViewTarget.Rotation, X, Y, Z );
        Dir /= Dist;
        if( !((Dir Dot X) > 0.6) )
        {
            continue;
        }

        if( Dist < (player.TeamBeaconPlayerInfoMaxDist * 0.4f) )
        {
            // Looks for the CRI of this Pawn
            foreach player.DynamicActors( Class'BTClient_ClientReplication', CRI )
            {
                if( CRI.myPawn == P )
                {
                    break;
                }
            }

            if( CRI == None )
            {
                continue;
            }

            if( CRI.Title == "" )
            {
                continue;
            }

            s = CRI.Title;
            C.TextSize( %s, XL, YL );
            Scre = C.WorldToScreen( P.Location - vect(0,0,1) * P.CollisionHeight );
            DrawElement( C, Scre.X, Scre.Y - YL*0.5f, s, "", true );
        }
    }
}

private function RenderCompetitiveLayer( Canvas C )
{
    local float XL, YL;
    local float gameScore, redPct, bluePct;
    local float StartX, StartY, SizeX;
    local string S;

    // Simulate the CurrentObjective widget position!
    C.Font = myHUD.GetMediumFont( C.ClipX * myHUD.HUDScale );
    C.TextSize( "Team Balance", XL, YL );

    SizeX = Max( C.ClipX * 0.15f, XL );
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
        C.SetPos( StartX - XL - 8, StartY );
        C.Style = 3;
        C.DrawText( S );

        C.SetPos( StartX, StartY );
        C.Style = 1;
        C.DrawTile( BackgroundTexture, SizeX * (1f - bluePct), YL, 0, 0, 256, 256 );

        // Draw blue's pct
        S = string(int(MRI.Level.GRI.Teams[1].Score)) @ "-" @ FormatTimeCompact( MRI.TeamTime[1] );
        C.TextSize( S, XL, YL );
        C.DrawColor = class'HUD_Assault'.static.GetTeamColor( 1 );
        C.SetPos( StartX + SizeX + 8, StartY );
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

final static function DrawHeaderText( Canvas C, float x, float y, string title )
{
    C.SetPos( x + COLUMN_PADDING_X, y + COLUMN_PADDING_Y );
    C.DrawColor = Class'BTClient_STY2SectionHeaderTop'.default.FontColors[0];
    C.DrawText( title, false );
    C.SetPos( x, y ); // Reset pushment from DrawText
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
        C.StrLen( %value, valueXL, yl );
    }
    else
    {
        s = title;
    }
    C.StrLen( %s, xl, yl );
    xl = Max( xl, minWidth );
    if (icon != none) {
        iconSize = Max(yl, 18.0);
    }
    rowHeight = Max(yl, iconSize);
    textOffsetY = (rowHeight - yl)*0.5;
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
        x = x - xl*0.5;
    }

    C.Style = 3;
    DrawLayer(C, x, y, xl + COLUMN_PADDING_X*2*scaling, rowHeight + COLUMN_PADDING_Y*2*scaling);
    C.Style = 1;

    if( value != "" )
    {
        C.SetPos(x + COLUMN_PADDING_X*scaling, y + COLUMN_PADDING_Y*scaling + COLUMN_MARGIN);
    }
    else
    {
        C.StrLen( %title, valueXL, yl );
        C.SetPos(x + xl*0.5 - valueXL*0.5 + COLUMN_PADDING_X*scaling, y + COLUMN_PADDING_Y*scaling + COLUMN_MARGIN);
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
        C.SetPos(x + xl - valueXL + COLUMN_PADDING_X*scaling, y + textOffsetY + COLUMN_PADDING_Y*scaling + COLUMN_MARGIN);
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
        x = x + xl*0.5;
    }
    C.SetPos( x, y ); // Reset pushment from DrawText

    v.x = xl + COLUMN_PADDING_X*2*scaling;
    v.y = rowHeight + COLUMN_PADDING_Y*2*scaling;
    return v;
}

final function Vector DrawElementEx(
    Canvas C, float x, float y,
    string title,
    optional bool bCenter,
    optional float minWidth,
    optional Color textColor,
    optional Color tileColor,
    optional Color iconColor,
    optional Material icon,
    optional float iconU, optional float iconV,
    optional float iconUL, optional float iconVL,
    optional string iconText)
{
    local float xl, yl, textWidth;
    local float iconWidth, iconHeight, iconGap;
    local float counterWidth, counterHeight, counterX, counterY;
    local float rowHeight, contentWidth, contentLeft, textOffsetY, iconOffsetY;
    local Vector v;
    local string s;
    local Font oldFont;

    if( minWidth == 0 )
    {
        minWidth = 120f;
    }

    s = title;
    C.StrLen(%s, textWidth, yl);
    if (icon != none) {
        iconHeight = Max(yl, 18.0);
        if (iconText != "") {
            oldFont = C.Font;
            C.Font = C.SmallFont;
            C.StrLen(iconText, counterWidth, counterHeight);
            C.Font = oldFont;
            iconHeight = FMax(iconHeight, FMax(counterWidth + 4.0, counterHeight + 4.0));
        }
        if (iconUL > 0.0 && iconVL > 0.0) {
            iconWidth = iconHeight*iconUL/iconVL;
        } else {
            iconWidth = iconHeight;
        }
        if (title != "") {
            iconGap = 4.0;
        }
        contentWidth = iconWidth + iconGap + textWidth;
    } else {
        contentWidth = textWidth;
    }
    xl = Max(contentWidth, minWidth);
    rowHeight = Max(yl, iconHeight);
    textOffsetY = (rowHeight - yl)*0.5;
    iconOffsetY = (rowHeight - iconHeight)*0.5;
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
        x = x - xl*0.5;
    }

    C.Style = 3;
    DrawLayer(C, x, y, xl + COLUMN_PADDING_X*2f, rowHeight + COLUMN_PADDING_Y*2f);
    C.Style = 1;

    contentLeft = x + xl*0.5 - contentWidth*0.5 + COLUMN_PADDING_X;

    if (icon != none) {
        C.SetPos(contentLeft, y + iconOffsetY + COLUMN_PADDING_Y + COLUMN_MARGIN);
        C.DrawColor = iconColor;
        C.Style = 2;
        C.DrawTile(icon, iconWidth, iconHeight, iconU, iconV, iconUL, iconVL);
        C.Style = 1;
        if (iconText != "") {
            counterX = contentLeft + (iconWidth - counterWidth)*0.5;
            counterY = y + iconOffsetY + COLUMN_PADDING_Y + COLUMN_MARGIN + (iconHeight - counterHeight)*0.5;
            C.Font = C.SmallFont;
            C.DrawColor = #0x061525FF;
            C.SetPos(counterX + 1.0, counterY + 1.0);
            C.DrawTextClipped(iconText);
            C.DrawColor = class'HUD'.default.WhiteColor;
            C.SetPos(counterX, counterY);
            C.DrawTextClipped(iconText);
            C.Font = oldFont;
        }
        contentLeft += iconWidth + iconGap;
    }
    if (title != "") {
        C.SetPos(contentLeft + 1f, y + textOffsetY + COLUMN_PADDING_Y + COLUMN_MARGIN + 1f);
        C.DrawColor = #0xeeeeeeff;
        C.DrawTextClipped(title, false);
        C.CurX -= 1f;
        C.CurY -= 1f;
        if( textColor.A == 0 )
        {
            C.DrawColor = #0xCCCCCCEFF;
        }
        else
        {
            C.DrawColor = textColor;
        }
        C.DrawTextClipped(title, false);
    }

    if( bCenter )
    {
        x = x + xl*0.5;
    }
    C.SetPos( x, y ); // Reset pushment from DrawText

    v.x = xl + COLUMN_PADDING_X*2f;
    v.y = rowHeight + COLUMN_PADDING_Y*2f;
    return v;
}

final function DrawElementTile( Canvas C, float x, float y, float width, float height )
{
    C.DrawColor = WidgetTileColor;
    C.Style = 3;
    DrawLayer( C, x, y, width + COLUMN_PADDING_X*2, height + COLUMN_PADDING_Y*2 );
    C.Style = 1;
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

private function RenderFooter( Canvas C )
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
    C.StrLen( "T", fontXL, fontYL );

    tableWidth = C.ClipX;
    tableHeight = (fontYL*3 + ROW_MARGIN) + ROW_MARGIN + HEADER_GUTTER;

    tableX = 0;
    tableY = C.ClipY - tableHeight;

    // Progressing render position, starting from the absolute table's position.
    drawX = tableX + TABLE_PADDING;
    drawY = tableY;

    // Press F12 or Escape to hide this.
    s = RankingKeyMsg @ RankingHideMsg;
    C.StrLen( s, xl, yl );
    width = xl;
    height = (tableHeight - TABLE_PADDING)*0.5;
    drawX = tableWidth - TABLE_PADDING - xl;
    drawY = tableY + tableHeight - height - TABLE_PADDING;
    C.DrawColor = #0x0072C680;
    DrawColumnTile( C, drawX, drawY, width, height, 5 );
    DrawHeaderText( C, drawX, drawY + COLUMN_PADDING_Y, s );
}

function PreRender( Canvas C )
{
    TimePositiveColor = GetFadingColor(PositiveColor);
    TimeNegativeColor = GetFadingColor(NegativeColor);
    TimeCheckColor = GetFadingColor(CheckColor);
}

private function RenderRewardNotices(Canvas C, BTClient_ClientReplication client)
{
    local int i, visibleCount;
    local float now, y, width, height, lifetime, oldX, oldY;
    local Info eventInfo;
    local BTAchievementEventInfo achievement;
    local BTTrophyEventInfo trophy;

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

    visibleCount = Min(client.RewardNotices.Length, Clamp(int(C.ClipY*0.55/140), 1, 3));
    y = FMax(16, C.ClipY*0.18);
    oldX = C.CurX;
    oldY = C.CurY;
    for (i = 0; i < visibleCount; ++i) {
        eventInfo = client.RewardNotices[i].EventInfo;
        achievement = BTAchievementEventInfo(eventInfo);
        trophy = BTTrophyEventInfo(eventInfo);
        C.SetPos(0, y);
        if (achievement != none) {
            lifetime = class'BTUI_AchievementState'.default.Lifetime;
            class'BTUI_AchievementState'.static.RenderComplexMessage(C, width, height,,,,, achievement);
        } else {
            lifetime = class'BTUI_TrophyState'.default.Lifetime;
            class'BTUI_TrophyState'.static.RenderComplexMessage(C, width, height,,,,, trophy);
        }
        if (client.RewardNotices[i].ExpiresAt == 0) {
            client.RewardNotices[i].ExpiresAt = now + lifetime;
            if (achievement != none) {
                achievement.PlayNotificationSound();
            } else if (trophy != none) {
                trophy.PlayNotificationSound();
            }
        }
        y += height + 8;
    }
    C.SetPos(oldX, oldY);
}

private function RenderGhostSpectatorRecords(Canvas C, PlayerController player, float y, float recordWidth)
{
    local BTClient_Ghost ghost;
    local BTClient_ClientReplication client;
    local int i, rank;
    local string rankText, playerName, timeText;
    local float recordTime;
    local Texture countryFlag;
    local float flagSpace, flagHeight, flagWidth;
    local float ghostIconSize, ghostIconX;
    local float x, width, height, rankWidth, nameWidth, textHeight, timeWidth, timeHeight;
    local float personalBestTime, labelWidth, labelHeight;
    local float oldX, oldY, oldYL;
    local byte oldStyle;
    local bool bOldCenter, bAddViewedGhost, bViewedRecord, bPersonalBest;
    local Color oldColor, nameColor, timeColor;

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

    C.StrLen("000", rankWidth, textHeight);
    rankWidth += 8.0;
    height = textHeight + 8.0;
    C.StrLen("M", flagWidth, flagHeight);
    class'BTClient_Resources'.static.GetCountryFlagSize(flagHeight, flagWidth, flagHeight);
    flagSpace = flagWidth + 8.0;
    ghostIconSize = FMax(12.0, textHeight);

    width = FMax(240.0 + COLUMN_PADDING_X*2, recordWidth);
    if (bAddViewedGhost && ghost.bPersonalBest) {
        personalBestTime = ghost.ReplayRecordTime;
    }
    for (i = 0; i < client.GhostSpectatorRecords.Length && personalBestTime <= 0.0; ++i) {
        if (client.GhostSpectatorRecords[i].bPersonalBest) {
            personalBestTime = client.GhostSpectatorRecords[i].RecordTime;
        }
    }
    if (personalBestTime > 0.0) {
        C.StrLen(class'BTClient_Ghost'.default.PersonalBestLabel, labelWidth, labelHeight);
        RecordTimeTextSize(C, FormatTimeCompact(personalBestTime), timeWidth, timeHeight);
        width = FMax(width, labelWidth + rankWidth + timeWidth + 28.0 + flagSpace + ghostIconSize);
    }

    width = FMin(width, C.ClipX - COLUMN_PADDING_X*2);
    x = C.ClipX - width - COLUMN_PADDING_X;
    ghostIconX = x + width - 8.0 - ghostIconSize;

    for (i = 0; i < client.GhostSpectatorRecords.Length || bAddViewedGhost; ++i) {
        if (i < client.GhostSpectatorRecords.Length) {
            rank = client.GhostSpectatorRecords[i].Rank;
            playerName = client.GhostSpectatorRecords[i].PlayerName;
            recordTime = client.GhostSpectatorRecords[i].RecordTime;
            countryFlag = client.GhostSpectatorRecords[i].CountryFlag;
            bPersonalBest = client.GhostSpectatorRecords[i].bPersonalBest;
            bViewedRecord = ghost != none
                && rank == ghost.ReplayRank
                && playerName == ghost.ReplayPlayerName
                && recordTime == ghost.ReplayRecordTime;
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

        rankText = string(rank);
        timeText = FormatTimeCompact(recordTime);
        RecordTimeTextSize(C, timeText, timeWidth, timeHeight);
        nameWidth = width - rankWidth - timeWidth - 28.0 - flagSpace - ghostIconSize;
        nameColor = class'HUD'.default.WhiteColor;
        timeColor = BTConfig.CGoldText;
        if (bPersonalBest) {
            playerName = class'BTClient_Ghost'.default.PersonalBestLabel;
            nameColor = class'BTClient_Ghost'.default.PersonalBestPulseColor;
        }
        playerName = class'BTStaticUtils'.static.FitMessageText(C, playerName, nameWidth);

        DrawElementTile(C, x, y, width - COLUMN_PADDING_X*2, height - COLUMN_PADDING_Y*2);

        C.DrawColor = #0xBBD2E4FF;
        if (bViewedRecord) {
            C.DrawColor = #0x2CCF9AFF;
        }
        C.SetPos(x + 8.0, y + 4.0);
        C.DrawTextClipped(rankText);
        C.DrawColor = class'HUD'.default.WhiteColor;
        if (countryFlag != none) {
            C.SetPos(x + 8.0 + rankWidth, y + (height - flagHeight)*0.5);
            C.DrawTile(countryFlag, flagWidth, flagHeight, 1, 0, 15, 10);
        }
        C.DrawColor = nameColor;
        C.SetPos(x + 8.0 + rankWidth + flagSpace, y + 4.0);
        C.DrawTextClipped(playerName);
        DrawRecordTimeText(C, ghostIconX - timeWidth - 4.0, y + (height - timeHeight)*0.5 + 1.0,
            timeText, timeColor);
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.SetPos(ghostIconX, y + (height - ghostIconSize)*0.5);
        C.DrawTile(Texture'RecordGhostIcon', ghostIconSize, ghostIconSize, 0, 0, 64, 64);
        y += height + COLUMN_PADDING_Y;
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
    local string S, checkpointRecap;
    local float XL,YL;
    local int i, j, YLength, FLength;
    local float YP, XP;
    local float XP1;
    local PlayerController player;
    local bool bShowRecordArea;
    local float ghostRecordsY, recordWidth;

    player = ViewportOwner.Actor;
    if( player.myHUD.bShowScoreBoard
        || player.myHUD.bHideHUD
        || MRI == None
        || player.PlayerReplicationInfo == None )
        return;

    C.Font = GetScreenFont( C );
    RenderRewardNotices(C, MRI.CR);
    if( myHUD != none ) {
        for( i = 0; i < myHUD.Overlays.Length; ++ i ) {
            if( myHUD.Overlays[i] == none ) {
                myHUD.Overlays.Remove( i --, 1 );
            }
        }

        if( MRI.bKeyMap ) {
            RenderKeys( C, player );
        }

        RenderLevelActors( C, player );

        if( !MRI.bSoloMap && BTConfig.bShowZoneActors ) {
            RenderZoneActors( C, player );
        }

        if (BTConfig.bRenderPathTimers && ActiveLevel != none) {
            RenderPathTimers( C, player );
        }
    }

    RenderTitle( C, player );
    if( MRI.CR == none )
        return;

    // COMPETITIVE HUD
    if( MRI.bCompetitiveMode )
    {
        RenderCompetitiveLayer( C );
        C.Font = GetScreenFont( C ); // Re set our font.
    }

    // TextBox code
    j = MRI.CR.Text.Length;
    if( j > 0 )
    {
        C.StrLen( "T", xl, yl );

        YLength = yl*j + (j*3) + TABLE_PADDING;
        FLength = C.ClipY*0.5 - YLength*0.5;

        XP = C.ClipX*0.125;
        YP = FLength;

        XP1 = C.ClipX;
        C.SetPos( XP, YP - TABLE_PADDING );
        C.DrawColor = BTConfig.CTable;
        C.Style = 1;
        C.DrawTile( BackgroundTexture, C.ClipX*0.75, YLength + TABLE_PADDING, 0, 0, 256, 256 );

        // Draw the packets
        YP += TABLE_PADDING;
        for( i = 0; i < j; ++ i )
        {
            C.SetPos( XP + TABLE_PADDING*2, YP + i*yl );
            if( i == 0 )
            {
                C.StrLen( %MRI.CR.Text[i], xl, yl );
                C.DrawColor = Class'BTClient_STY2SectionHeaderTop'.default.ImgColors[0];
                DrawColumnTile( C, C.CurX, C.CurY, xl+4, yl+2, 5 );
                DrawHeaderText( C, C.CurX, C.CurY, MRI.CR.Text[i] );
            }
            else
            {
                C.DrawColor = class'HUD'.default.WhiteColor;
                C.DrawText( MRI.CR.Text[i] );
            }

            YP += 3;
        }
        C.ClipX = XP1;

        RenderFooter( C );
    }

    if (InvasionGameReplicationInfo(player.Level.GRI) != none) {
        return;
    }

    bShowRecordArea = HUD_Assault(myHUD) == none || !HUD_Assault(myHUD).ShouldShowObjectiveBoard();
    ghostRecordsY = 8.0;
    if (MRI.RecordState == RS_Active) {
        bTimerPaused = (player.IsInState( 'GameEnded' ) || player.IsInState( 'RoundEnded' ));
        if (!bTimerPaused && MRI.bSoloMap) {
            bTimerPaused = player.IsInState( 'Dead' )
                || player.ViewTarget == none
                || (xPawn(player.ViewTarget) != none && (xPawn(player.ViewTarget).bPlayedDeath || xPawn(player.ViewTarget).IsInState('Dying')));
        }
        if (bShowRecordArea && !bTestRun && !BTConfig.bUseAltTimer) {
            ghostRecordsY = DrawRecordWidget(C, recordWidth) + 16.0;
        }
    }
    if (bShowRecordArea) {
        RenderGhostSpectatorRecords(C, player, ghostRecordsY, recordWidth);
    }

    if (MRI.RecordState == RS_Active) {
        if( bTestRun )
        {
            C.Font = myHUD.GetMediumFont( C.ClipX * (myHUD.HUDScale*0.75) );

            if( bPauseTest )
                C.DrawColor = C.Default.DrawColor;
            else C.DrawColor = class'HUD'.default.WhiteColor;

            DrawTextWithBackground( C, FormatTime( ElapsedTime ), C.DrawColor, C.ClipX*0.5, C.ClipY*0.75 );
            return;
        }

        /* Simple drawing */
        if( BTConfig.bUseAltTimer )
        {
            // Don't count if game ended etc
            if( bTimerPaused )
            {
                if( DrawnTimer == 0.0f )
                    DrawnTimer = GetTopTime();
            }
            else
            {
                DrawnTimer = GetTimeLeft();
            }

            if( DrawnTimer <= 0 )
                C.DrawColor = TimeNegativeColor;
            else C.DrawColor = TimePrimaryColor;

            C.Font = myHUD.GetMediumFont( C.ClipX * (myHUD.HUDScale*0.75) );
            DrawRecordTimeWithBackground( C, FormatTime( DrawnTimer ), C.DrawColor, C.ClipX*0.5, C.ClipY*0.75 );
            return;
        }

        RenderHUDElements( C );
    }
    else
    {
        switch( MRI.RecordState )
        {
            case RS_Succeed:
                S = MRI.EndMsg;
                checkpointRecap = class'BTLevelCompletedMessage'.static.ExtractCheckpointRecap(S);
                completionY = C.ClipY*(YOffsetScale + 0.05);
                completionSize = DrawElement(C, C.ClipX*0.5, completionY, S, "", true, C.ClipX*0.65, 4.5, TimePrimaryColor);
                if (checkpointRecap != "") {
                    completionSize = DrawElement(C, C.ClipX*0.5, completionY + completionSize.Y + 2,
                        checkpointRecap, "", true, C.ClipX*0.65, 4.5, class'BTLevelCompletedMessage'.default.CheckpointRecapColor);
                    recapOffset = completionSize.Y + 2;
                }

                S = MRI.PlayersBestTimes;
                DrawElement(C, C.ClipX*0.5, C.ClipY*(YOffsetScale + 0.10) + recapOffset, "Set by", S, true, C.ClipX*0.65, 4.5);

                S = MRI.PointsReward;
                DrawElement(C, C.ClipX*0.5, C.ClipY*(YOffsetScale + 0.15) + recapOffset, "Score", S, true, C.ClipX*0.65, 4.5);
                break;

            case RS_Failure:
                S = MRI.EndMsg;
                DrawElement( C, C.ClipX*0.5, C.ClipY*(YOffsetScale + 0.05), S, "", true, C.ClipX*0.65, 4.5, TimeNegativeColor );
                break;

            case RS_QuickStart:
                S = MRI.EndMsg;
                DrawElement( C, C.ClipX*0.5, C.ClipY*0.8, S, "", true, C.ClipX*0.65, 4.5, class'HUD'.default.TurqColor );
                break;
        }
    }
}

private function RenderHUDElements( Canvas C )
{
    // PRE-RENDERED
    local float drawX, drawY;

    // Temporary string measures.
    local float xl, yl;
    local Vector v;
    local string s;
    local int i;
    local bool bHasCheckpoint, bShowResume;

    if (SpectatedClient != none && SpectatedClient.CPRI != none) {
        bHasCheckpoint = SpectatedClient.CPRI.bCheckpointHasLocation;
    }

    bShowResume = SpectatedClient != none && SpectatedClient == MRI.CR && SpectatedClient.bCanResumeCheckpoint
        && ViewportOwner.Actor.ViewTarget == ViewportOwner.Actor.Pawn;

    drawX = COLUMN_PADDING_X;
    drawY = (C.ClipY * 0.5);
    C.Style = 1;
    C.StrLen( "9", xl, yl );

    if( SpectatedClient.ProhibitedCappingPawn != none )
    {
        // Draw Level and percent
        S = "Boost";
        drawY += DrawElement( C, drawX, drawY, s,,,,,, PositiveColor ).Y*1.2;
    }

    if( SpectatedClient.BTWage > 0 )
    {
        // Draw Level and percent
        S = "Wagering";
        drawY += DrawElement( C, drawX, drawY, s, string(SpectatedClient.BTWage),,,,, #0xFF00FFFF ).Y*1.2;
    }

    // Draw Level and percent
    if (BTConfig.bDisplayPlayerExperience)
    {
        S = "Level";
        v = DrawElement( C, drawX, drawY, s, SpectatedClient.BTLevel );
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
            drawY +=DrawElement( C, drawX, drawY, "Please vote for a team in the store!",, true, 200,, class'HUD'.default.WhiteColor, #0x44444488 ).Y*1.2;

            drawY +=DrawElement( C, drawX, drawY, "Earn points for a team by improving records!",, true, 200,, class'HUD'.default.WhiteColor, #0x88884488 ).Y*1.2;

            drawY +=DrawElement( C, drawX, drawY, "Members whom have supported its team will receive rewards!",, true, 200,, class'HUD'.default.WhiteColor, #0x88884488 ).Y*1.2;
        }

        drawX = C.ClipX - 250;
        drawY = C.ClipY*0.5 - ArrayCount(MRI.Teams)*(YL*(COLUMN_PADDING_Y*2)*1.2);
        for( i = 0; i < ArrayCount(MRI.Teams); ++ i )
        {
            if( MRI.Teams[i].Name == "" )
                continue;

            s = MRI.Teams[i].Name $ "[" $ MRI.Teams[i].Voters $ "]";
            if( SpectatedClient.EventTeamIndex == i )
            {
                s = ">" @ s;
            }
            drawY += DrawElement( C, drawX, drawY, s, MRI.Teams[i].Points,, 200f,, class'HUD'.default.WhiteColor, #0xFF224488 ).Y*1.2;
        }
    }

    if (Pawn(ViewportOwner.Actor.ViewTarget) != none)
    {
        drawY = C.ClipY*0.825f;

        if (SpectatedClient != none && (bShowResume
            || SpectatedClient.ClientSpawnPawn == ViewportOwner.Actor.ViewTarget
            || (!SpectatedClient.bCheckpointCleared && bHasCheckpoint)))
        {
            drawY += RenderCheckpointWidget(C, drawY, bShowResume).Y*1.2;
        }

        if (BTConfig.bDisplaySpeed || BTConfig.bDisplaySpeedZUnit)
        {
            drawY += RenderSpeedWidget(C, drawY).Y*1.2;
        }

        if (ViewportOwner.Actor.Pawn != none)
        {
            if (ViewportOwner.Actor.ViewTarget == ViewportOwner.Actor.Pawn && MRI.CR.bAllowDodgePerk)
            {
                drawY += RenderDodgeReady(C, drawY).Y*1.2;
            }

            if (BTConfig.bDisplayFireRate && ViewportOwner.Actor.Pawn.Weapon != none)
            {
                drawY += RenderFireReady(C, drawY).Y*1.2;
            }
        }
    }
}

private function Vector RenderCheckpointWidget(Canvas C, float drawY, bool bShowResume)
{
    local BTCheckpointReplicationInfo checkpointInfo;
    local string countText, label;

    label = "Checkpoint";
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
        countText = string(checkpointInfo.CheckpointUses);
    }

    return DrawElementEx(
        C,
        C.ClipX*0.5, drawY,
        label,
        true, 200f,
        class'HUD'.default.WhiteColor,
        WidgetTileColor,
        class'BTClient_Resources'.default.CheckpointDiscColor,
        Texture'CheckpointDiscIcon',
        0f, 0f, 64f, 64f,
        countText
    );
}

private function Vector RenderSpeedWidget(Canvas C, float drawY)
{
    local Vector v;
    local string s;

    v = ViewportOwner.Actor.ViewTarget.Velocity;
    v.Z = 0f;

    if (BTConfig.bDisplaySpeed)
        s = Decimal(VSize(v));

    if (BTConfig.bDisplaySpeedZUnit)
    {
        if (BTConfig.bDisplaySpeed)
            s @= ":";

        s $= Decimal(VSize(ViewportOwner.Actor.ViewTarget.Velocity*vect(0,0,1)))@"uu/s";
    }

    return DrawElement(C,
        C.ClipX*0.5, drawY,
        "", s,
        true, 200f, 1.0,
        TimePrimaryColor,,
        class'HUD'.default.WhiteColor,
        Texture'SpeedRunnerIcon'
    );
}

private function float DrawRecordWidget(Canvas C, out float recordWidth)
{
    local string timeLeftF, bestTimeF;
    local float minWidth;

    // PRE-RENDERED
    local float drawX, drawY;
    local float width, height;

    // Temporary string measures.
    local float xl, yl, xl2, yl2, xl3, yl3;
    local string s;
    local string recordLabel;

    drawX = C.ClipX - COLUMN_PADDING_X;
    if( myHUD.bShowPersonalInfo && ASGameReplicationInfo(ViewportOwner.Actor.Level.GRI) == none )
    {
        drawY += 50 * myHUD.HUDScale;
    }
    drawY = COLUMN_PADDING_Y;
    drawX -= COLUMN_PADDING_X*2;
    minWidth = 240;
    C.Style = 1;

    if( ActiveLevel == none )
        s = RecordHubMsg;
    else if( ActiveLevel.TopRanks == "" )
        s = RecordEmptyMsg;

    if( s == "" )
    {
        // =============================================================
        // Record Ticker
        if( bTimerPaused )
        {
            if( DrawnTimer == 0.0f )
                DrawnTimer = ActiveLevel.TopTime;
        }
        else
        {
            DrawnTimer = GetTimeLeft();

            // Tick
            if( MRI.Level.TimeSeconds-(LastTime-1.0) >= 0.25f )
                bSoundTicking = false;

            if( BTConfig.bPlayTickSounds && MRI.Level.TimeSeconds >= LastTime && int(DrawnTimer) >= 0 && DrawnTimer <= 10 )
            {
                if( ViewportOwner.Actor.ViewTarget != None )
                {
                    if( DrawnTimer < 0.21f )
                    {
                        LastTime = MRI.Level.TimeSeconds + 1.0f;
                        // Avoid a bug that cause the denied sound to be played twice(wtf?)
                        if( DrawnTimer > -0.91f )
                        {
                            ViewportOwner.Actor.ViewTarget.PlayOwnedSound( BTConfig.LastTickSound, SLOT_Interact, 255 );
                            bSoundTicking = True;
                        }
                    }
                    else
                    {
                        LastTime = MRI.Level.TimeSeconds + 1.0f;
                        ViewportOwner.Actor.ViewTarget.PlayOwnedSound( BTConfig.TickSound, SLOT_Interact, 255 );
                        bSoundTicking = True;
                    }
                }
            }
        }

        // =============================================================
        // Record Info
        // Record Time
        if( !MRI.bSoloMap )
        {
            recordLabel = RecordTimeMsg $ " ";
            s = FormatTime( ActiveLevel.TopTime );
            C.StrLen( recordLabel, xl, yl );
            RecordTimeTextSize( C, s, xl2, yl2 );
            width = xl + xl2;
            height = FMax(yl, yl2);
            width = FMax( width, minWidth );
            recordWidth = width;
            DrawElementTile( C, drawX - width, drawY, width, height );

            DrawElementText( C, drawX - width, drawY, recordLabel );
            DrawRecordTimeText(
                C,
                drawX - xl2 + COLUMN_PADDING_X,
                drawY + COLUMN_PADDING_Y + COLUMN_MARGIN,
                s,
                BTConfig.CGoldText
            );
            drawY += height + COLUMN_PADDING_Y*3;
        }

        // Record Author
        // Title
        s = RecordHolderMsg $ " " $ ActiveLevel.TopRanks;
        C.TextSize( %s, width, height );
        width = FMax( width, minWidth );
        recordWidth = FMax(recordWidth, width);
        DrawElementTile( C, drawX - width, drawY, width, height );

        // Left column
        s = RecordHolderMsg $ " ";
        DrawElementText( C, drawX - width, drawY, s );

        // Right column
        s = ActiveLevel.TopRanks;
        C.TextSize( %s, xl, yl );
        DrawElementValue( C, drawX - xl + COLUMN_PADDING_X*2, drawY, s );
        drawY += height + COLUMN_PADDING_Y*3;
        // ...

        // Record Timer
        // DRAWS: Time Left: TIMELEFT/BESTTIME
        timeLeftF = FormatTime( DrawnTimer );
        bestTimeF = FormatTime( ActiveLevel.TopTime );

        recordLabel = RecordTimeLeftMsg $ " ";
        RecordTimeTextSize(C, timeLeftF, xl3, yl3);
        if( MRI.bSoloMap )
        {
            RecordTimeTextSize(C, bestTimeF, xl, yl);
            C.StrLen(" / ", xl2, yl2);
        }
        else
        {
            xl = 0;
            yl = 0;
            xl2 = 0;
            yl2 = 0;
        }

        C.StrLen(recordLabel, width, height);
        width += xl3 + xl + xl2;
        height = FMax(height, FMax(yl3, FMax(yl, yl2)));
        width = FMax( width, minWidth );
        recordWidth = FMax(recordWidth, width);
        DrawElementTile( C, drawX - width, drawY, width, height );

        DrawElementText( C, drawX - width, drawY, recordLabel );

        if( MRI.bSoloMap )
        {
            // Draws > 00.00 / [00.00]
            DrawRecordTimeText(C, drawX - xl + COLUMN_PADDING_X, drawY + COLUMN_PADDING_Y + COLUMN_MARGIN, bestTimeF, TimePrimaryColor);

            // Draws > 00.00[ / ]00.00
            s = " / ";
            DrawRecordTimeText(C, drawX - xl - xl2 + COLUMN_PADDING_X, drawY + COLUMN_PADDING_Y + COLUMN_MARGIN, s, TimePrimaryColor);
        }

        // Draws > [00.00] / 00.00
        if( bSoundTicking )
            C.DrawColor = TimeTickColor;
        else
        {
            if( DrawnTimer <= 0.0f )
                C.DrawColor = TimeNegativeColor;
            else C.DrawColor = TimePositiveColor;
        }
        DrawRecordTimeText(
            C,
            drawX - xl - xl2 - xl3 + COLUMN_PADDING_X,
            drawY + COLUMN_PADDING_Y + COLUMN_MARGIN,
            timeLeftF,
            C.DrawColor
        );
        drawY += height + COLUMN_PADDING_Y*3;
    }
    else    // No Record avaible.
    {
        if( MRI.bSoloMap )
        {
            DrawnTimer = (MRI.Level.TimeSeconds - SpectatedClient.LastSpawnTime);
        }
        else
        {
            DrawnTimer = MRI.Level.TimeSeconds - (MRI.MatchStartTime - MRI.CR.ClientMatchStartTime);
        }
        s = FormatTime( DrawnTimer );
        C.StrLen( RecordTimeElapsed $ " " $ s, width, height );
        width = FMax( width, minWidth );
        recordWidth = width;
        DrawElementTile( C, drawX - width, drawY, width, height );

        C.StrLen( s, xl, yl );
        DrawElementText( C, drawX - width, drawY, RecordTimeElapsed $ " " );
        DrawElementValue( C, drawX - xl + COLUMN_PADDING_X*2, drawY, s, TimePositiveColor );
        drawY += height + COLUMN_PADDING_Y*3;
    }

    recordWidth += COLUMN_PADDING_X*2;
    return drawY;
}

static final function RecordTimeTextSize(
    Canvas C,
    string text,
    out float width,
    out float height,
    optional float ResolutionScale
)
{
    local Font oldFont;
    local float oldCurX, oldCurY, oldCurYL;

    oldFont = C.Font;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldCurYL = C.CurYL;
    C.Font = class'BTClient_Resources'.static.GetRecordTimeFont(C, ResolutionScale);
    C.StrLen(text, width, height);
    C.Font = oldFont;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.CurYL = oldCurYL;
}

static final function DrawRecordTimeText(
    Canvas C,
    float X,
    float Y,
    string text,
    Color textColor,
    optional float clipWidth,
    optional float ResolutionScale
)
{
    local Font oldFont;
    local Color oldDrawColor;
    local float oldClipX, oldCurX, oldCurY, oldCurYL;

    oldFont = C.Font;
    oldDrawColor = C.DrawColor;
    oldClipX = C.ClipX;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldCurYL = C.CurYL;
    C.Font = class'BTClient_Resources'.static.GetRecordTimeFont(C, ResolutionScale);
    C.DrawColor = textColor;
    if( clipWidth > 0 )
        C.ClipX = FMin(oldClipX, X + clipWidth);
    C.SetPos(X, Y);
    C.DrawTextClipped(text, false);
    C.Font = oldFont;
    C.DrawColor = oldDrawColor;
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

private function float GetTimeLeft()
{
    if( MRI.bSoloMap )
    {
        if( BTConfig.bBaseTimeLeftOnPersonal && SpectatedClient.PersonalTime > 0.f )
            return SpectatedClient.PersonalTime - (MRI.Level.TimeSeconds - SpectatedClient.LastSpawnTime);
        else return GetTopTime() - (MRI.Level.TimeSeconds - SpectatedClient.LastSpawnTime);
    }
    else return GetTopTime() - (MRI.Level.TimeSeconds - (MRI.MatchStartTime - MRI.CR.ClientMatchStartTime));
}


// Enhanced copy of HUD_Assault.uc
private function DrawTextWithBackground( Canvas C, String Text, Color TextColor, float XO, float YO )
{
    local float XL, YL, XL2, YL2;

    C.StrLen( Text, XL, YL );

    XL2 = XL + 64 * myHUD.ResScaleX;
    YL2 = YL +  8 * myHUD.ResScaleY;

    C.DrawColor = BTConfig.CTable;
    C.SetPos( XO - XL2*0.5, YO - YL2*0.5 );
    C.DrawTile( BackgroundTexture, XL2, YL2, 0, 0, 256, 256 );

    C.DrawColor = TextColor;
    C.SetPos( XO - XL*0.5, YO - YL*0.5 );
    C.DrawText( Text, false );
}

private function DrawRecordTimeWithBackground(Canvas C, string Text, Color TextColor, float XO, float YO)
{
    local Font oldFont;

    oldFont = C.Font;
    C.Font = class'BTClient_Resources'.static.GetRecordTimeFont(C);
    DrawTextWithBackground(C, Text, TextColor, XO, YO);
    C.Font = oldFont;
}

/** Formats the given time in seconds.deci_centi.
    Outputs:[-][00:00:]00.00 */
static final function string FormatTime( float time, optional bool forceFull )                          // Based upon epic's Time Format code
{
    local string hourString, minuteString, secondString, output;
    local int minutes, hours;
    local float seconds;

    seconds = Abs(int(time*100)/100.f);
    minutes = int(seconds) / 60;
    hours   = minutes / 60;
    seconds = seconds - (minutes * 60);
    minutes = minutes - (hours * 60);

    if( seconds < 10 ) secondString = "0" $ seconds; else secondString = string(seconds);
    if( minutes < 10 ) minuteString = "0" $ minutes; else minuteString = string(minutes);
    if( hours < 10 ) hourString = "0" $ hours; else hourString = string(hours);

    if( forceFull || Class'BTClient_Config'.static.FindSavedData().bDisplayFullTime )
    {
        if( time < 0 )
            return "-" $ hourString $ ":" $ minuteString $ ":" $ secondString;
        else return hourString $ ":" $ minuteString $ ":" $ secondString;
    }
    else
    {
        if( hours != 0 )
            output = hourString $ ":";

        // Commented out, let's always display the "00:" as that immediately signals this a timer.
        // if( minutes != 0 )
            output $= minuteString $ ":";

        if( time < 0 )
            return "-" $ output $ secondString;
        else return output $ secondString;
    }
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

/** Formats the given time in seconds.deci_centi.
    Outputs:[-][00:00:]00.00 but only if the units are greater than null! */
static final function string FormatTimeCompact( float time, optional bool filterMinutePart )
{
    local string hourString, minuteString, secondString, output;
    local int minutes, hours;
    local float seconds;

    seconds = Abs(int(time*100)/100.f);
    minutes = int(seconds) / 60;
    hours   = minutes / 60;
    seconds = seconds - (minutes * 60);
    minutes = minutes - (hours * 60);

    if( seconds < 10 ) secondString = "0" $ seconds; else secondString = string(seconds);
    if( minutes < 10 ) minuteString = "0" $ minutes; else minuteString = string(minutes);
    if( hours < 10 ) hourString = "0" $ hours; else hourString = string(hours);

    if( hours != 0 )
        output = hourString $ ":";

    // Commented out, let's always display the "00:" as that immediately signals this a timer.
    if( minutes != 0 || !filterMinutePart )
        output $= minuteString $ ":";

    if( time < 0 )
        return "-" $ output $ secondString;
    else return output $ secondString;
}

static final function string CompactDateToString( int date )
{
    local int d[3];

    d[0] = byte(date & 0xFF);
    d[1] = byte(date >> 8);
    d[2] = date >> 16;
    return FixDate( d );
}

private static function string FixDate( int Date[3] )
{
    local string FixedDate;

    // Fix date
    if( Date[0] < 10 )
        FixedDate = "0"$Date[0];
    else FixedDate = string(Date[0]);

    if( Date[1] < 10 )
        FixedDate $= "/0"$Date[1];
    else FixedDate $= "/"$Date[1];

    return FixedDate$"/"$Right( Date[2], 2 );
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

    PositiveColor=(R=25,G=204,B=25,A=255)
    NegativeColor=(R=204,G=25,B=25,A=255)
    CheckColor=(R=99,G=80,B=223,A=255)
    TimeTickColor=(R=255,G=255,B=0,A=255)
    TimePrimaryColor=(R=204,G=204,B=25,A=255)

    YOffsetScale=0.6
    BackgroundTexture=Texture'BTScoreBoardBG'

    bVisible=True
    bRequiresTick=True

    RecordTimeMsg="Time"
    RecordHolderMsg="Holder"
    RecordTimeLeftMsg="Record"
    RecordEmptyMsg="No record available"
    RecordHubMsg="Choose a level!"
    RecordTimeElapsed="Time"
    RankingKeyMsg="Escape/%KEY%"
    RankingHideMsg="to show/hide this"
}
