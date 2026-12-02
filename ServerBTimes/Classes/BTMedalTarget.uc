class BTMedalTarget extends Info;

var MutBestTimes BT;
var private BTServer_RecordsData RecordsData;
var private array<float> MapTimeSums;
var private array<int> MapParents;
var int Revision;

event PostBeginPlay()
{
    BT = MutBestTimes(Owner);
    RecordsData = BT.RDat;
}

final function BeginCache()
{
    ++Revision;
    MapTimeSums.Length = 0;
    MapTimeSums.Length = RecordsData.Rec.Length;
}

final function UpdateMapTimeSum(int mapIndex, float delta)
{
    if (mapIndex >= MapTimeSums.Length) {
        MapTimeSums.Length = RecordsData.Rec.Length;
    }
    MapTimeSums[mapIndex] += delta;
}

final function Rebuild()
{
    local int i, j;

    BeginCache();
    for (i = 0; i < BT.PDat.Player.Length; ++i) {
        BT.PDat.Player[i].Records.Length = 0;
    }
    for (i = 0; i < RecordsData.Rec.Length; ++i) {
        if (!RecordsData.Rec[i].bMapIsActive && !BT.bDebugMode) {
            continue;
        }
        for (j = 0; j < RecordsData.Rec[i].PSRL.Length; ++j) {
            MapTimeSums[i] += RecordsData.Rec[i].PSRL[j].SRT;
            BT.PDat.AppendCachedRecord(RecordsData.Rec[i].PSRL[j].PLs - 1, i, j);
        }
    }
    CacheMapParents();
}

final function CacheMapParents()
{
    local int i, j, levelIndex;

    MapParents.Length = 0;
    MapParents.Length = RecordsData.Rec.Length;
    for (i = 0; i < RecordsData.Rec.Length; ++i) {
        for (j = 0; j < RecordsData.Rec[i].SubLevels.Length; ++j) {
            levelIndex = RecordsData.Rec[i].SubLevels[j];
            if (levelIndex >= 0 && levelIndex < MapParents.Length) {
                MapParents[levelIndex] = i + 1;
            }
        }
    }
}

final function int GetPersonalRecordCount(int playerIndex)
{
    if (playerIndex >= 0 && playerIndex < BT.PDat.Player.Length) {
        return BT.PDat.Player[playerIndex].Records.Length;
    }
    return 0;
}

// The cached position is a hint. A faster time can shift that row to a different player.
static final function int ResolveRecordIndex(
    BTServer_RecordsData records,
    int mapIndex,
    int playerId,
    int cachedPosition)
{
    if (cachedPosition >= 0 && cachedPosition < records.Rec[mapIndex].PSRL.Length
        && records.Rec[mapIndex].PSRL[cachedPosition].PLs == playerId) {
        return cachedPosition;
    }
    return records.FindRecordSlot(mapIndex, playerId);
}

final function int TravelMapIndex(int mapIndex)
{
    if (mapIndex < MapParents.Length && MapParents[mapIndex] != 0) {
        return MapParents[mapIndex] - 1;
    }
    return mapIndex;
}

final function bool BuildTarget(
    int playerIndex,
    int index,
    out BTClient_ClientReplication.sMedalTargetRow row)
{
    local BTServer_RecordsData.sSoloRecord record;
    local BTServer_VotingHandler voting;
    local int reference, mapIndex, recordIndex;

    if (index < 0 || index >= GetPersonalRecordCount(playerIndex)) {
        return false;
    }
    reference = BT.PDat.Player[playerIndex].Records[index];
    mapIndex = reference >>> 16;
    if (mapIndex >= RecordsData.Rec.Length || !RecordsData.IsRankedMap(mapIndex)) {
        return false;
    }

    recordIndex = ResolveRecordIndex(RecordsData, mapIndex, playerIndex + 1, reference & 0x0000FFFF);
    if (recordIndex < 0) {
        return false;
    }
    if (recordIndex != (reference & 0x0000FFFF)) {
        BT.PDat.Player[playerIndex].Records[index] = (mapIndex << 16) | (recordIndex & 0x0000FFFF);
    }
    record = RecordsData.Rec[mapIndex].PSRL[recordIndex];
    row.MedalMask = byte(class'BTServer_RecordsData'.static.GetEarnedMedalMask(record.Flags));
    row.TargetTime = GetNextTarget(mapIndex, playerIndex + 1, record.SRT, row.MedalMask, row.TargetTier);
    if (row.TargetTime <= 0.0) {
        return false;
    }
    row.MapIndex = mapIndex;
    row.MapName = RecordsData.Rec[mapIndex].TMN;
    row.PersonalTime = record.SRT;
    row.bPinned = BT.PDat.IsMedalTargetPinned(playerIndex + 1, mapIndex + 1);
    row.bHere = RecordsData.Rec[TravelMapIndex(mapIndex)].TMN ~= BT.CurrentMapName;
    row.bCanRace = row.bHere && (record.Flags & 0x08) != 0 && BT.bSoloMap && BT.GhostManager != none
        && !RecordsData.Rec[mapIndex].TMGhostDisabled;
    voting = BTServer_VotingHandler(Level.Game.VotingHandler);
    if (voting != none) {
        row.Difficulty = voting.GetTierCategory(RecordsData.Rec[mapIndex].MapTier);
        if (RecordsData.Rec[mapIndex].MapTier <= 0.0) {
            row.Difficulty = 255;
        }
    }
    return true;
}

final function float GetMeanTime(int mapIndex)
{
    if (RecordsData.Rec[mapIndex].PSRL.Length > 0 && mapIndex < MapTimeSums.Length) {
        return MapTimeSums[mapIndex]/RecordsData.Rec[mapIndex].PSRL.Length;
    }
    return 0.0;
}

final function float GetNextTarget(
    int mapIndex,
    int playerId,
    float personalTime,
    int medals,
    out byte tier)
{
    if (mapIndex < 0 || mapIndex >= MapTimeSums.Length) {
        tier = 0;
        return 0.0;
    }
    return CalculateNextTarget(RecordsData, mapIndex, playerId, personalTime, medals, MapTimeSums[mapIndex], tier);
}

// A candidate can tie the kth other time and receive that tier using competition rank.
static final function float CalculateNextTarget(
    BTServer_RecordsData records,
    int mapIndex,
    int playerId,
    float personalTime,
    int medals,
    float timeSum,
    out byte tier)
{
    local int i, competitors, rankLimit, ticks, count, projectedCount;
    local float boundary, meanBoundary, maximum, wholeSeconds, candidate, otherSum;
    local bool bStrict;

    tier = 0;
    if (!records.IsRankedMap(mapIndex)) {
        return 0.0;
    }
    for (i = 6; i > 0; --i) {
        if ((medals & (1 << (i - 1))) != 0) {
            break;
        }
    }
    if (i >= 6) {
        return 0.0;
    }
    tier = byte(i + 1);
    count = records.Rec[mapIndex].PSRL.Length;
    // The first six slots are enough to find the qualifying time, excluding the player's current PB.
    rankLimit = Min(5, 7 - tier);
    for (i = 0; i < count; ++i) {
        if (records.Rec[mapIndex].PSRL[i].PLs != playerId) {
            ++competitors;
            if (competitors == rankLimit) {
                boundary = records.Rec[mapIndex].PSRL[i].SRT;
                break;
            }
        }
    }
    if (boundary <= 0.0) {
        boundary = personalTime;
    }
    if (tier == 1) {
        // Sapphire can come from either the mean-time rule or inheritance from Iron.
        otherSum = timeSum - personalTime;
        projectedCount = count + int(personalTime <= 0.0);
        meanBoundary = otherSum/(projectedCount - 1);
        bStrict = true;
    }

    maximum = FMax(boundary, meanBoundary);
    if (personalTime > 0.0) {
        maximum = FMin(maximum, personalTime);
    }

    // Show a target the player can actually hit at the precision of the displayed time.
    wholeSeconds = int(maximum);
    ticks = Round((maximum - wholeSeconds)*1000.0) + 1;
    candidate = wholeSeconds + float(ticks)/1000.0;
    while (candidate > 0.0) {
        if ((personalTime <= 0.0 || candidate < personalTime)
            && (candidate <= boundary || (bStrict && candidate < (otherSum + candidate)/projectedCount))) {
            return candidate;
        }
        --ticks;
        candidate = wholeSeconds + float(ticks)/1000.0;
    }
    return 0.0;
}

final function Request(BTClient_ClientReplication client, int requestId, int page, byte tier, byte difficulty, bool bPinned)
{
    local BTMedalTargetQuery query;
    local BTServer_VotingHandler voting;
    local int i;

    if (!client.bSentMedalTargetDifficulties) {
        client.bSentMedalTargetDifficulties = true;
        voting = BTServer_VotingHandler(Level.Game.VotingHandler);
        if (voting != none) {
            for (i = 0; i < Min(253, voting.MapVoteDifficultyCategories.Length); ++i) {
                client.ClientAddMedalTargetDifficulty(byte(i + 1), voting.MapVoteDifficultyCategories[i].Label);
            }
        }
        client.ClientAddMedalTargetDifficulty(255, "Unrated");
    }

    query = FindClientQuery(client);
    if (query == none) {
        query = Spawn(class'BTMedalTargetQuery', client);
        if (query == none) {
            return;
        }
        query.Target = self;
    }
    query.RequestPage(requestId, page, tier, difficulty, bPinned);
}

private function BTMedalTargetQuery FindClientQuery(BTClient_ClientReplication client)
{
    local BTMedalTargetQuery query;

    foreach DynamicActors(class'BTMedalTargetQuery', query) {
        if (query.Owner == client) {
            return query;
        }
    }
    return none;
}

final function Act(BTClient_ClientReplication client, int requestId, int mapIndex, string mapName, byte action)
{
    local int recordIndex;
    local string status;
    local bool bPinned;
    local BTMedalTargetQuery query;

    if (mapIndex < 0 || mapIndex >= RecordsData.Rec.Length || RecordsData.Rec[mapIndex].TMN != mapName
        || !RecordsData.IsRankedMap(mapIndex)) {
        status = "That trial is no longer available.";
    } else {
        recordIndex = RecordsData.FindRecordSlot(mapIndex, client.PlayerId);
        if (recordIndex < 0) {
            status = "Set a personal best on this trial first.";
        } else if (action == 1) {
            if (BT.PDat.ToggleMedalTargetPin(client.myPlayerSlot + 1, mapIndex + 1)) {
                BT.PDatManager.MarkDirty();
                bPinned = BT.PDat.IsMedalTargetPinned(client.myPlayerSlot + 1, mapIndex + 1);
                query = FindClientQuery(client);
                if (query != none) {
                    query.UpdatePinState(mapIndex, mapName, bPinned);
                }
            } else {
                status = "You can pin up to 32 trials.";
            }
        } else if (action == 2) {
            if (!BT.bSoloMap || BT.GhostManager == none || RecordsData.Rec[mapIndex].TMGhostDisabled
                || (RecordsData.Rec[mapIndex].PSRL[recordIndex].Flags & 0x08) == 0) {
                status = "This personal best has no racing ghost.";
            } else {
                status = Play(client, mapIndex, true);
            }
        } else {
            status = Play(client, mapIndex, false);
        }
    }
    client.ClientMedalTargetActionResult(requestId, status, bPinned);
}

private function string Play(BTClient_ClientReplication client, int mapIndex, bool bRace)
{
    local PlayerController player;
    local BTClient_LevelReplication target, current;
    local string travelMap;

    player = PlayerController(client.Owner);
    travelMap = RecordsData.Rec[TravelMapIndex(mapIndex)].TMN;
    if (player == none || player.PlayerReplicationInfo == none || player.PlayerReplicationInfo.bOnlySpectator) {
        return "Join the match first.";
    }
    if (Level.bLevelChange || Level.NextURL != "") {
        return "A map change is underway.";
    }
    if (!(travelMap ~= BT.CurrentMapName)) {
        if (bRace) {
            return "Open this trial before racing its ghost.";
        }
        if (Level.NetMode == NM_Standalone) {
            Level.ServerTravel(travelMap, false);
            return "";
        }
        return class'BTServer_VotingCommands'.static.VoteExactMap(player, travelMap);
    }

    target = BT.GetObjectiveLevelByIndex(mapIndex);
    if (target == none || Level.Game.bGameEnded) {
        return "That trial is unavailable in this match.";
    }
    current = client.PlayingLevel;
    if (current == none) {
        current = BT.MRI.MapLevel;
    }
    if (target != current) {
        return class'BTTrialBriefing'.static.SelectTrialFromMenu(BT, client, mapIndex, bRace);
    }
    if (client.bBriefingSpawnPending) {
        class'BTTrialBriefing'.static.FinishArrival(BT, client, true, bRace);
    } else if (bRace) {
        BT.Mutate("recordghost" @ (mapIndex + 1) @ client.PlayerId, player);
    } else if (player.Pawn == none) {
        player.ServerRestartPlayer();
    }
    return "";
}

defaultproperties
{
    RemoteRole=ROLE_None
}
