//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGameRules extends GameRules;

var private array<Controller> LastHitsBy, Injureds;
var private MutBestTimes BT;

event PostBeginPlay()
{
    super.PostBeginPlay();
    BT = MutBestTimes(Owner);
}

function bool OverridePickupQuery(Pawn Other, Pickup item, out byte bAllowPickup)
{
    if (!BT.HasMapAchievementTracker()) {
        return super.OverridePickupQuery(Other, item, bAllowPickup);
    }

    if (super.OverridePickupQuery(Other, item, bAllowPickup)) {
        BT.OnMapPickupQuery(Other, item, bAllowPickup == 1);
        return true;
    }

    // Match GameInfo.PickupQuery's default check, then record only pickups it allows.
    bAllowPickup = 1;
    if (Other != none && Other.Inventory != none && Other.Inventory.HandlePickupQuery(item)) {
        bAllowPickup = 0;
    }
    BT.OnMapPickupQuery(Other, item, bAllowPickup == 1);
    return true;
}

function ScoreObjective( PlayerReplicationInfo scorer, int score )
{
    local float elapsed;

    Clock(elapsed);
    ProcessScoreObjective(scorer, score);
    UnClock(elapsed);
    BT.ReportSlowWork("objective scoring", elapsed);
}

private function ProcessScoreObjective(PlayerReplicationInfo scorer, int score)
{
    local PlayerController LastHitBy;
    local Controller scorerController;
    local Pawn P;
    local int i, max;
    local BTClient_ClientReplication client;

    if (!BT.ModeIsTrials()) {
        super.ScoreObjective(scorer, score);
        return;
    }

    if (scorer != none) {
        client = class'BTClient_ClientReplication'.static.GetCRI(scorer);
        if (client != none && client.bBriefingSpawnPending) {
            return;
        }
        scorerController = Controller(scorer.Owner);
        if (scorerController != none && BT.CheckPointHandler != none
            && (BT.CheckPointHandler.IsRestrictedCheckpointPawn(scorerController.Pawn)
                || (scorerController.Pawn == none && BT.CheckPointHandler.IsCheckpointPractice(scorerController)))) {
            return;
        }
    }

    if (scorerController != none && BT.CheckPointHandler != none) {
        BT.CheckPointHandler.CreditCheckpointObjective(scorer, client);
    }
    super.ScoreObjective(scorer, score);
    if( scorer != none )
    {
        score = Min( score, 10 );
        if (!BT.bSoloMap && scorerController != none) {
            P = scorerController.Pawn;
            if( P != none )
            {
                for( i = Injureds.Length - 1; i >= 0; -- i )
                {
                    if( max > 2 )
                        break;

                    // Set LastHitBy and clean all injureds of this user.
                    if( Injureds[i] == P.Controller )
                    {
                        ++ max;
                        //Log( "LastHitBy Found!", Name );

                        LastHitBy = PlayerController(LastHitsBy[i]);
                        if (LastHitBy != none && (BT.CheckPointHandler == none || !BT.CheckPointHandler.IsCheckpointPractice(LastHitBy)))
                        {
                            LastHitBy.PlayerReplicationInfo.score += score*2.00;
                            ASPlayerReplicationInfo(LastHitBy.PlayerReplicationInfo).DisabledObjectivesCount ++;
                            BT.ObjectiveCompleted( LastHitBy.PlayerReplicationInfo, score);
                        }
                    }
                }
                // Clean all
                Injureds.Length = 0;
                LastHitsBy.Length = 0;
            }
        }

        // Double the score reward but cap to 10 incase the Level Designer did input a ridiculous number!
        scorer.score += score;
        BT.ObjectiveCompleted( scorer, score);

        // If this objective did not end the game,
        // - then we should check whether all objectives have been completed,
        // - to see if we need to end the game ourselves.
        if( !BT.bSoloMap && !Level.Game.bGameEnded )
        {
            for( i = 0; i < BT.Objectives.Length; ++ i )
            {
                if( BT.Objectives[i] != none && BT.Objectives[i].bActive )
                {
                    return;
                }
            }

            // If there's no end game trigger, then we should end it ourselves.
            if( !FindRoundEnd() )
            {
                ASGameInfo(Level.Game).EndRound( ERER_AttackersWin, P, "Attackers Win!" );
            }
        }
    }
}

function bool CheckEndGame(PlayerReplicationInfo winner, string reason)
{
    if (!super.CheckEndGame(winner, reason)) {
        return false;
    }
    if (BT.CheckPointHandler != none && BT.CheckPointHandler.UsesCheckpointLives()) {
        BT.CheckPointHandler.Reset();
    }
    return true;
}

function bool PreventDeath( Pawn Killed, Controller Killer, class<DamageType> damageType, vector HitLocation )
{
    local Controller C;
    local bool bSuicide, bPrevented;

    if (!BT.ModeIsTrials() || Level.Game.bGameEnded || Killed == none || Killed.IsA('BTClient_Ghost'))
        return super.PreventDeath(Killed,Killer,damageType,HitLocation);

    bSuicide = class<Suicided>(damageType) != none;
    // FIXME: if force respawn is disabled, features like !Wager may break.
    if( !BT.bDisableForceRespawn && !Killed.IsA('Monster')
        && (
            (Killed != none && Killed.Controller == Killer)
            ||
            (Killer == none && (Killed != none && Killed.Controller != none))
           )
        )
    {
        if( PlayerController(Killed.Controller) != none
            && Killed.PlayerReplicationInfo != none
            && PlayerController(Killed.Controller).CanRestartPlayer() )
        {
            // Player dead was caused by leaving.
            if( PlayerController(Killed.Controller).Player == none )
                return False;

            if (!BT.IsCompetitiveTeamModeActive() && !bSuicide)
                return super.PreventDeath(Killed,Killer,damageType,HitLocation);

            C = Killed.Controller;
            if( Killed.DrivenVehicle != none )
            {
                Killed.DrivenVehicle.DriverDied();
                Killed.DrivenVehicle = none;
            }

            if( Killed.LastStartSpot != none
                && (Level.TimeSeconds - 2.0 > Killed.LastStartTime || class<Suicided>(damageType) == none) )
            {
                if (BT.CheckPointHandler == none
                    || (BT.CheckPointHandler.UsesCheckpointLives() && !BT.CheckPointHandler.IsCheckpointPractice(C))
                    || !BT.CheckPointHandler.IsClientSpawnPlayer(Killed))
                {
                    ++ TeamPlayerReplicationInfo(Killed.PlayerReplicationInfo).Suicides;
                    Killed.PlayerReplicationInfo.Deaths += 1;

                    // Quick Respawn but with gibbing.
                    /*if( Killed.Controller != Killer ) // Otherwise user probably suicided then we should cause no gibbing.
                    {
                        //Log( "Died without a client spawn and no suicide damtype!" );
                        Clone = Killed;
                        Killed.Controller.Pawn = none;
                        Killed.PlayerReplicationInfo = none;
                        Level.Game.RestartPlayer( Killed.Controller );
                        Clone.Controller.PawnDied( Clone );
                        Clone.Controller = none;
                        // Give other mutators a chance to know about a players dead, but without giving the chance to overwrite the return value.
                        super.PreventDeath(C.Pawn,Killer,damageType,HitLocation);
                        return False;
                    }*/
                    // Should not be called with gibbing or message will be duplicated ;).
                    Level.Game.BroadcastDeathMessage( none, Killed.Controller, damageType );
                }
            }
            if (BT.CheckPointHandler != none) {
                BT.CheckPointHandler.ClearDepletedCheckpoint(C);
                if (bSuicide) {
                    BT.CheckPointHandler.ClearMapCheckpointOnSuicide(C);
                }
            }
            BT.CurMode.ModePlayerKilled( C );
            // Quick Respawn with no gibbing.
            RespawnPlayer( Killed );
            // Give other mutators a chance to know about a players dead, but without giving the chance to overwrite the return value.
            super.PreventDeath(C.Pawn,Killer,damageType,HitLocation);
            return True;
        }
    }
    bPrevented = super.PreventDeath(Killed, Killer, damageType, HitLocation);
    if (!bPrevented && BT.CheckPointHandler != none) {
        BT.CheckPointHandler.ClearDepletedCheckpoint(Killed.Controller);
        if (bSuicide) {
            BT.CheckPointHandler.ClearMapCheckpointOnSuicide(Killed.Controller);
        }
    }

    return bPrevented;
}

final function RespawnPlayer( Pawn other )
{
    Level.Game.RestartPlayer( other.Controller );
    if( !PlayerController(other.Controller).IsDead() )
    {
        // idk if this is causing any issues, disabled for now.
        // other.GotoState('Dying');
        other.Controller.PawnDied( other );
    }
    if( other != none )
        other.Destroy();
}

function ScoreKill(Controller Killer, Controller Killed)
{
    local int playerIndex;
    local int expReward;
    local Controller C;
    local BTClient_ClientReplication CRI;

    if (BT.bSoloMap && PlayerController(Killed) != none) {
        CRI = class'BTClient_ClientReplication'.static.GetCRI(Killed.PlayerReplicationInfo);
        if (CRI != none) {
            CRI.StopRunTimer();
        }
    }

    // Monster killed by a HUMAN
    if( Killed.IsA('MonsterController') && PlayerController(Killer) != none )
    {
        expReward = Monster(Killed.Pawn).ScoringValue;
        if( Monster(Killed.Pawn).bBoss )
        {
            expReward /= Level.Game.NumPlayers+Level.Game.NumBots;
            Level.Game.Broadcast( self, "Everyone has been rewarded with" @ expReward @ "experience for killing a boss!", 'CriticalEvent' );
            for( C = Level.ControllerList; C != none; C = C.NextController )
            {
                if( PlayerController(C) != none && C.PlayerReplicationInfo != none &&
                    !C.PlayerReplicationInfo.bIsSpectator )
                {
                    playerIndex = BT.FastFindPlayerIndex( PlayerController(C) );
                    if( playerIndex != -1 )
                    {
                        BT.PDat.AddExperience( BT, playerIndex, expReward );
                    }
                }
            }
        }
        else
        {
            playerIndex = BT.FastFindPlayerIndex( PlayerController(Killer) );
            if( playerIndex != -1 )
            {
                BT.PDat.AddExperience( BT, playerIndex, expReward );
            }
        }
    }

    super.ScoreKill( Killer, Killed );
}

function int NetDamage( int OriginalDamage, int Damage, pawn injured, pawn instigatedBy, vector HitLocation, out vector Momentum, class<DamageType> DamageType )
{
    local BTClient_ClientReplication CRI;

    // Environmental damage can arrive without a pawn instigator (for example, a falling volume).
    if (injured == none || instigatedBy == none) {
        return Super.NetDamage(OriginalDamage, Damage, injured, instigatedBy, HitLocation, Momentum, DamageType);
    }

    if (instigatedBy != injured
        && BT.CheckPointHandler != none
        && BT.CheckPointHandler.IsRestrictedCheckpointPawn(instigatedBy)) {
        Momentum = vect(0,0,0);
        return 0;
    }

    // Skip monsters...
    if (injured.IsA('Monster') || instigatedBy.IsA('Monster'))
        return Super.NetDamage(OriginalDamage,Damage,injured,instigatedBy,HitLocation,Momentum,DamageType);

    if( BT.ModeIsTrials() )
    {
        if( instigatedBy != none && injured != none )
        {
            if( BT.bEnableInstigatorEmpathy && Instigatedby.GetTeam() != injured.GetTeam() )
            {
                if( !BT.IsCompetitiveTeamModeActive() )
                {
                    instigatedBy.TakeDamage( Damage, instigatedBy, HitLocation, vect(0,0,0), damageType );
                }

                Damage = 0;
            }

            CRI = BT.GetRep( injured.Controller );
            if( !BT.CurMode.ConfigClass.default.bDisableWeaponBoosting || (CRI != none && CRI.bPermitBoosting) )
            {
                // Do nothing :D
            }
            else if( injured != instigatedBy )
            {
                Momentum = vect(0,0,0);
            }
            return Super.NetDamage(OriginalDamage,Damage,injured,instigatedBy,HitLocation,Momentum,DamageType);
        }

        // Enemies never should deal damage in Trials
        if( injured != instigatedBy && instigatedBy != none && (instigatedBy.GetTeam() == injured.GetTeam()) )
        {
            if( BT.bSoloMap && !BT.bGroupMap )
                return Super.NetDamage(OriginalDamage,Damage,injured,instigatedBy,HitLocation,Momentum,DamageType);

            if( DamageType == Class'XWeapons.DamTypeShockBeam' || DamageType == Class'Onslaught.DamTypeONSGrenade')
            {
                TrackContributions(injured, instigatedBy);
            }
        }
    }
    return Super.NetDamage(OriginalDamage,Damage,injured,instigatedBy,HitLocation,Momentum,DamageType);
}

function NavigationPoint FindPlayerStart( Controller Player, optional byte InTeam, optional string incomingName )
{
    local PlayerStart S;
    local NavigationPoint CS;

    if (Player != none && Player.PlayerReplicationInfo != none && BT.ModeIsTrials())
    {
        if (BT.CheckPointHandler != none) {
            CS = BT.CheckPointHandler.FindCheckpointStart(Player);
            if (CS != none) {
                return CS;
            }
        }

        if (BT.bNoRandomSpawnLocation || BT.bSoloMap) // A selected start does not require a team assignment.
        {
            // Don't use the navigation list here, as the player start may not have been built.
            foreach AllActors( class'PlayerStart', s )
            {
                if( !IsValidPlayerStart( s ) )
                    continue;

                if( BT.CurMode.ModeValidatePlayerStart( Player, s ) )
                {
                    Player.Event = '';
                    return s;
                }
            }
        }
    }
    return super.FindPlayerStart( Player, InTeam, incomingName );
}

private function bool IsValidPlayerStart( PlayerStart s )
{
    // Despite configured with bEnabled=false, something is enabling them at run-time, so ensure that no player can spawn on any these two!
    return BTServer_CheckPointNavigation(s) == none;
}

private final function bool FindRoundEnd()
{
    local Trigger_ASRoundEnd TRoundEnd;

    foreach AllActors( Class'Trigger_ASRoundEnd', TRoundEnd )
        return true;

    return false;
}

private function TrackContributions(Pawn injured, Pawn instigatedBy)
{
    local int i, j;

    // Scan all hits and remove all clones.
    j = Injureds.Length;
    for( i = 0; i < j; ++ i )
    {
        if( Injureds[i] == injured.Controller )
        {
            Injureds.Remove( i, 1 );
            LastHitsBy.Remove( i, 1 );
            -- j;
            -- i;
        }
    }

    j = LastHitsBy.Length;
    LastHitsBy.Length = j + 1;
    LastHitsBy[j] = instigatedBy.Controller;

    j = Injureds.Length;
    Injureds.Length = j + 1;
    Injureds[j] = injured.Controller;
}
