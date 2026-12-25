//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTServer_SoloMode extends BTServer_ASMode;

var() const bool bAllowWaging;

static function bool DetectMode( MutBestTimes M )
{
    return M.Objectives.Length == 1 || IsSolo( M.CurrentMapName );
}

static function bool IsSolo( string mapName )
{
    return Left( Mid( mapName, 3 ), 4 ) ~= default.ModeName || Left( mapName, 3 ) ~= default.ModePrefix;
}

protected function InitializeMode()
{
    local int i;

    super.InitializeMode();
    bSoloMap = true;
    MRI.bSoloMap = true;

    Tag = 'BT_SOLORECORD';
    for( i = 0; i < Objectives.Length; ++ i )
    {
        // Remove objective sounds, we got our own!
        Objectives[i].Announcer_DisabledObjective = none;
        Objectives[i].Announcer_ObjectiveInfo = none;
        Objectives[i].Announcer_DefendObjective = none;

        if( Objectives[i].IsA('LCAKeyObjective') || Objectives[i].IsA('LCA_KeyObjective') )
        {
            bKeyMap = true;
            MRI.bKeyMap = true;
        }
        else if (Objectives[i].IsA('TriggeredObjective') && !bClientSpawnPlayersCanCompleteMap)
        {
            bAlwaysKillClientSpawnPlayersNearTriggers = true;
        }
    }

    InitializeSoloSupreme();
    MRI.OnSelectTrialLevel = InternalOnSelectTrialLevel;
}

protected function bool CanEnterTrialLevel(BTClient_LevelReplication levelRep)
{
    return Objectives.Length > 1
        && MRI.MapLevel == none
        && levelRep != none
        && levelRep.IsSupremeLevel()
        && levelRep.HasPlayerStart();
}

private function string InternalOnSelectTrialLevel(
    BTClient_ClientReplication CRI,
    int mapIndex,
    bool bResumeCheckpoint,
    optional bool bRacePersonalBest,
    optional bool bReset)
{
    local PlayerController player;
    local BTClient_LevelReplication levelRep;
    local string prerequisite;
    local float resetDelay;

    player = PlayerController(CRI.Owner);
    if (player == none || player.PlayerReplicationInfo == none || player.PlayerReplicationInfo.bOnlySpectator
        || CRI.bBriefingSpawnPending) {
        return "Join the match to play a level.";
    }

    if (bReset) {
        levelRep = CRI.PlayingLevel;
        if (levelRep == none) {
            levelRep = MRI.MapLevel;
        }
        if (player.Pawn == none || player.Pawn.Health <= 0 || Level.Game.bGameEnded || levelRep == none
            || levelRep.MapIndex != mapIndex) {
            return "You must be playing this level to reset it.";
        }
        resetDelay = 10.0;
        if (Level.NetMode == NM_Standalone) {
            resetDelay = 1.0;
        }
        if (Level.TimeSeconds - player.Pawn.LastStartTime <= resetDelay) {
            return "Wait a moment before resetting again.";
        }
        QueueLevelGhost(CRI, levelRep, bRacePersonalBest);
        if (!bRacePersonalBest && GhostManager != none) {
            GhostManager.KillGhostFor(player, false, true);
        }
        player.Suicide();
        return "";
    }

    if (bResumeCheckpoint) {
        if (CheckPointHandler == none || bQuickStart || IsCompetitiveTeamModeActive() || Level.Game.bGameEnded) {
            return "Checkpoints cannot be resumed in this match state.";
        }
        levelRep = CRI.PlayingLevel;
        if (levelRep == none) {
            levelRep = MRI.MapLevel;
        }
        if (levelRep != none && levelRep.MapIndex == mapIndex) {
            return CheckPointHandler.ResumeSavedCheckpoint(player);
        }
        if (player.Pawn == none || player.Pawn.Health <= 0) {
            return "Spawn before resuming your checkpoint.";
        }
    }

    if (Objectives.Length < 2 || MRI.MapLevel != none || Level.Game.bGameEnded) {
        return "Level selection is unavailable in this match.";
    }

    if (mapIndex == -1 && !bResumeCheckpoint) {
        if (CRI.PlayingLevel == none) {
            return "You are already in the hub.";
        }

        if (CRI.PlayingLevel.PlayerLeaveLevel(CRI)) {
            return "";
        }

        return "Could not return to the hub.";
    }

    levelRep = GetObjectiveLevelByIndex(mapIndex);
    if (!CanEnterTrialLevel(levelRep)) {
        return "This level has no entrance.";
    }

    if (CRI.PlayingLevel == levelRep) {
        return "You are already playing this level.";
    }

    if (IsTrialLevelLocked(levelRep, CRI.PlayerId, prerequisite)) {
        if (prerequisite != "") {
            return "Complete" @ prerequisite @ "to unlock this level.";
        }

        return "This level is locked.";
    }
    if (bResumeCheckpoint && !CheckPointHandler.HasSavedCheckpoint(CRI, levelRep)) {
        return "No resumable checkpoint was found for this level.";
    }
    QueueLevelGhost(CRI, levelRep, bRacePersonalBest && !bResumeCheckpoint);
    if (!levelRep.PlayerEnterLevel(CRI)) {
        CRI.BriefingGhostMapId = 0;
        return "Could not enter this level.";
    }
    if (bResumeCheckpoint) {
        return CheckPointHandler.ResumeSavedCheckpoint(player);
    }

    return "";
}

private function QueueLevelGhost(
    BTClient_ClientReplication client,
    BTClient_LevelReplication trial,
    bool bRacePersonalBest)
{
    local int recordIndex;

    client.BriefingGhostMapId = 0;
    if (!bRacePersonalBest || trial.MapIndex < 0 || trial.MapIndex >= RDat.Rec.Length) {
        return;
    }

    recordIndex = RDat.FindRecordSlot(trial.MapIndex, client.PlayerId);
    if (class'BTTrialBriefing'.static.HasPersonalGhost(Outer, trial.MapIndex, recordIndex)) {
        client.BriefingGhostMapId = trial.MapIndex + 1;
    }
}

protected function InitializeSoloSupreme()
{
    local int i, mapIndex;
    local BTClient_LevelReplication myLevel;
    local string levelMapName;
    local bool isSupremeMap;

    // Maps with zero(placeholder) objectives or more than one are considered hubs which are maps with multiple levels.
    isSupremeMap = Objectives.Length != 1;
    // A replacement package may have reverted to a single objective.
    if (UsedSlot >= 0)
        RDat.Rec[UsedSlot].SubLevels.Length = 0;
    for( i = 0; i < Objectives.Length; ++ i )
    {
        myLevel = Spawn( class'BTClient_LevelReplication', Objectives[i] );
        MRI.AddLevelReplication( myLevel );

        levelMapName = myLevel.GetFullName( CurrentMapName );
        mapIndex = RDat.FindRecord( levelMapName );
        if( mapIndex == -1 )
        {
            mapIndex = RDat.CreateRecord( levelMapName, GetCurrentTimestamp());
        }
        if( isSupremeMap )
        {
            if( UsedSlot == -1 )
            {
                Warn("UsedSlot == -1, this should not happen!");
            }
            RDat.Rec[UsedSlot].SubLevels[RDat.Rec[UsedSlot].SubLevels.Length] = mapIndex;
        }
        RDat.Rec[mapIndex].bMapIsActive = true;
        myLevel.MapIndex = mapIndex;
        RefreshLevelTopRecords(myLevel);
    }
    if( !isSupremeMap )
    {
        MRI.MapLevel = MRI.BaseLevel;
    }
    for( myLevel = MRI.BaseLevel; myLevel != none; myLevel = myLevel.NextLevel )
    {
        myLevel.InitializeLevel( MRI );
        if( myLevel.GetObjective() != none )
        {
            myLevel.GetObjective().Event = 'BT_SOLORECORD';
        }
    }
    if (isSupremeMap && MRI.BaseLevel != none) {
        AddHubLevelPods();
    }
}

private function AddHubLevelPods()
{
    local NavigationPoint point;
    local PlayerStart start;
    local BTClient_LevelReplication levelRep;

    for (point = Level.NavigationPointList; point != none; point = point.NextNavigationPoint) {
        start = PlayerStart(point);
        if (start == none) {
            continue;
        }
        for (levelRep = MRI.BaseLevel; levelRep != none; levelRep = levelRep.NextLevel) {
            if (levelRep.IsValidPlayerStart(none, start)) {
                break;
            }
        }
        if (levelRep == none) {
            Spawn(class'BTLevelPod', Outer,, start.Location, start.Rotation);
        }
    }
}

function ModeMatchStarting()
{
    // Competitive "solo" starts with teams.
    if (IsCompetitiveTeamModeActive()) {
        // Allow teams if they were disabled before.
        Level.Game.GameReplicationInfo.bNoTeamSkins = false;
        Level.Game.GameReplicationInfo.bNoTeamChanges = false;

        // Reset team times
        MRI.TeamTime[0] = 0.0f;
        MRI.TeamTime[1] = 0.0f;

        // Distribute team players
        AssaultGame.bPlayersBalanceTeams = true;
        BalanceTeams();

        SetRoundTimeLimit( CompetitiveTimeLimit*60.00*TimeScaling );
        AssaultGame.bMustJoinBeforeStart = true;
        Level.Game.Broadcast( Outer, "Players are no longer allowed to join, until the end of the round!" );
    } else if (MRI.MapLevel == none) {
        // Disable team features on hub maps.
        Level.Game.GameReplicationInfo.bNoTeamSkins = true;
        Level.Game.GameReplicationInfo.bNoTeamChanges = true;
        Level.Game.GameReplicationInfo.bForceNoPlayerLights = true;
    }

    super.ModeMatchStarting();
}

function bool ClientExecuted( PlayerController sender, string command, array<string> params )
{
    local bool bmissed;

    switch( command )
    {
        case "gotolevel":
            if (params.length == 0) {
                return true;
            }
            return CmdLevel( sender, params[0] );
            break;

        case "recordghost":
        case "watchrecordghost":
            if (GhostManager == none) {
                return false;
            }

            if (params.Length != 2) {
                SendErrorMessage(sender, "Please specify a map ID and player ID for the ghost.");
                return true;
            }
            return CmdRecordGhost(sender, int(params[0]), int(params[1]), command == "watchrecordghost");

        case "stopghostwatch":
            if (GhostManager == none) {
                return false;
            }

            GhostManager.KillGhostFor(sender, true);
            return true;

        default:
            bmissed = true;
            break;
    }

    if( !bmissed )
    {
        return true;
    }
    return super.ClientExecuted( sender, command, params );
}

function bool ChatCommandExecuted( PlayerController sender, string command, string value )
{
    switch( command )
    {
        case "wager":
            ActivateWager( sender, value );
            return true;

        case "level":
            return CmdLevel( sender, value );

        case "ghost":
            return CmdGhostChat(sender, value);
    }
    return super.ChatCommandExecuted( sender, command, value );
}

private function bool CmdLevel( PlayerController sender, string value )
{
    local BTClient_ClientReplication CRI;
    local BTClient_LevelReplication myLevel;

    if( Objectives.Length < 2 )
        return false;

    CRI = GetRep( sender );
    if( value == "" )
    {
        if (CRI.PlayingLevel == none)
        {
            return false;
        }

        myLevel = CRI.PlayingLevel;
        myLevel.PlayerLeaveLevel(CRI);
    }
    else
    {
        myLevel = GetObjectiveLevelByName( value, true );
        if( myLevel == none )
        {
            return false;
        }
        myLevel.PlayerEnterLevel(CRI);
    }
    return true;
}

private function bool CmdRecordGhost(PlayerController sender, int mapId, int playerId, bool bWatchReplay)
{
    local BTClient_ClientReplication CRI;
    local BTClient_LevelReplication activeLevel;
    local int mapIndex, recordIndex;

    if (mapId <= 0 || mapId > RDat.Rec.Length || playerId <= 0 || playerId > PDat.Player.Length) {
        SendErrorMessage(sender, "The selected record is no longer available.");
        return true;
    }

    CRI = GetRep(sender);
    if (CRI == none) {
        return true;
    }

    activeLevel = CRI.PlayingLevel;
    if (activeLevel == none) {
        activeLevel = MRI.MapLevel;
    }

    mapIndex = mapId - 1;
    if (activeLevel == none || activeLevel.MapIndex != mapIndex) {
        SendErrorMessage(sender, "Select this record's level before spawning its ghost.");
        return true;
    }

    recordIndex = RDat.FindRecordSlot(mapIndex, playerId);
    if (recordIndex == -1) {
        SendErrorMessage(sender, "The selected record is no longer available.");
        return true;
    }

    // Resolve the rank on the server immediately before using the existing ghost command.
    return CmdGhost(sender, string(recordIndex + 1), bWatchReplay);
}

private function bool CmdGhostChat(PlayerController sender, string value)
{
    local array<string> arguments;
    local string ranks;
    local int i;
    local bool bWatchReplay;

    Split(Repl(value, Chr(9), " "), " ", arguments);
    for (i = 0; i < arguments.Length; ++i) {
        if (arguments[i] ~= "watch") {
            bWatchReplay = true;
        } else if (arguments[i] != "") {
            if (ranks == "") ranks = arguments[i];
            else ranks @= arguments[i];
        }
    }

    if (bWatchReplay && GhostManager != none && GhostManager.KillGhostFor(sender, true)) {
        SendSucceedMessage(sender, "Ghost playback stopped.");
        return true;
    }

    return CmdGhost(sender, ranks, bWatchReplay);
}

private function int ParseGhostRank(string token)
{
    local int i, digit;

    while (Left(token, 1) == " ") {
        token = Mid(token, 1);
    }
    while (Right(token, 1) == " ") {
        token = Left(token, Len(token) - 1);
    }
    if (Len(token) > 9) {
        return 0;
    }
    for (i = 0; i < Len(token); ++i) {
        digit = Asc(Mid(token, i, 1));
        if (digit < 48 || digit > 57) {
            return 0;
        }
    }
    return int(token);
}

function MedalReady(PlayerController sender, string medal, bool watch, BTGhostData data, int board)
{
    CmdGhost(sender, medal, watch, false, data, board);
}

private function bool CmdGhost(
    PlayerController sender,
    string value,
    optional bool bWatchReplay,
    optional bool bStartPersonalBest,
    optional BTGhostData medalData,
    optional int medalBoard)
{
    local BTClient_ClientReplication CRI;
    local BTClient_LevelReplication myLevel;
    local string token, playerGuid;
    local int mapIndex, playbackMapIndex, playerId, recordIndex, activeRecordIndex, playerIndex, comma, i, ranksRead;
    local bool isSpectating, bLimitGhosts, bPersonalBest;
    local vector summonLocation;
    local BTGhostPlayback playback;
    local array<string> playerGuids;

    if (GhostManager == none || sender == none || sender.PlayerReplicationInfo == none) {
        return false;
    }

    bPersonalBest = value == "";
    if (bPersonalBest && !bWatchReplay && !bStartPersonalBest && GhostManager.KillGhostFor(sender)) {
        SendSucceedMessage(sender, "Ghost playback stopped.");
        return true;
    }

    if (RDat.Rec[UsedSlot].TMGhostDisabled) {
        SendErrorMessage(sender, "Ghosts are disabled for this map.");
        return true;
    }

    CRI = GetRep(sender);
    if (CRI == none) return false;
    playerGuid = sender.GetPlayerIdHash();
    playerId = CRI.PlayerId;

    myLevel = MRI.MapLevel;
    if (CRI != none && CRI.PlayingLevel != none) {
        myLevel = CRI.PlayingLevel;
    }
    if (myLevel == none || myLevel.MapIndex < 0 || myLevel.MapIndex >= RDat.Rec.Length) {
        SendErrorMessage(sender, "Choose a level before racing or watching ghosts.");
        return true;
    }

    mapIndex = myLevel.MapIndex;
    if (medalData != none) {
        if (mapIndex != medalBoard || GhostSync == none || !GhostSync.CanRestore()) return true;
        playerGuids.Length = 1;
    } else if (class'BTMedalGhostRequest'.static.IsMedal(value)) {
        class'BTMedalGhostRequest'.static.Start(self, sender, Caps(value), mapIndex, bWatchReplay);
        return true;
    }
    // The ghost flag can be cleared while a replacement package is being written.
    // Let the manager check cached or saved move data before reporting a ghost unavailable.
    if (bPersonalBest) {
        if (playerId > 0) {
            recordIndex = RDat.FindRecordSlot(mapIndex, playerId);
            if (recordIndex >= 0) {
                value = string(recordIndex + 1);
            } else {
                playbackMapIndex = -1;
                activeRecordIndex = GhostManager.FindActiveGhostRecord(playerGuid, 0, playbackMapIndex);
                if (activeRecordIndex >= 0) {
                    mapIndex = playbackMapIndex;
                    value = string(activeRecordIndex + 1);
                }
            }
        }
        if (value == "") {
            SendErrorMessage(sender, "No personal best ghost is available for this level.");
            return true;
        }
    }
    isSpectating = sender.PlayerReplicationInfo.bIsSpectator || sender.PlayerReplicationInfo.bOnlySpectator;
    bLimitGhosts = Level.NetMode != NM_StandAlone && !sender.PlayerReplicationInfo.bAdmin;

    while (medalData == none) {
        comma = InStr(value, ",");
        token = value;
        if (comma != -1) {
            token = Left(value, comma);
        }

        if (bLimitGhosts && ++ranksRead > 5) {
            SendErrorMessage(sender, "You can play up to five ghost recordings at once.");
            return true;
        }

        recordIndex = ParseGhostRank(token) - 1;
        if (recordIndex < 0) {
            SendErrorMessage(sender, "Use !ghost 1,2,3 to race or !ghost medals to list targets. Add watch to spectate.");
            return true;
        }

        if (recordIndex >= RDat.Rec[mapIndex].PSRL.Length) {
            playbackMapIndex = -1;
            activeRecordIndex = GhostManager.FindActiveGhostRecord(playerGuid, recordIndex + 1, playbackMapIndex);
            if (activeRecordIndex < 0) {
                SendErrorMessage(sender, "No ghost recording is available for rank" @ (recordIndex + 1) $ ".");
                return true;
            }

            mapIndex = playbackMapIndex;
            recordIndex = activeRecordIndex;
        }

        playerIndex = RDat.Rec[mapIndex].PSRL[recordIndex].PLs - 1;
        if (playerIndex < 0 || playerIndex >= PDat.Player.Length) {
            playbackMapIndex = -1;
            activeRecordIndex = GhostManager.FindActiveGhostRecord(playerGuid, recordIndex + 1, playbackMapIndex);
            if (activeRecordIndex < 0) {
                SendErrorMessage(sender, "No ghost recording is available for rank" @ (recordIndex + 1) $ ".");
                return true;
            }

            mapIndex = playbackMapIndex;
            recordIndex = activeRecordIndex;
            playerIndex = RDat.Rec[mapIndex].PSRL[recordIndex].PLs - 1;
        }

        playerGuid = PDat.Player[playerIndex].PLID;
        for (i = 0; i < playerGuids.Length; ++i) {
            if (playerGuids[i] == playerGuid) {
                break;
            }
        }

        if (playerGuid != "" && i == playerGuids.Length) {
            playerGuids[i] = playerGuid;
        }

        if (comma == -1) {
            break;
        }

        value = Mid(value, comma + 1);
    }

    if (playerGuids.Length == 0) {
        SendErrorMessage(sender, "The requested ghost recordings could not be loaded.");
        return true;
    }

    summonLocation = sender.Location;
    if (sender.Pawn != none) {
        summonLocation = sender.Pawn.Location;
    }
    bWatchReplay = bWatchReplay || isSpectating;
    playback = GhostManager.SetCustomGhostsFor(
        RDat.Rec[mapIndex].TMN, mapIndex, playerGuids,
        sender, true,
        summonLocation,
        bPersonalBest, bWatchReplay, CRI.bLoopGhostWatch, medalData, value
    );
    if (playback == none) {
        SendErrorMessage(sender, "The requested ghost recordings could not be loaded.");
        return true;
    }

    if (bWatchReplay) {
        SendSucceedMessage(sender, "Watching" @ playback.GhostName $ ". Click or type !ghost watch to return.");
    } else if (isSpectating) {
        if (playback.Controller == none || playback.Controller.Pawn == none) {
            SendErrorMessage(sender, "The ghost could not be spectated yet.");
            return true;
        }

        sender.SetViewTarget(playback.Controller.Pawn);
        sender.ClientSetViewTarget(playback.Controller.Pawn);
        SendSucceedMessage(sender, "You're now watching" @ playback.GhostName $ "!");
    } else {
        if (medalData != none) {
            SendSucceedMessage(sender, "Racing" @ value @ "ghost. Type !ghost to stop.");
            return true;
        }
        SendSucceedMessage(sender, "Racing"
            @ playerGuids.Length
            @ Eval(playerGuids.Length == 1, "ghost.", "ghosts.")
            @ "Type !ghost to stop.");
    }

    return true;
}

function bool ModeValidatePlayerStart( Controller player, PlayerStart start )
{
    local BTClient_ClientReplication CRI;

    CRI = GetRep( player );
    if( CRI == none || CRI.PlayingLevel == none )
    {
        return super.ModeValidatePlayerStart( player, start );
    }
    return CRI.PlayingLevel.IsValidPlayerStart( player, start );
}

function ModeModifyPlayer( Pawn other, Controller c, BTClient_ClientReplication CRI )
{
    local int i;
    local TeamInfo attackingTeam;
    local BTClient_LevelReplication activeTrial;

    if (GhostManager != none) {
        GhostManager.KillGhostFor(c, true);
    }
    super.ModeModifyPlayer( other, c, CRI );
    // Disable all collision for players that have yet to choose a level.
    // Todo: (optimize)Apply when player changes level.
    if( MRI.MapLevel == none && ASGameInfo(Level.Game) != none )
    {
        if( CRI.PlayingLevel == none )
        {
            other.PlayerReplicationInfo.Team = TeamGame(Level.Game).Teams[1 - ASGameInfo(Level.Game).CurrentAttackingTeam];
        }
        else
        {
            attackingTeam = TeamGame(Level.Game).Teams[ASGameInfo(Level.Game).CurrentAttackingTeam];
            other.PlayerReplicationInfo.Team = attackingTeam;
        }
    }

    if (CRI.ClientSpawnPawn == other) {
        if (GhostManager != none && !RDat.Rec[UsedSlot].TMGhostDisabled) {
            GhostManager.RestartGhostFor(c, true, other.Location);
        }
    }
    else if (CheckPointHandler == none
        || (!CheckPointHandler.IsRestoringCheckpoint(c) && !CheckPointHandler.IsCheckpointSpawnFailed(c))) {
        if (CheckPointHandler != none) {
            CheckPointHandler.InvalidateCheckpointRecording(c);
        }
        // Start timer
        CRI.PlayerSpawned();
        if( GhostManager != none && (CRI.PlayingLevel != none || MRI.MapLevel != none) )
        {
            // Restart ghost recording!
            GhostManager.Saver.RecordPlayer( PlayerController(c) );

            // Reset ghost, if wanted
            if( !RDat.Rec[UsedSlot].TMGhostDisabled )
            {
                GhostManager.RestartGhostFor( C );
            }
        }

        // Enable waging for this run.
        if( CRI.bWantsToWage )
        {
            CRI.BTWage = CRI.AmountToWage;
            SendSucceedMessage( PlayerController(c), "You are now wagering " $ CRI.BTWage $ " Liandri Credits. You will lose this amount if you die, or earn triple your wager if you beat your personal best or the top time!" );

            CRI.bWantsToWage = false;
        }
        else if( CRI.AmountToWage == 0 )
        {
            CRI.BTWage = 0;
        }
    }

    if (CRI.BriefingGhostMapId > 0) {
        activeTrial = CRI.PlayingLevel;
        if (activeTrial == none) {
            activeTrial = MRI.MapLevel;
        }
        if (activeTrial != none && activeTrial.MapIndex + 1 == CRI.BriefingGhostMapId) {
            CRI.BriefingGhostMapId = 0;
            CmdGhost(PlayerController(c), "", false, true);
        }
    }

    if( !bGroupMap )
    {
        // Respawn all my stalkers!
        for( i = 0; i < Racers.Length; ++ i )
        {
            if( Racers[i].Leader == Other.Controller
                && Racers[i].Stalker != none
                && !Racers[i].Stalker.PlayerReplicationInfo.bIsSpectator
                && !Racers[i].Stalker.PlayerReplicationInfo.bOnlySpectator )
            {
                ModeRules.RespawnPlayer( Racers[i].Stalker.Pawn );
            }
        }
    }
}

function ModePlayerKilled( Controller player )
{
    local BTClient_ClientReplication LRI;

    super.ModePlayerKilled( player );

    if( bQuickStart )
    {
        return;
    }

    LRI = GetRep(player);
    if( LRI == none || LRI.BTWage <= 0 )
    {
        return;
    }
    WageFailed( LRI, LRI.BTWage );
}

function WageFailed( BTClient_ClientReplication wager, int wagedPoints )
{
    SendErrorMessage( PlayerController(wager.Owner), "You failed your wage!" );
    PDat.GiveCurrencyPoints( Outer, wager.PlayerIndex, -wagedPoints, true );
    if( wager.BTPoints < wagedPoints )
    {
        ActivateWager( PlayerController(wager.Owner), 0 );
    }
}

function WageSuccess( BTClient_ClientReplication wager, int wagedPoints )
{
    SendSucceedMessage( PlayerController(wager.Owner), "You succeeded your wage!" );
    PDat.GiveCurrencyPoints( Outer, wager.PlayerIndex, wagedPoints*3, true );
    wager.BTWage = 0;
    wager.AmountToWage = 0;
    wager.bWantsToWage = false;
}

function ActivateWager( PlayerController sender, coerce int wagerAmount )
{
    local BTClient_ClientReplication LRI;
    local BTClient_LevelReplication activeLevel;

    if( !bAllowWaging )
    {
        SendErrorMessage( sender, "Waging is currently disabled on this server! " );
        return;
    }

    LRI = GetRep(sender);
    if( LRI == none )
    {
        Log("LRI none when waging!!!");
        return;
    }

    activeLevel = LRI.PlayingLevel;
    if (activeLevel == none) {
        activeLevel = MRI.MapLevel;
    }

    if( activeLevel == none || (RDat.Rec[activeLevel.MapIndex].PSRL.Length < 3 && !IsAdmin( sender.PlayerReplicationInfo )) )
    {
        SendErrorMessage( sender, "Waging is disabled on this map until 3 or more records are available!" );
        return;
    }

    if( !LRI.bIsPremiumMember && !IsAdmin( sender.PlayerReplicationInfo ) )
    {
        SendErrorMessage( sender, "Waging is only for premium members!" );
        return;
    }

    if( wagerAmount == 0 )
    {
        if( LRI.BTWage > 0 || LRI.AmountToWage > 0 )
        {
            SendSucceedMessage( sender, "Waging disabled, wage will update when you respawn!" );
            LRI.AmountToWage = 0;
            LRI.bWantsToWage = false;
        }
        else
        {
            SendSucceedMessage( sender, "Please specify a wage amount, for example: !wager 100" );
        }
        return;
    }

    wagerAmount = Min( Max( wagerAmount, 0 ), Min( LRI.BTPoints, 1000 ) );
    if( wagerAmount <= 0 )
    {
        SendErrorMessage( sender, "You cannot wage this amount!" );
        return;
    }
    SendSucceedMessage( sender, "Wage amount will become " $ wagerAmount $ " when you respawn!" );

    LRI.AmountToWage = wagerAmount;
    LRI.bWantsToWage = true;
}

function PlayerCompletedMap( PlayerController player, int playerIndex, float playSeconds )
{
    super.PlayerCompletedMap( player, playerIndex, playSeconds );

    if( bGroupMap )
    {
        // Complete a Group map
        ProcessGroupFinishAchievement( playerIndex );
        if( PDat.FindAchievementStatusByID( playerIndex, 'records_5' ) == -1 && CountRecordsNum( groupNum, playerIndex ) >= 4 )
        {
            // Group gamer
            PDatManager.ProgressAchievementByID( playerIndex, 'records_5' );
        }
        return;
    }

    if( IsCompetitiveTeamModeActive() )
    {
        TeamFinishedMap( player, playSeconds );
    }

    if (AchievementsManager.MapCompletionAchievementType != '') {
        PDatManager.ProgressAchievementByType(playerIndex, AchievementsManager.MapCompletionAchievementType, 1);
    }

    // Complete a Solo map
    PDatManager.ProgressAchievementByType( playerIndex, 'FinishSolo', 1 );

    if( Level.Hour >= 0 && Level.Hour <= 6 )
    {
        PDatManager.ProgressAchievementByID( playerIndex, 'mode_3_night' );
    }

    // Has 50 or more records.
    if( PDat.FindAchievementStatusByID( playerIndex, 'records_3' ) == -1 && CountRecordsNum( soloNum, playerIndex ) >= 50 )
    {
        // Solo gamer
        PDatManager.ProgressAchievementByID( playerIndex, 'records_3' );
    }
}

defaultproperties
{
    ModeName="Solo"
    ModePrefix="STR"
    ConfigClass=class'BTServer_SoloModeConfig'

    ExperienceBonus=5

    // 45 Seconds
    MinRecordTime=60.00
    // 5 Minutes
    MaxRecordTIme=300.00
}
