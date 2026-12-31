//=============================================================================
// Copyright 2005 - 2016 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGhostController extends PlayerController;

var private Pawn GhostPawn;
var private PlayerReplicationInfo GhostReplicationPRI;
var BTClient_GhostReplication GhostReplication;

event PostBeginPlay()
{
    if( !bDeleteMe )
    {
        PlayerReplicationInfo = Spawn( PlayerReplicationInfoClass, self,, vect(0,0,0), rot(0,0,0) );
        InitPlayerReplicationInfo();
    }
}

function InitPlayerReplicationInfo()
{
    PlayerReplicationInfo.bNoTeam = !Level.Game.bTeamGame;
    PlayerReplicationInfo.bIsSpectator = true; // hides the bot from the scoreboard(or as spectator board), but can still be spectated.
    PlayerReplicationInfo.bOnlySpectator = false; // So we can still spectate the ghost.
    PlayerReplicationInfo.bBot = true;
    PlayerReplicationInfo.bWelcomed = true; // We don't have to notify players that this ghost entered the game.
    PlayerReplicationInfo.bReadyToPlay = true;
    if (GhostReplication == none) {
        GhostReplication = Spawn(class'BTClient_GhostReplication', self);
    }
    if (GhostReplication != none && GhostReplicationPRI != PlayerReplicationInfo) {
        GhostReplicationPRI = PlayerReplicationInfo;
        GhostReplication.NextReplicationInfo = PlayerReplicationInfo.CustomReplicationInfo;
        PlayerReplicationInfo.CustomReplicationInfo = GhostReplication;
    }
}

function Pawn CreateGhostPawn(BTGhostData data, int frameIndex, vector spawnOffset)
{
    local Vector initialLocation;
    local Rotator initialRotation;
    local Pawn spawnedPawn;

    if (GhostPawn != none && !GhostPawn.bDeleteMe) {
        if (Pawn != none && Pawn != GhostPawn && !Pawn.bDeleteMe) {
            Pawn.Destroy();
        }
        Pawn = GhostPawn;
        if (GhostPawn.Controller != self) {
            Possess(GhostPawn);
        }
        return GhostPawn;
    }

    if (Pawn != none) {
        if (!Pawn.bDeleteMe) {
            Pawn.Destroy();
        }
        Pawn = none;
    }

    data.GetFrame(frameIndex, initialLocation, initialRotation, spawnOffset);
    spawnedPawn = Spawn(default.PawnClass,,, initialLocation, initialRotation);
    if (spawnedPawn == none) {
        Warn( "Couldn't spawn ghost at this location." );
        return none;
    }

    // Keep ownership separate from the controller's mutable Pawn reference.
    GhostPawn = spawnedPawn;
    Pawn = spawnedPawn;
    Possess(spawnedPawn);
    return spawnedPawn;
}

final function bool HasGhostPawn()
{
    return GhostPawn != none && !GhostPawn.bDeleteMe && Pawn == GhostPawn;
}

function Possess( Pawn p )
{
    if (p == none) {
        return;
    }

    // Ensure that any remotely created pawn gets the axe. e.g. GameInfo.RestartPlayer
    if (GhostPawn != none && GhostPawn != p && p == Pawn) {
        if (!p.bDeleteMe) {
            p.Destroy();
        }
        Pawn = GhostPawn;
        return;
    }

    // FIXME: Should be handled inside the Pawn class.
    xPawn(p).Setup( class'xUtil'.static.FindPlayerRecord( PlayerReplicationInfo.CharacterName ) );

    p.SetCollision(false, false, false);
    super.Possess( p );
}

event InitInputSystem();
event Reset();
function ClientReset();
function AskForPawn();
function GivePawn(Pawn NewPawn);
function GameHasEnded();
function ClientGameEnded();
function RoundHasEnded();
function ClientRoundEnded();

// End game may force our ghost to spectate or view a player.
function BecomeSpectator();
function ServerViewNextPlayer();
function BecomeActivePlayer();

function ServerReStartPlayer();
function ServerGivePawn();
function bool CanRestartPlayer()
{
    return false;
}

function PawnDied(Pawn P)
{
    // Log("PawnDied!!!!!!!!!!!!!!" @ p);
    // FIXME: Something is replacing our PRI.
    InitPlayerReplicationInfo();
}

event Destroyed()
{
    if (Pawn != none && !Pawn.bDeleteMe) {
        Pawn.Destroy();
    }
    if (GhostPawn != none && GhostPawn != Pawn && !GhostPawn.bDeleteMe) {
        GhostPawn.Destroy();
    }
    if (GhostReplication != none) {
        GhostReplication.Destroy();
    }
    super(Controller).Destroyed();
}

// Don't restart ghosts. Causes the creation of a phantom pawn.
auto state PlayerWaiting
{
    function BeginState();
    function EndState();
    function ServerRestartPlayer();
}

state Dead
{
    function BeginState();
    function ServerReStartPlayer();
}

// Don't TurnOff our pawn!
state GameEnded
{
    function BeginState()
    {
        GotoState('PlayerWalking');
    }

    function Possess( Pawn aPawn )
    {
        global.Possess(aPawn);
    }
}

// Don't TurnOff our pawn!
state RoundEnded
{
    function BeginState()
    {
        GotoState('PlayerWalking');
    }

    function Possess( Pawn aPawn )
    {
        global.Possess(aPawn);
    }
}

state Spectating
{
    function BeginState();
    function EndState();
}

defaultproperties
{
    PlayerReplicationInfoClass=class'PlayerReplicationInfo'
    PawnClass=class'BTClient_Ghost'
    bGodMode=true
    bCanOpenDoors=false
    bIsPlayer=false
    bCollideWorld=false
}
