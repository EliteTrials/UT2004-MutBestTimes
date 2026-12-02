class BTTrialBriefing extends Object
    config(MutBestTimes)
    dependson(BTServer_RecentRecordsData);

var globalconfig string Headline, Message, LinkLabel, LinkURL, WeeklyMap;
var globalconfig int MessageExpiresOn;

static final function string PlayTrial(MutBestTimes BT, BTClient_ClientReplication client, string trophyMap)
{
    local PlayerController player;
    local BTClient_LevelReplication activeLevel;
    local string travelMap, errorText;
    local int weeklyIndex;

    player = PlayerController(client.Owner);
    if (player == none || player.PlayerReplicationInfo == none || player.PlayerReplicationInfo.bOnlySpectator) {
        return "Join the match first.";
    }
    if (BT.Level.bLevelChange || BT.Level.NextURL != "") {
        return "A map change is underway.";
    }

    weeklyIndex = -1;
    if (trophyMap == "") {
        if (default.WeeklyMap != "") {
            weeklyIndex = BT.RDat.FindRecord(default.WeeklyMap);
        }
        if (weeklyIndex < 0) {
            return "The weekly trial is unavailable.";
        }
        travelMap = GetWeeklyTravelMap(BT.RDat, weeklyIndex);
    } else {
        if (BT.ChallengesManager == none) {
            return "Daily trophies are unavailable.";
        }
        BT.ChallengesManager.GenerateTodayChallenges(BT.Level, BT.RDat, BT.CurrentMapName);
        if (!BT.ChallengesManager.IsTodaysChallenge(trophyMap)) {
            client.InvalidateTrialBriefing();
            return "This trophy is no longer available.";
        }
        travelMap = trophyMap;
    }

    if (!(travelMap ~= BT.CurrentMapName)) {
        if (BT.Level.NetMode != NM_Standalone) {
            return class'BTServer_VotingCommands'.static.VoteExactMap(player, travelMap);
        }
        BT.Level.ServerTravel(travelMap, false);
        return "";
    }

    if (BT.Level.Game.bGameEnded) {
        return "The match has ended.";
    }

    activeLevel = client.PlayingLevel;
    if (activeLevel == none) {
        activeLevel = BT.MRI.MapLevel;
    }
    if (weeklyIndex >= 0 && !(BT.RDat.Rec[weeklyIndex].TMN ~= travelMap)
        && (activeLevel == none || activeLevel.MapIndex != weeklyIndex)) {
        errorText = SelectTrialFromMenu(BT, client, weeklyIndex);
        if (errorText != "") {
            return errorText;
        }
    } else if (player.Pawn != none && player.Pawn.Health > 0) {
        return "You are already playing here.";
    } else if (client.bBriefingSpawnPending) {
        FinishArrival(BT, client, true, false);
    } else {
        player.ServerRestartPlayer();
        if (player.Pawn == none && !(BT.Level.Game.bWaitingToStartMatch && player.PlayerReplicationInfo.bReadyToPlay)) {
            return "Could not spawn. Try again.";
        }
    }
    return "";
}

static final function string SelectTrialFromMenu(
    MutBestTimes BT,
    BTClient_ClientReplication client,
    int mapIndex,
    optional bool bRace)
{
    local PlayerController player;
    local string errorText;
    local bool bPendingArrival;

    player = PlayerController(client.Owner);
    bPendingArrival = client.bBriefingSpawnPending;
    if (bPendingArrival) {
        SetArrivalPending(client, player, false);
    }
    errorText = BT.MRI.OnSelectTrialLevel(client, mapIndex, false, bRace);
    if (errorText != "" && bPendingArrival) {
        SetArrivalPending(client, player, true);
    }
    return errorText;
}

static final function HidePendingPawn(Pawn pendingPawn)
{
    pendingPawn.bHidden = true;
    pendingPawn.bCanUse = false;
    pendingPawn.SetCollision(false, false, false);
}

static final function HoldSpawn(PlayerController player)
{
    local Pawn pendingPawn;

    if (!player.PlayerReplicationInfo.bOutOfLives) {
        player.PlayerReplicationInfo.bOutOfLives = true;
    }
    pendingPawn = player.Pawn;
    if (pendingPawn != none) {
        HidePendingPawn(pendingPawn);
        player.UnPossess();
        pendingPawn.Destroy();
        player.SetViewTarget(player);
        player.ClientSetViewTarget(player);
        player.GotoState('PlayerWaiting');
        player.ClientGotoState('PlayerWaiting', 'Begin');
    }
}

private static final function SetArrivalPending(
    BTClient_ClientReplication client,
    PlayerController player,
    bool bPending)
{
    client.bOpenTrialBriefing = bPending;
    client.bBriefingSpawnPending = bPending;
    client.NetUpdateTime = client.Level.TimeSeconds - 1.0;
    if (!player.PlayerReplicationInfo.bOnlySpectator) {
        player.PlayerReplicationInfo.bOutOfLives = bPending;
    }
}

static final function FinishArrival(
    MutBestTimes BT,
    BTClient_ClientReplication client,
    bool bPlay,
    bool bRace)
{
    local PlayerController player;
    local BTClient_LevelReplication trial;
    local string errorText;
    local int recordIndex;

    player = PlayerController(client.Owner);
    if (player == none || player.PlayerReplicationInfo == none) {
        return;
    }

    SetArrivalPending(client, player, false);
    if (player.PlayerReplicationInfo.bOnlySpectator || !bPlay || BT.Level.Game.bGameEnded) {
        return;
    }

    if (!BT.bSoloMap || BT.bGroupMap) {
        player.ServerRestartPlayer();
        return;
    }

    trial = FindImproveLevel(BT, client, recordIndex);
    if (trial != none && BT.MRI.MapLevel == none && client.PlayingLevel != trial) {
        errorText = BT.MRI.OnSelectTrialLevel(client, trial.MapIndex, false, bRace);
        if (errorText == "") {
            return;
        }
        player.ClientMessage(errorText);
    } else if (trial != none && bRace && HasPersonalGhost(BT, trial.MapIndex, recordIndex)) {
        client.BriefingGhostMapId = trial.MapIndex + 1;
    }

    if (BT.Level.Game.bWaitingToStartMatch) {
        player.ServerRestartPlayer();
    } else {
        BT.Level.Game.RestartPlayer(player);
    }
}

private static final function BTClient_LevelReplication FindImproveLevel(
    MutBestTimes BT,
    BTClient_ClientReplication client,
    out int improveRecord)
{
    local BTClient_LevelReplication trial, firstAvailable, bestTrial;
    local int recordIndex, date, bestDate;

    improveRecord = -1;
    trial = BT.MRI.MapLevel;
    if (trial != none) {
        if (trial.MapIndex >= 0 && trial.MapIndex < BT.RDat.Rec.Length) {
            improveRecord = BT.RDat.FindRecordSlot(trial.MapIndex, client.PlayerId);
        }
        return trial;
    }
    for (trial = BT.MRI.BaseLevel; trial != none; trial = trial.NextLevel) {
        if (!trial.IsSupremeLevel() || !trial.HasPlayerStart() || trial.MapIndex < 0 || trial.MapIndex >= BT.RDat.Rec.Length
            || BT.IsTrialLevelLocked(trial, client.PlayerId)) {
            continue;
        }
        if (firstAvailable == none) {
            firstAvailable = trial;
        }
        recordIndex = BT.RDat.FindRecordSlot(trial.MapIndex, client.PlayerId);
        if (recordIndex >= 0) {
            date = class'BTServer_RecordsData'.static.DateToCompactDate(
                BT.RDat.Rec[trial.MapIndex].PSRL[recordIndex].SRD[2],
                BT.RDat.Rec[trial.MapIndex].PSRL[recordIndex].SRD[1],
                BT.RDat.Rec[trial.MapIndex].PSRL[recordIndex].SRD[0]);
            if (bestTrial == none || date > bestDate) {
                bestTrial = trial;
                bestDate = date;
                improveRecord = recordIndex;
            }
        }
    }

    if (bestTrial != none) {
        return bestTrial;
    }
    return firstAvailable;
}

static final function bool HasPersonalGhost(MutBestTimes BT, int mapIndex, int recordIndex)
{
    return recordIndex >= 0 && BT.GhostManager != none && BT.UsedSlot >= 0 && BT.UsedSlot < BT.RDat.Rec.Length
        && mapIndex >= 0 && mapIndex < BT.RDat.Rec.Length && recordIndex < BT.RDat.Rec[mapIndex].PSRL.Length
        && !BT.RDat.Rec[mapIndex].TMGhostDisabled && !BT.RDat.Rec[BT.UsedSlot].TMGhostDisabled
        && (BT.RDat.Rec[mapIndex].PSRL[recordIndex].Flags & 0x08) != 0;
}

static final function CaptureLoginRecap(
    MutBestTimes BT,
    BTClient_ClientReplication client,
    BTRecentRecordsDataManager recentRecords)
{
    local BTClient_ClientReplication.sBriefingRecap recap;
    local int playerSlot, i, medalTotal, holderIndex;
    local array<BTServer_RecentRecordsData.sLostRecord> lostRecords;
    local string line;

    playerSlot = client.myPlayerSlot;
    recap.bHasBaseline = BT.PDat.Player[playerSlot].Played > 1;
    if (recap.bHasBaseline) {
        if (BT.PDat.Player[playerSlot].PLARank > 0 && BT.PDat.Player[playerSlot].LastKnownRank >= 0
            && BT.PDat.Player[playerSlot].LastKnownPoints > 0.0) {
            recap.RatingChange = BT.PDat.Player[playerSlot].PLPoints[0] - BT.PDat.Player[playerSlot].LastKnownPoints;
            recap.RankChange = (BT.PDat.Player[playerSlot].LastKnownRank + 1) - BT.PDat.Player[playerSlot].PLARank;
        }
        if (BT.PDat.Player[playerSlot].LastBriefingPersonalBests > 0) {
            recap.PersonalBests = Max(0, BT.PDat.Player[playerSlot].PersonalBestsSet
                - (BT.PDat.Player[playerSlot].LastBriefingPersonalBests - 1));
        }
    }

    if (recentRecords != none) {
        recap.LostLeads = recentRecords.ConsumeLostRecords(playerSlot + 1, lostRecords);
        for (i = 0; i < lostRecords.Length; ++i) {
            line = lostRecords[i].MapName;
            holderIndex = lostRecords[i].NewHolderId - 1;
            if (holderIndex >= 0 && holderIndex < BT.PDat.Player.Length
                && BT.PDat.Player[holderIndex].PLName != "") {
                line @= "by" @ BT.PDat.Player[holderIndex].PLName;
            }
            line = Repl(class'GameInfo'.static.StripColor(line), "|", "/");
            if (lostRecords[i].TimeGained > 0.0) {
                line = class'BTClient_Interaction'.static.FormatTimeInverted(lostRecords[i].TimeGained) @ line;
            }
            recap.LostMaps $= "|" $ Left(line, 69);
        }
    }

    medalTotal = BT.Medals.GetPlayerMedalTotal(playerSlot);
    if (BT.PDat.Player[playerSlot].LastBriefingMedals > 0) {
        recap.MedalChange = medalTotal - (BT.PDat.Player[playerSlot].LastBriefingMedals - 1);
    }
    recap.Medals = medalTotal;
    BT.PDat.Player[playerSlot].LastBriefingMedals = medalTotal + 1;
    client.BriefingRecap = recap;
    BT.PDat.Player[playerSlot].LastBriefingPersonalBests = BT.PDat.Player[playerSlot].PersonalBestsSet + 1;
}

static final function SendBriefing(MutBestTimes BT, BTClient_ClientReplication client)
{
    local BTClient_ClientReplication.sTrialBriefing briefing;
    local BTClient_ClientReplication.sDailyTrophy trophy;
    local BTChallenges challenges;
    local BTClient_LevelReplication improveLevel;
    local int playerSlot, today, i, improveRecord;
    local string lostMaps;

    playerSlot = client.myPlayerSlot;
    if (playerSlot < 0 || playerSlot >= BT.PDat.Player.Length) {
        return;
    }

    briefing.ServerName = BT.Level.Game.GameReplicationInfo.ServerName;
    briefing.CurrentMap = BT.CurrentMapName;
    briefing.bArrival = client.bOpenTrialBriefing;
    briefing.bImprove = BT.bSoloMap && !BT.bGroupMap;
    if (briefing.bArrival && briefing.bImprove) {
        improveLevel = FindImproveLevel(BT, client, improveRecord);
        if (improveLevel != none && improveLevel.MapIndex >= 0 && improveLevel.MapIndex < BT.RDat.Rec.Length) {
            briefing.ImproveLevel = improveLevel.GetLevelName();
            briefing.bCanRacePersonalBest = HasPersonalGhost(BT, improveLevel.MapIndex, improveRecord);
            briefing.bHasImproveRecord = improveRecord >= 0;
            if (briefing.bHasImproveRecord) {
                briefing.ImprovePersonalTime = BT.RDat.Rec[improveLevel.MapIndex].PSRL[improveRecord].SRT;
                briefing.ImproveRank = class'BTMedals'.static.GetTimeRank(BT.RDat, improveLevel.MapIndex, improveRecord);
                briefing.ImproveMedalMask = class'BTMedals'.static.GetDisplayMask(BT.RDat, improveLevel.MapIndex, improveRecord);
            }
            briefing.ImproveTargetTime = GetTrialTarget(BT, client.PlayerId, improveLevel.MapIndex, improveRecord, briefing.ImproveMedal);
        }
    }
    today = BT.Level.Year*10000 + BT.Level.Month*100 + BT.Level.Day;
    briefing.DailyTrophiesResetSeconds = 86400
        - (BT.Level.Hour*3600 + BT.Level.Minute*60 + BT.Level.Second);
    briefing.Recap = client.BriefingRecap;
    briefing.Recap.Medals = BT.Medals.GetPlayerMedalTotal(playerSlot);
    briefing.Recap.MedalChange += briefing.Recap.Medals - client.BriefingRecap.Medals;
    lostMaps = briefing.Recap.LostMaps;
    briefing.Recap.LostMaps = "";
    briefing.Rank = BT.PDat.Player[playerSlot].PLARank;
    briefing.Rating = BT.PDat.Player[playerSlot].PLPoints[0];
    briefing.RankedRecords = BT.PDat.Player[playerSlot].PLRankedRecords[0];
    if (BT.Ranks != none) {
        briefing.RequiredRecords = BT.Ranks.GetMinPlayerRecords();
    }
    FillWeeklyChallenge(BT, client, briefing);
    client.ClientBeginTrialBriefing(briefing);
    client.ClientSetBriefingLostMaps(Left(lostMaps, 350));
    if (default.MessageExpiresOn == 0 || today <= default.MessageExpiresOn) {
        client.ClientSetBriefingMessage(Left(default.Headline, 72),
            Left(Eval(default.Message != "", default.Message, BT.EventDescription), 360));
        client.ClientSetBriefingLink(Left(default.LinkLabel, 36), Left(default.LinkURL, 200));
    }

    challenges = BT.ChallengesManager;
    if (challenges != none) {
        challenges.GenerateTodayChallenges(BT.Level, BT.RDat, BT.CurrentMapName);
        for (i = 0; i < challenges.TodayChallenges.Length; ++i) {
            trophy.MapName = challenges.TodayChallenges[i];
            trophy.Description = Repl(challenges.DailyChallenge.Description, "%MAPNAME%", trophy.MapName);
            trophy.Credits = challenges.DailyChallenge.Points;
            trophy.bEarned = BT.PDat.HasTrophy(playerSlot,
                Repl(challenges.DailyChallenge.ID, "%MAPNAME%", trophy.MapName));
            client.ClientReceiveDailyTrophy(trophy);
        }
    }
    if (BT.AchievementsManager != none) {
        BT.AchievementsManager.SendMapAchievements(BT.PDat, client);
    }
    client.ClientEndTrialBriefing();
}

private static final function float GetTrialTarget(
    MutBestTimes BT,
    int playerId,
    int mapIndex,
    int recordIndex,
    out string medal)
{
    local float personalTime, targetTime;
    local int mask;
    local byte tier;

    if (recordIndex >= 0) {
        personalTime = BT.RDat.Rec[mapIndex].PSRL[recordIndex].SRT;
        mask = class'BTServer_RecordsData'.static.GetEarnedMedalMask(BT.RDat.Rec[mapIndex].PSRL[recordIndex].Flags);
    }
    targetTime = BT.MedalTarget.GetNextTarget(mapIndex, playerId, personalTime, mask, tier);
    medal = class'BTStaticUtils'.static.GetRecordMedalName(tier);
    return targetTime;
}

private static final function string GetWeeklyTravelMap(BTServer_RecordsData records, int mapIndex)
{
    local int i, j;

    for (i = 0; i < records.Rec.Length; ++i) {
        for (j = 0; j < records.Rec[i].SubLevels.Length; ++j) {
            if (records.Rec[i].SubLevels[j] == mapIndex) {
                return records.Rec[i].TMN;
            }
        }
    }
    return records.Rec[mapIndex].TMN;
}

private static final function FillWeeklyChallenge(
    MutBestTimes BT,
    BTClient_ClientReplication client,
    out BTClient_ClientReplication.sTrialBriefing briefing)
{
    local int mapIndex, recordIndex, i;

    if (default.WeeklyMap == "") {
        return;
    }

    mapIndex = BT.RDat.FindRecord(default.WeeklyMap);
    if (mapIndex == -1) {
        return;
    }

    briefing.WeeklyMap = BT.RDat.Rec[mapIndex].TMN;
    briefing.PreviewMap = GetWeeklyTravelMap(BT.RDat, mapIndex);
    briefing.WeeklyMapId = mapIndex + 1;

    recordIndex = BT.RDat.FindRecordSlot(mapIndex, client.PlayerId);
    briefing.bWeeklyRanked = BT.RDat.IsRankedMap(mapIndex);
    if (recordIndex >= 0) {
        briefing.WeeklyRank = class'BTMedals'.static.GetTimeRank(BT.RDat, mapIndex, recordIndex);
        briefing.PersonalTime = BT.RDat.Rec[mapIndex].PSRL[recordIndex].SRT;
    }

    briefing.TargetTime = GetTrialTarget(BT, client.PlayerId, mapIndex, recordIndex, briefing.TargetMedal);

    if (!BT.RDat.Rec[mapIndex].TMGhostDisabled) {
        for (i = 0; i < BT.RDat.Rec[mapIndex].PSRL.Length; ++i) {
            if ((BT.RDat.Rec[mapIndex].PSRL[i].Flags & 0x08) != 0) {
                briefing.GhostPlayerId = BT.RDat.Rec[mapIndex].PSRL[i].PLs;
                break;
            }
        }
    }
}
