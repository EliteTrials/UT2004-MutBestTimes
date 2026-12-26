//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTServer_VotingHandler extends xVotingHandler;

const COMPETITIVEMODE = "*-CompetitiveMode";
const ASTERIKPREFIX = "*";
const MAX_DIFFICULTY_CATEGORIES = 253;
const VOTE_OPTIONS_CATEGORY = 255;
const MAP_BUCKETS = 257;

struct sMapVoteDifficultyCategory
{
    var string Label;
    var float MaxTier;
    var Color Tint;
};

struct sMapVoteCategoryCatalog
{
    var array<int> VoteIndices;
};

struct sMapVoteModeCatalog
{
    var array<sMapVoteCategoryCatalog> Categories;
    var array<int> VoteIndices;
    var string Prefix;
    var bool bBuilt;
};

struct sMapVoteMapIndices
{
    var int MapIndex;
    var array<int> Sublevels;
};

var() globalconfig array<sMapVoteDifficultyCategory> MapVoteDifficultyCategories;
var private array<sMapVoteDifficultyCategory> DefaultMapVoteDifficultyCategories;
var private transient array<sMapVoteModeCatalog> MapVoteModeCatalogs;
var private transient array<sMapVoteMapIndices> MapVoteMapIndices;
var private transient array<BTClient_VRI> MapVoteStreams;
var private int MapVoteStreamCursor;
var private transient BTServer_RecordsData MapVoteRecordsSource;
var private transient int MapVoteMapCount, MapVoteTrophyDate;

var() globalconfig array<string> RandomMapModes;
var() globalconfig int QuickStartLimit;

var MutBestTimes BT;

var int QuickStarts;

struct sMapData
{
    var string Map;
    var int R;
};
var globalconfig array<sMapData> MapData;

var int ThisMapDSlot;
var bool bThisMapHasD;

var protected transient bool bAdminForced;

private function QueueMapVoteStream(BTClient_VRI vri)
{
    local int i;

    for (i = 0; i < MapVoteStreams.Length; ++i) {
        if (MapVoteStreams[i] == vri) {
            return;
        }
    }
    MapVoteStreams[MapVoteStreams.Length] = vri;
}

event Tick(float deltaTime)
{
    local BTClient_VRI vri;

    super.Tick(deltaTime);
    while (MapVoteStreams.Length > 0) {
        if (MapVoteStreamCursor >= MapVoteStreams.Length) {
            MapVoteStreamCursor = 0;
        }
        vri = MapVoteStreams[MapVoteStreamCursor];
        if (vri == none || vri.bDeleteMe) {
            MapVoteStreams.Remove(MapVoteStreamCursor, 1);
            continue;
        }

        if (vri.StreamMapVotePage()) {
            ++MapVoteStreamCursor;
        } else {
            MapVoteStreams.Remove(MapVoteStreamCursor, 1);
        }
        // All active clients share one slice. Rotate the starting client for fairness.
        return;
    }
}

event Reset()
{
    super.Reset();
    bAdminForced = false; // Admins may also have voten something that doesn't involve map traveling.
}

// Small fix
event Timer()
{
    local int i;

    if(Level.bLevelChange)
    {
        if( Level.NextSwitchCountdown <= 0 )
        {
            ClearAllVotes();
            Level.bLevelChange = false;

            Level.Game.Broadcast(self,"Failed to travel. Please vote another map!");
        }
        return;
    }

    if(ScoreBoardTime > -1)
    {
        if(ScoreBoardTime == 0)
            OpenAllVoteWindows();
        ScoreBoardTime--;
        return;
    }
    TimeLeft--;

    if(TimeLeft == 60 || TimeLeft == 30 || TimeLeft == 20 || TimeLeft == 10)  // play announcer count down voice
    {
        for( i=0; i<MVRI.Length; i++)
            if(MVRI[i] != none && MVRI[i].PlayerOwner != none )
                MVRI[i].PlayCountDown(TimeLeft);
    }

    if(TimeLeft == 0)  // force level switch if time limit is up
        TallyVotes(true);   // if no-one has voted a random map will be choosen
}

final function array<string> GetRandomMapModePrefixes( string randomMode )
{
    local int i;
    local array<string> modes;

    for( i = 0; i < RandomMapModes.Length; ++ i )
    {
        Split( RandomMapModes[i], "|", modes );
        if( modes[0] ~= randomMode )
        {
            modes.Remove( 0, 1 );
            return modes;
        }
    }
    modes.Length = 0;
    return modes;
}

final function bool IsRandom( string mapName, out array<string> randomModes )
{
    local int i;

    i = InStr( Locs(mapName), "random:" );
    if( i == -1 )
        return false;

    i += Len("random:");
    randomModes = GetRandomMapModePrefixes( Mid( mapName, i ) );
    return true;
}

final function bool GetRandomMapByPrefix( array<string> prefixes, out int mapIndex )
{
    local int i, j, prefixIndex;
    local array<int> selections;

    if( prefixes.Length == 0 )
        return false;

    for( i = 0; i < MapCount; ++ i )
    {
        if( !MapList[i].bEnabled )
            continue;

        prefixIndex = InStr( MapList[i].MapName, "-" );
        if( prefixIndex == -1 || InStr( Locs(MapList[i].MapName), Len(Left( MapList[i].MapName, prefixIndex ) $ "-Random:") ) != -1 )
            continue;

        for( j = 0; j < prefixes.Length; ++ j )
        {
            if( Left( MapList[i].MapName, Len(prefixes[j]) ) ~= prefixes[j] || (prefixes[j] ~= "ShieldGun" && InStr( Locs(MapList[i].MapName), "shieldgun" ) != -1) )
            {
                selections.Insert( 0, 1 );
                selections[0] = i;
            }
        }
    }

    if( selections.Length == 0 )
        return false;

    mapIndex = selections[Rand( selections.Length-1 )];
    return true;
}

Function AddMapVoteReplicationInfo( PlayerController Player )
{
    local BTClient_VRI VRI;

    log("___Spawning VotingReplicationInfo",'MapVoteDebug');
    VRI = Spawn( Class'BTClient_VRI', Player,, Player.Location );
    if( VRI == None )
    {
        Log("___Failed to spawn VotingReplicationInfo",'MapVote');
        return;
    }

    VRI.PlayerID = Player.PlayerReplicationInfo.PlayerID;
    VRI.CRI = BT.GetRep(Player);
    VRI.BuildMapVoteItem = BuildMapVoteItem;
    VRI.BuildMapVoteSublevel = BuildMapVoteSublevel;
    VRI.BuildMapVoteQuery = BuildMapVoteQuery;
    VRI.BuildMapVoteCategories = BuildMapVoteCategories;
    VRI.QueueMapVoteStream = QueueMapVoteStream;
    VRI.ApplyMapVoteTier = ApplyMapVoteTier;
    MVRI[MVRI.Length] = VRI;
}

function bool IsValidVote(int mapIndex, int gameIndex)
{
    return !BT.bQuickStart && IsVoteIndexValid(mapIndex) && IsVoteModeValid(gameIndex)
        && MatchesVoteMode(mapIndex, gameIndex);
}

private function bool IsVoteIndexValid(int mapIndex)
{
    return mapIndex >= 0 && mapIndex < MapCount;
}

private function bool IsVoteModeValid(int gameIndex)
{
    return gameIndex >= 0 && gameIndex < GameConfig.Length;
}

private function bool MatchesVoteMode(int mapIndex, int gameIndex)
{
    return class'BTClient_MapVoteMultiColumnList'.static.MatchesVotingMode(
        MapList[mapIndex].MapName, GameConfig[gameIndex].Prefix);
}

function SubmitMapVote(int MapIndex, int GameIndex, Actor Voter)
{
    local int Index, VoteCount, PrevMapVote, PrevGameVote;
    local PlayerController player;

    player = PlayerController(Voter);
    if (Level.bLevelChange || bLevelSwitchPending || player == none
        || player.PlayerReplicationInfo == none || !IsVoteIndexValid(MapIndex) || !IsVoteModeValid(GameIndex)) {
        return;
    }

    if (BT.bQuickStart) {
        player.ClientMessage("Voting is currently disabled, please try again in a moment!");
        return;
    }

    if (!MatchesVoteMode(MapIndex, GameIndex)) {
        player.ClientMessage("Map" @ MapList[MapIndex].MapName @ "doesn't match the current game("
            @ GameConfig[GameIndex].GameName @ ") filter!");
        return;
    }

    Index = GetMVRIIndex(player);
    if (Index < 0 || (MVRI[Index].GameVote == GameIndex && MVRI[Index].MapVote == MapIndex)) {
        return;
    }

    if( !PlayerController(Voter).PlayerReplicationInfo.bAdmin )
    {
        if( PlayerController(Voter).PlayerReplicationInfo.bOnlySpectator )
        {
            // Spectators cant vote
            PlayerController(Voter).ClientMessage(lmsgSpectatorsCantVote);
            return;
        }

        // check for invalid map, invalid gametype, player isnt revoting same as previous vote, and map choosen isnt disabled
        if( !MapList[MapIndex].bEnabled )
        {
            PlayerController(Voter).ClientMessage( "You cannot vote for a disabled map!" );
            return;
        }

        PrevMapVote = MVRI[Index].MapVote;
        PrevGameVote = MVRI[Index].GameVote;
        MVRI[Index].MapVote = MapIndex;
        MVRI[Index].GameVote = GameIndex;
    }
    else
    {
        TextMessage = lmsgAdminMapChange;
        TextMessage = Repl(TextMessage, "%mapname%", MapList[MapIndex].MapName $ "(" $ GameConfig[GameIndex].Acronym $ ")");
        Level.Game.Broadcast(self,TextMessage);
        log("Admin has forced map switch to " $ MapList[MapIndex].MapName $ "(" $ GameConfig[GameIndex].Acronym $ ")",'MapVote');
        CloseAllVoteWindows();
        bAdminForced = true;

        ClearAllVotes();
        VoteCount = 1;
        PrevMapVote = MVRI[Index].MapVote;
        PrevGameVote = MVRI[Index].GameVote;
        MVRI[Index].MapVote = MapIndex;
        MVRI[Index].GameVote = GameIndex;
    }

    if( !bAdminForced )
    {
        if(bAccumulationMode)
        {
            if(bScoreMode)
            {
                VoteCount = GetAccVote(PlayerController(Voter)) + int(GetPlayerScore(PlayerController(Voter)));
                TextMessage = lmsgMapVotedForWithCount;
                TextMessage = repl(TextMessage, "%playername%", PlayerController(Voter).PlayerReplicationInfo.PlayerName );
                TextMessage = repl(TextMessage, "%votecount%", string(VoteCount) );
                TextMessage = repl(TextMessage, "%mapname%", MapList[MapIndex].MapName $ "(" $ GameConfig[GameIndex].Acronym $ ")" );
                Level.Game.Broadcast(self,TextMessage);
            }
            else
            {
                VoteCount = GetAccVote(PlayerController(Voter)) + 1;
                TextMessage = lmsgMapVotedForWithCount;
                TextMessage = repl(TextMessage, "%playername%", PlayerController(Voter).PlayerReplicationInfo.PlayerName );
                TextMessage = repl(TextMessage, "%votecount%", string(VoteCount) );
                TextMessage = repl(TextMessage, "%mapname%", MapList[MapIndex].MapName $ "(" $ GameConfig[GameIndex].Acronym $ ")" );
                Level.Game.Broadcast(self,TextMessage);
            }
        }
        else
        {
            if(bScoreMode)
            {
                VoteCount = int(GetPlayerScore(PlayerController(Voter)));
                TextMessage = lmsgMapVotedForWithCount;
                TextMessage = repl(TextMessage, "%playername%", PlayerController(Voter).PlayerReplicationInfo.PlayerName );
                TextMessage = repl(TextMessage, "%votecount%", string(VoteCount) );
                TextMessage = repl(TextMessage, "%mapname%", MapList[MapIndex].MapName $ "(" $ GameConfig[GameIndex].Acronym $ ")" );
                Level.Game.Broadcast(self,TextMessage);
            }
            else
            {
                VoteCount =  1;
                TextMessage = lmsgMapVotedFor;
                TextMessage = repl(TextMessage, "%playername%", PlayerController(Voter).PlayerReplicationInfo.PlayerName );
                TextMessage = repl(TextMessage, "%mapname%", MapList[MapIndex].MapName $ "(" $ GameConfig[GameIndex].Acronym $ ")" );
                Level.Game.Broadcast(self,TextMessage);
            }
        }
    }
    UpdateVoteCount(MapIndex, GameIndex, VoteCount);
    if( PrevMapVote > -1 && PrevGameVote > -1 )
        UpdateVoteCount(PrevMapVote, PrevGameVote, -MVRI[Index].VoteCount); // undo previous vote
    MVRI[Index].VoteCount = VoteCount;
    TallyVotes(false);
}

// TAKEN FROM:xVotingHandler -- Removed logs and added RandomVotes
function LoadMapList()
{
    local int i,EnabledMapCount;
    local MapListLoader Loader;

    if (MapVoteDifficultyCategories.Length == 0 || UsesPreviousDifficultyDefaults(MapVoteDifficultyCategories)) {
        MapVoteDifficultyCategories = DefaultMapVoteDifficultyCategories;
    }
    MapList.Length = 0; // clear
    MapCount = 0;

    MapVoteHistoryClass = class<MapVoteHistory>(DynamicLoadObject(MapVoteHistoryType, class'Class'));
    History = new(None,"MapVoteHistory"$string(ServerNumber)) MapVoteHistoryClass;
    if(History == None) // Failed to spawn MapVoteHistory
        History = new(None,"MapVoteHistory"$string(ServerNumber)) class'MapVoteHistory_INI';

    if(GameConfig.Length == 0)
    {
        bAutoDetectMode = true;
        // default to ONLY current game type and maps
        GameConfig.Length = 1;
        GameConfig[0].GameClass = string(Level.Game.Class);
        GameConfig[0].Prefix = Level.Game.MapPrefix;
        GameConfig[0].Acronym = Level.Game.Acronym;
        GameConfig[0].GameName = Level.Game.GameName;
        GameConfig[0].Mutators="";
        GameConfig[0].Options="";
    }
    MapCount = 0;

    BT = class'BTUtils'.static.GetBT( Level );
    if( BT == none) {
        Error("Spawned voting handler without the presence of MutBestTimes");
        return;
    }

    if( BT.AllowCompetitiveMode() )
    {
        for( i = 0; i < GameConfig.Length; ++ i )
        {
            if( InStr( GameConfig[i].Prefix, "," $ ASTERIKPREFIX ) == -1 )
            {
                GameConfig[i].Prefix $= "," $ ASTERIKPREFIX;
            }
        }
    }
    // ..

    Loader = Spawn( class<MapListLoader>(DynamicLoadObject(MapListLoaderType, class'Class')) );

    if(Loader == None) // Failed to spawn MapListLoader
        Loader = spawn(class'DefaultMapListLoader'); // default

    PopulateMapList(Loader);

    // NEW
    // AddRandomVotes();
    AddOtherVotes();
    CheckMapData();
    // ..

    History.Save();

    if(bEliminationMode)
    {
        // Count the Remaining Enabled maps
        EnabledMapCount = 0;
        for(i=0;i<MapCount;i++)
        {
            if(MapList[i].bEnabled)
                EnabledMapCount++;
        }
        if(EnabledMapCount < MinMapCount || EnabledMapCount == 0)
        {
            log("Elimination Mode Reset/Reload.",'MapVote');
            RepeatLimit = 0;
            MapList.Length = 0;
            MapCount = 0;
            SaveConfig();
            PopulateMapList(Loader);

            // AddRandomVotes();
            AddOtherVotes();
            CheckMapData();
        }
    }

    Loader.Destroy();
    InvalidateMapVoteCatalog(true);
    if (CanBuildMapVoteCatalog()) {
        CacheMapVoteMapIndices();
        for (i = 0; i < GameConfig.Length; ++i) {
            CacheMapVoteMode(i);
        }
    }
}

private function PopulateMapList(MapListLoader loader)
{
    local DefaultMapListLoader stockLoader;
    local array<string> installedMaps, prefixes;
    local string mapPrefixes;
    local int i, j;

    stockLoader = DefaultMapListLoader(loader);
    if (loader.Class != class'DefaultMapListLoader' || stockLoader.bUseMapList) {
        loader.LoadMapList(self);
        return;
    }

    mapPrefixes = stockLoader.MapNamePrefixes;
    if (mapPrefixes == "") {
        for (i = 0; i < GameConfig.Length; ++i) {
            if (i > 0) {
                mapPrefixes $= ",";
            }
            mapPrefixes $= GameConfig[i].Prefix;
        }
    }
    Split(Caps(mapPrefixes), ",", prefixes);
    BT.GetInstalledMaps(installedMaps);
    for (i = 0; i < prefixes.Length; ++i) {
        for (j = 0; j < installedMaps.Length; ++j) {
            if (MatchesInstalledMapPrefix(Caps(installedMaps[j]), prefixes[i])) {
                AddMap(installedMaps[j], "", "");
            }
        }
    }
}

private static function bool MatchesInstalledMapPrefix(string mapName, string prefix)
{
    local int mapPosition, prefixPosition, fallbackPrefix, fallbackMap;
    local int mapLength, prefixLength;
    local string token;

    if (InStr(prefix, "*") < 0 && InStr(prefix, "?") < 0) {
        return Left(mapName, Len(prefix)) == prefix;
    }

    mapLength = Len(mapName);
    prefixLength = Len(prefix);
    fallbackPrefix = -1;
    while (mapPosition < mapLength && prefixPosition < prefixLength) {
        token = Mid(prefix, prefixPosition, 1);
        if (token == "*") {
            fallbackPrefix = ++prefixPosition;
            fallbackMap = mapPosition;
        } else if (token == "?" || token == Mid(mapName, mapPosition, 1)) {
            ++prefixPosition;
            ++mapPosition;
        } else if (fallbackPrefix >= 0) {
            prefixPosition = fallbackPrefix;
            mapPosition = ++fallbackMap;
        } else {
            return false;
        }
    }
    while (prefixPosition < prefixLength && Mid(prefix, prefixPosition, 1) == "*") {
        ++prefixPosition;
    }
    return prefixPosition == prefixLength;
}

private function CacheMapVoteMapIndices()
{
    local array<int> nextMap, sublevelHub;
    local int firstMap[257];
    local int voteIndex, mapIndex, bucket, i, sublevelIndex;

    if (MapVoteRecordsSource == BT.RDat && MapVoteMapCount == BT.RDat.Rec.Length
        && MapVoteMapIndices.Length == MapCount) {
        return;
    }

    MapVoteRecordsSource = BT.RDat;
    MapVoteMapCount = BT.RDat.Rec.Length;
    nextMap.Length = MapVoteMapCount;
    sublevelHub.Length = MapVoteMapCount;
    for (mapIndex = MapVoteMapCount - 1; mapIndex >= 0; --mapIndex) {
        bucket = GetMapRecordBucket(BT.RDat.Rec[mapIndex].TMN);
        nextMap[mapIndex] = firstMap[bucket];
        firstMap[bucket] = mapIndex + 1;
    }

    MapVoteMapIndices.Length = MapCount;
    for (voteIndex = 0; voteIndex < MapCount; ++voteIndex) {
        MapVoteMapIndices[voteIndex].MapIndex = -1;
        MapVoteMapIndices[voteIndex].Sublevels.Length = 0;
        bucket = GetMapRecordBucket(MapList[voteIndex].MapName);
        for (mapIndex = firstMap[bucket] - 1; mapIndex >= 0; mapIndex = nextMap[mapIndex] - 1) {
            if (BT.RDat.Rec[mapIndex].TMN ~= MapList[voteIndex].MapName) {
                MapVoteMapIndices[voteIndex].MapIndex = mapIndex;
                break;
            }
        }
        if (mapIndex < 0) {
            continue;
        }
        for (i = 0; i < BT.RDat.Rec[mapIndex].SubLevels.Length; ++i) {
            sublevelIndex = BT.RDat.Rec[mapIndex].SubLevels[i];
            if (sublevelIndex < 0 || sublevelIndex >= MapVoteMapCount || sublevelIndex == mapIndex
                || sublevelHub[sublevelIndex] == voteIndex + 1 || BT.RDat.Rec[sublevelIndex].TMN == "") {
                continue;
            }
            sublevelHub[sublevelIndex] = voteIndex + 1;
            bucket = MapVoteMapIndices[voteIndex].Sublevels.Length;
            MapVoteMapIndices[voteIndex].Sublevels.Length = bucket + 1;
            MapVoteMapIndices[voteIndex].Sublevels[bucket] = sublevelIndex;
        }
    }
}

private static function int GetMapRecordBucket(string mapName)
{
    mapName = Locs(mapName);
    return (Len(mapName)*89 + Asc(mapName)*37 + Asc(Mid(mapName, 4, 1))*19 + Asc(Right(mapName, 1))) % MAP_BUCKETS;
}

private function CacheMapVoteMode(int modeIndex)
{
    local array<string> prefixes;
    local int voteIndex, count, categoryIndex, i;
    local byte categoryId;
    local string prefix;

    // The slot after the configured game modes is the union catalog.
    if (MapVoteModeCatalogs.Length <= GameConfig.Length) {
        MapVoteModeCatalogs.Length = GameConfig.Length + 1;
    }
    if (modeIndex == GameConfig.Length) {
        for (i = 0; i < GameConfig.Length; ++i) {
            if (GameConfig[i].Prefix != "") {
                if (prefix != "") {
                    prefix $= ",";
                }
                prefix $= GameConfig[i].Prefix;
            }
        }
    } else {
        prefix = GameConfig[modeIndex].Prefix;
    }
    if (MapVoteModeCatalogs[modeIndex].bBuilt && MapVoteModeCatalogs[modeIndex].Prefix == prefix) {
        return;
    }

    Split(Locs(prefix), ",", prefixes);
    MapVoteModeCatalogs[modeIndex].Prefix = prefix;
    MapVoteModeCatalogs[modeIndex].bBuilt = true;
    MapVoteModeCatalogs[modeIndex].VoteIndices.Length = 0;
    MapVoteModeCatalogs[modeIndex].Categories.Length = 0;
    MapVoteModeCatalogs[modeIndex].Categories.Length = Min(MapVoteDifficultyCategories.Length, MAX_DIFFICULTY_CATEGORIES) + 2;
    for (voteIndex = 0; voteIndex < MapCount; ++voteIndex) {
        if (class'BTClient_MapVoteMultiColumnList'.static.MatchesVotingPrefixes(MapList[voteIndex].MapName, prefixes)) {
            MapVoteModeCatalogs[modeIndex].VoteIndices[count++] = voteIndex;
            categoryId = GetMapVoteCategory(voteIndex);
            if (categoryId != VOTE_OPTIONS_CATEGORY) {
                categoryIndex = MapVoteModeCatalogs[modeIndex].Categories[categoryId].VoteIndices.Length;
                MapVoteModeCatalogs[modeIndex].Categories[categoryId].VoteIndices[categoryIndex] = voteIndex;
            }
        }
    }
}

private static function bool UsesPreviousDifficultyDefaults(out array<sMapVoteDifficultyCategory> categories)
{
    return categories.Length == 5
        && categories[0].Label == "Easy" && categories[0].MaxTier == 2.0
        && categories[1].Label == "Medium" && categories[1].MaxTier == 4.0
        && categories[2].Label == "Hard" && categories[2].MaxTier == 6.0
        && categories[3].Label == "Expert" && categories[3].MaxTier == 8.0
        && categories[4].Label == "Master" && categories[4].MaxTier == 0.0
        && categories[0].Tint.A == 0 && categories[1].Tint.A == 0
        && categories[2].Tint.A == 0 && categories[3].Tint.A == 0
        && categories[4].Tint.A == 0;
}

// Set tier upper bounds in ascending order. The last category also takes higher tiers.
final function byte GetTierCategory(float tier)
{
    return FindTierCategory(tier, MapVoteDifficultyCategories);
}

static final function Color GetLocalTierTint(float tier)
{
    local int category;

    if (default.MapVoteDifficultyCategories.Length == 0
        || UsesPreviousDifficultyDefaults(default.MapVoteDifficultyCategories)) {
        category = FindTierCategory(tier, default.DefaultMapVoteDifficultyCategories) - 1;
        return default.DefaultMapVoteDifficultyCategories[category].Tint;
    }

    category = FindTierCategory(tier, default.MapVoteDifficultyCategories) - 1;
    return default.MapVoteDifficultyCategories[category].Tint;
}

private static function byte FindTierCategory(float tier, out array<sMapVoteDifficultyCategory> categories)
{
    local int difficulty, count;

    count = Min(categories.Length, MAX_DIFFICULTY_CATEGORIES);
    if (tier <= 0.0 || count == 0) {
        return byte(count + 1);
    }
    for (difficulty = 0; difficulty < count - 1; ++difficulty) {
        if (tier <= categories[difficulty].MaxTier) {
            return byte(difficulty + 1);
        }
    }

    return byte(count);
}

private function byte GetMapVoteCategory(int voteIndex)
{
    local int mapIndex;
    local string mapName;

    mapName = MapList[voteIndex].MapName;
    if (class'BTClient_VRI'.static.IsMapVoteOption(mapName)) {
        return VOTE_OPTIONS_CATEGORY;
    }
    mapIndex = MapVoteMapIndices[voteIndex].MapIndex;
    if (mapIndex >= 0) {
        return GetTierCategory(BT.RDat.EffectiveTier(mapIndex));
    }

    return GetTierCategory(0.0);
}

private function bool CanBuildMapVoteCatalog()
{
    return bMapVote && !Level.bLevelChange;
}

private function string ApplyMapVoteTier(
    BTClient_VRI vri,
    int voteIndex,
    string mapName,
    float previousTier,
    float newTier)
{
    local int mapIndex;
    local float currentTier;

    if (!CanBuildMapVoteCatalog() || BT.RDatManager == none) {
        return "Map tier editing is unavailable.";
    }
    if (!IsVoteIndexValid(voteIndex) || voteIndex >= MapList.Length || mapName == "" || MapList[voteIndex].MapName != mapName) {
        vri.NotifyMapVoteCatalogChanged();
        return "The map list changed. Select the map again.";
    }
    if (class'BTClient_VRI'.static.IsMapVoteOption(mapName)) {
        return "Only maps can have a tier.";
    }

    CacheMapVoteMapIndices();
    mapIndex = MapVoteMapIndices[voteIndex].MapIndex;
    if (mapIndex >= 0) {
        if (BT.RDat.Rec[mapIndex].GroupTierPlusOne > 0)
            return "This difficulty is managed by the server group.";
        currentTier = BT.RDat.EffectiveTier(mapIndex);
    }
    if (currentTier == newTier) {
        return "";
    }
    if (currentTier != previousTier) {
        return "The tier changed. Reopen the editor to see the new value.";
    }
    if (mapIndex < 0) {
        mapIndex = BT.RDat.CreateRecord(mapName, BT.GetCurrentTimestamp());
        BT.RDatManager.MarkDirty();
    }
    BT.SetMapTier(mapIndex, newTier);
    Log(vri.PlayerOwner.GetHumanReadableName() @ "set the tier for" @ mapName @ "from" @ currentTier @ "to" @ newTier,
        'MapVote');
    return "";
}

private function RefreshMapVoteTrophies()
{
    local int today;

    today = Level.Year*10000 + Level.Month*100 + Level.Day;
    if (BT.ChallengesManager != none && MapVoteTrophyDate != today) {
        MapVoteTrophyDate = today;
        BT.ChallengesManager.GenerateTodayChallenges(Level, BT.RDat, BT.CurrentMapName);
    }
}

private function bool BuildMapVoteCategories(
    BTClient_VRI vri,
    int modeIndex,
    out array<BTClient_VRI.MapVoteCategory> categories,
    out int cursor,
    int rowBudget)
{
    local int count, i, voteIndex, mapIndex, requesterPlayerId, endIndex;
    local byte categoryId;

    if (vri == none || vri.PlayerOwner == none || !CanBuildMapVoteCatalog()
        || modeIndex < 0 || modeIndex > GameConfig.Length) {
        return false;
    }

    requesterPlayerId = GetMapVoteRequesterId(vri);
    if (categories.Length == 0) {
        count = Min(MapVoteDifficultyCategories.Length, MAX_DIFFICULTY_CATEGORIES);
        categories.Length = count + 2;
        categories[0].Label = "All Maps";
        categories[0].Tint = class'HUD'.default.WhiteColor;
        categories[count + 1].Id = byte(count + 1);
        categories[count + 1].Label = "Unrated";
        for (i = 0; i < count; ++i) {
            categories[i + 1].Id = byte(i + 1);
            categories[i + 1].Label = MapVoteDifficultyCategories[i].Label;
            categories[i + 1].Tint = MapVoteDifficultyCategories[i].Tint;
        }
        for (i = 1; i < categories.Length; ++i) {
            categories[i].Count = MapVoteModeCatalogs[modeIndex].Categories[i].VoteIndices.Length;
            categories[0].Count += categories[i].Count;
        }
    }
    if (requesterPlayerId <= 0) {
        return true;
    }

    endIndex = Min(cursor + rowBudget, MapVoteModeCatalogs[modeIndex].VoteIndices.Length);
    for (i = cursor; i < endIndex; ++i) {
        voteIndex = MapVoteModeCatalogs[modeIndex].VoteIndices[i];
        categoryId = GetMapVoteCategory(voteIndex);
        if (categoryId != VOTE_OPTIONS_CATEGORY) {
            mapIndex = MapVoteMapIndices[voteIndex].MapIndex;
            if (mapIndex >= 0 && BT.RDat.HasMapPersonalBest(mapIndex, requesterPlayerId)) {
                ++categories[0].Completed;
                ++categories[categoryId].Completed;
            }
        }
    }

    cursor = endIndex;
    return cursor == MapVoteModeCatalogs[modeIndex].VoteIndices.Length;
}

private function bool BuildMapVoteQuery(
    BTClient_VRI vri,
    int modeIndex,
    byte categoryId,
    out array<int> voteIndices)
{
    voteIndices.Length = 0;
    if (vri == none || vri.PlayerOwner == none || !CanBuildMapVoteCatalog() || modeIndex < 0 || modeIndex > GameConfig.Length
        || categoryId > Min(MapVoteDifficultyCategories.Length, MAX_DIFFICULTY_CATEGORIES) + 1) {
        return false;
    }

    RefreshMapVoteTrophies();
    CacheMapVoteMapIndices();
    CacheMapVoteMode(modeIndex);
    if (categoryId == 0) {
        voteIndices = MapVoteModeCatalogs[modeIndex].VoteIndices;
    } else {
        voteIndices = MapVoteModeCatalogs[modeIndex].Categories[categoryId].VoteIndices;
    }

    return true;
}

private function bool BuildMapVoteItem(BTClient_VRI vri, int voteIndex, out BTClient_VRI.MapVoteItem item)
{
    local BTClient_VRI.MapVoteItem emptyItem;

    item = emptyItem;
    if (!CanBuildMapVoteCatalog() || vri == none || !IsVoteIndexValid(voteIndex)) {
        return false;
    }

    CacheMapVoteMapIndices();
    item.VoteIndex = voteIndex;
    item.MapName = MapList[voteIndex].MapName;
    item.Sequence = MapList[voteIndex].Sequence;
    item.bEnabled = MapList[voteIndex].bEnabled;
    item.SublevelCount = MapVoteMapIndices[voteIndex].Sublevels.Length;
    PopulateMapVoteStats(BT, MapVoteMapIndices[voteIndex].MapIndex, GetMapVoteRequesterId(vri), item);
    item.TierCategory = GetTierCategory(item.Tier);

    return true;
}

private function bool BuildMapVoteSublevel(
    BTClient_VRI vri,
    int hubVoteIndex,
    int sublevelIndex,
    out BTClient_VRI.MapVoteItem item)
{
    local int mapIndex;

    if (!CanBuildMapVoteCatalog() || vri == none || !IsVoteIndexValid(hubVoteIndex) || sublevelIndex < 0) {
        return false;
    }

    CacheMapVoteMapIndices();
    if (sublevelIndex >= MapVoteMapIndices[hubVoteIndex].Sublevels.Length) {
        return false;
    }

    mapIndex = MapVoteMapIndices[hubVoteIndex].Sublevels[sublevelIndex];
    PopulateMapVoteSublevel(BT, MapList[hubVoteIndex].MapName, mapIndex, GetMapVoteRequesterId(vri), item);
    item.VoteIndex = hubVoteIndex;
    item.Sequence = MapList[hubVoteIndex].Sequence;
    item.bEnabled = MapList[hubVoteIndex].bEnabled;
    item.TierCategory = GetTierCategory(item.Tier);

    return true;
}

static final function PopulateMapVoteSublevel(
    MutBestTimes mutator,
    string hubName,
    int mapIndex,
    int requesterPlayerId,
    out BTClient_VRI.MapVoteItem item)
{
    local BTClient_VRI.MapVoteItem emptyItem;
    local string namePrefix;

    item = emptyItem;
    item.MapName = mutator.RDat.Rec[mapIndex].TMN;
    namePrefix = hubName$"-";
    if (!(Left(item.MapName, Len(namePrefix)) ~= namePrefix)) {
        namePrefix = class'BTClient_LevelReplication'.static.GetMapTag(hubName)$"-";
    }
    if (Len(item.MapName) > Len(namePrefix) && Left(item.MapName, Len(namePrefix)) ~= namePrefix) {
        item.DisplayName = Mid(item.MapName, Len(namePrefix));
    }
    PopulateMapVoteStats(mutator, mapIndex, requesterPlayerId, item, true);
}

private function int GetMapVoteRequesterId(BTClient_VRI vri)
{
    if (vri.CRI == none && vri.PlayerOwner != none) {
        vri.CRI = BT.GetRep(vri.PlayerOwner);
    }
    if (vri.CRI != none) {
        return vri.CRI.PlayerId;
    }
    return 0;
}

final function NotifyMapVoteProgressChanged(optional int playerId)
{
    local int i;
    local BTClient_VRI vri;

    for (i = 0; i < MVRI.Length; ++i) {
        vri = BTClient_VRI(MVRI[i]);
        if (vri != none && (playerId == 0 || (vri.CRI != none && vri.CRI.PlayerId == playerId))) {
            vri.NotifyMapVoteProgressChanged();
        }
    }
}

static final function PopulateMapVoteStats(
    MutBestTimes mutator,
    int mapIndex,
    int requesterPlayerId,
    out BTClient_VRI.MapVoteItem item,
    optional bool bSublevel)
{
    local bool bDailyTrophy;

    if (mapIndex < 0 || mapIndex >= mutator.RDat.Rec.Length) {
        return;
    }
    if (mutator.ChallengesManager != none) {
        bDailyTrophy = mutator.ChallengesManager.IsTodaysChallenge(mutator.RDat.Rec[mapIndex].TMN);
    }
    mutator.RDat.PopulateMapVoteStats(mapIndex, mutator.PDat, requesterPlayerId, bDailyTrophy, item, bSublevel);
}

final function InvalidateMapVoteCatalog(optional bool bRecordsRemapped)
{
    local int i;
    local BTClient_VRI vri;

    MapVoteModeCatalogs.Length = 0;
    if (bRecordsRemapped) {
        MapVoteMapIndices.Length = 0;
    }
    for (i = 0; i < MVRI.Length; ++i) {
        vri = BTClient_VRI(MVRI[i]);
        if (vri != none) {
            vri.NotifyMapVoteCatalogChanged();
        }
    }
}

final function NotifyMapVoteMapChanged(int mapIndex)
{
    local int i, j;

    if (MapVoteMapIndices.Length == 0 || !CanBuildMapVoteCatalog()
        || mapIndex < 0 || mapIndex >= BT.RDat.Rec.Length) {
        return;
    }

    CacheMapVoteMapIndices();
    for (i = 0; i < MapVoteMapIndices.Length; ++i) {
        if (MapVoteMapIndices[i].MapIndex == mapIndex) {
            NotifyMapVoteItemChanged(i);
        } else {
            // A hub row includes all of its levels' records.
            for (j = 0; j < MapVoteMapIndices[i].Sublevels.Length; ++j) {
                if (MapVoteMapIndices[i].Sublevels[j] == mapIndex) {
                    NotifyMapVoteItemChanged(i);
                    break;
                }
            }
        }
    }
}

final function NotifyMapVoteTierChanged(int mapIndex, float previousTier)
{
    local int i;

    if (MapVoteMapIndices.Length == 0 || !CanBuildMapVoteCatalog()) {
        return;
    }
    if (GetTierCategory(previousTier) != GetTierCategory(BT.RDat.EffectiveTier(mapIndex))) {
        CacheMapVoteMapIndices();
        // Only top-level maps affect the difficulty category membership.
        for (i = 0; i < MapVoteMapIndices.Length; ++i) {
            if (MapVoteMapIndices[i].MapIndex == mapIndex) {
                InvalidateMapVoteCatalog();
                return;
            }
        }
    }
    NotifyMapVoteMapChanged(mapIndex);
}

final function NotifyDailyMapVoteItemsChanged(array<string> previousMaps, array<string> currentMaps)
{
    local int i, j, sublevelIndex;

    if (MapVoteMapIndices.Length == 0 || !CanBuildMapVoteCatalog()) {
        return;
    }

    CacheMapVoteMapIndices();
    for (i = 0; i < MapCount; ++i) {
        if (HasMapVoteTrophyChanged(MapList[i].MapName, previousMaps, currentMaps)) {
            NotifyMapVoteItemChanged(i);
            continue;
        }
        for (j = 0; j < MapVoteMapIndices[i].Sublevels.Length; ++j) {
            sublevelIndex = MapVoteMapIndices[i].Sublevels[j];
            if (HasMapVoteTrophyChanged(BT.RDat.Rec[sublevelIndex].TMN, previousMaps, currentMaps)) {
                NotifyMapVoteItemChanged(i);
                break;
            }
        }
    }
}

private static function bool HasMapVoteTrophyChanged(
    string mapName,
    out array<string> previousMaps,
    out array<string> currentMaps)
{
    local int i;
    local bool bPrevious;

    for (i = 0; i < previousMaps.Length; ++i) {
        if (mapName ~= previousMaps[i]) {
            bPrevious = true;
            break;
        }
    }
    for (i = 0; i < currentMaps.Length; ++i) {
        if (mapName ~= currentMaps[i]) {
            return !bPrevious;
        }
    }

    return bPrevious;
}

private function NotifyMapVoteItemChanged(int voteIndex)
{
    local int i;
    local BTClient_VRI vri;

    for (i = 0; i < MVRI.Length; ++i) {
        vri = BTClient_VRI(MVRI[i]);
        if (vri != none) {
            vri.NotifyMapVoteItemChanged(voteIndex);
        }
    }
}

function UpdateVoteCount(int mapIndex, int gameIndex, int count)
{
    local int i;
    local BTClient_VRI vri;

    super.UpdateVoteCount(mapIndex, gameIndex, count);
    if (count > 0) {
        for (i = 0; i < MVRI.Length; ++i) {
            vri = BTClient_VRI(MVRI[i]);
            if (vri != none) {
                vri.NotifyMapVoteScoreAdded(mapIndex);
            }
        }
    }
}

function TallyVotes(bool bForceMapSwitch)
{
    local int        index,x,y,topmap,r,mapidx,gameidx,i;
    local array<int> VoteCount;
    local array<int> Ranking;
    local int        PlayersThatVoted;
    local int        TieCount;
    local string     CurrentMap;
    local array<string>     randomModes;
    local int        Votes;
    local MapHistoryInfo MapInfo;
    local int j, k;

    if (Level.bLevelChange || MapCount == 0 || GameConfig.Length == 0) {
        return;
    }

    VoteCount.Length = GameConfig.Length * MapCount;

    for(x=0;x < MVRI.Length;x++) // for each player
    {
        if(MVRI[x] != none )
        {
            if( MVRI[x].MapVote > -1 && MVRI[x].GameVote > -1 )
            {
                // Don't count people that did vote and became spectater after...
                if( MVRI[x].PlayerOwner.PlayerReplicationInfo.bOnlySpectator && !(bAdminForced && MVRI[x].PlayerOwner.PlayerReplicationInfo.bAdmin) )
                    continue;

                PlayersThatVoted++;
                if(bScoreMode)
                {
                    if(bAccumulationMode)
                        Votes = GetAccVote(MVRI[x].PlayerOwner) + int(GetPlayerScore(MVRI[x].PlayerOwner));
                    else
                        Votes = int(GetPlayerScore(MVRI[x].PlayerOwner));
                }
                else
                {  // Not Score Mode == Majority (one vote per player)
                    if(bAccumulationMode)
                        Votes = GetAccVote(MVRI[x].PlayerOwner) + 1;
                    else
                        Votes = 1;
                }

                if( bAdminForced && MVRI[x].PlayerOwner.PlayerReplicationInfo.bAdmin )
                {
                    Votes = maxint;
                }
                VoteCount[MVRI[x].GameVote * MapCount + MVRI[x].MapVote] += Votes;

                if(!bScoreMode)
                {
                    // If more then half the players voted for the same map as this player then force a winner
                    if(Level.Game.NumPlayers > 2 && float(VoteCount[MVRI[x].GameVote * MapCount + MVRI[x].MapVote]) / float(Level.Game.NumPlayers) > 0.5 && Level.Game.bGameEnded)
                        bForceMapSwitch = true;
                }
            }
        }
    }
    log("___Voted - " $ PlayersThatVoted,'MapVoteDebug');

    if(Level.Game.NumPlayers > 2 && !Level.Game.bGameEnded && !bMidGameVote && (float(PlayersThatVoted) / float(Level.Game.NumPlayers)) * 100 >= MidGameVotePercent) // Mid game vote initiated
    {
        Level.Game.Broadcast(self,lmsgMidGameVote);
        bMidGameVote = true;
        // Start voting count-down timer
        TimeLeft = VoteTimeLimit;
        ScoreBoardTime = 1;
        settimer(1,true);
    }

    index = 0;
    for(x=0;x < VoteCount.Length;x++) // for each map
    {
        if(VoteCount[x] > 0)
        {
            Ranking.Insert(index,1);
            Ranking[index++] = x; // copy all vote indexes to the ranking list if someone has voted for it.
        }
    }

    if(PlayersThatVoted > 1)
    {
        // bubble sort ranking list by vote count
        for(x=0; x<index-1; x++)
        {
            for(y=x+1; y<index; y++)
            {
                if(VoteCount[Ranking[x]] < VoteCount[Ranking[y]])
                {
                    topmap = Ranking[x];
                    Ranking[x] = Ranking[y];
                    Ranking[y] = topmap;
                }
            }
        }
    }
    else
    {
        if(PlayersThatVoted == 0)
        {
            GetDefaultMap(mapidx, gameidx);
            topmap = gameidx * MapCount + mapidx;
        }
        else
            topmap = Ranking[0];  // only one player voted
    }

    //Check for a tie
    if(PlayersThatVoted > 1) // need more than one player vote for a tie
    {
        if(index > 1 && VoteCount[Ranking[0]] == VoteCount[Ranking[1]] && VoteCount[Ranking[0]] != 0)
        {
            TieCount = 1;
            for(x=1; x<index; x++)
            {
                if(VoteCount[Ranking[0]] == VoteCount[Ranking[x]])
                TieCount++;
            }
            //reminder ---> int Rand( int Max ); Returns a random number from 0 to Max-1.
            topmap = Ranking[Rand(TieCount)];

            // Don't allow same map to be choosen
            CurrentMap = GetURLMap();

            r = 0;
            while(MapList[topmap - (topmap/MapCount) * MapCount].MapName ~= CurrentMap)
            {
                topmap = Ranking[Rand(TieCount)];
                if(r++>100)
                    break;  // just incase
            }
        }
        else
        {
            topmap = Ranking[0];
        }
    }

    // if everyone has voted go ahead and change map
    if( bAdminForced || bForceMapSwitch || (PlayersThatVoted >= Level.Game.NumPlayers && Level.Game.NumPlayers > 0) )
    {
        bAdminForced = false;
        i = topmap - topmap/MapCount * MapCount;

        if( MapList[i].MapName == "" )
            return;

        /* Activate Quick Restart when same map is voted */
        if( MapList[i].MapName ~= BT.CurrentMapName )
        {
            TextMessage = lmsgMapWon;
            TextMessage = repl(TextMessage,"%mapname%",MapList[i].MapName $ "(" $ GameConfig[topmap/MapCount].Acronym $ ")");
            Level.Game.Broadcast(self,TextMessage);

            MapList[i].Sequence = 1;
            MapInfo = History.PlayMap( MapList[i].MapName );
            History.Save();

            if( !bAutoDetectMode )
                SaveConfig();

            if( !BT.bQuickStart )
            {
                QuickStarts ++;
                Level.Game.Broadcast( Self, "QuickStart in progress..."@QuickStartLimit-QuickStarts@"remaining revotes!" );
                BT.Revoted();

                MapData[ThisMapDSlot].R = QuickStarts+1;

                if( QuickStarts >= QuickStartLimit )
                {
                    MapList[i].bEnabled = False;
                    MapData[ThisMapDSlot].R = QuickStartLimit;
                    SaveConfig();
                }
            }
            else Level.Game.Broadcast( Self, "QuickStart denied..." );

            NotifyMapVoteItemChanged(i);
            CloseAllVoteWindows();
            ClearAllVotes();
            return;
        }
        else if( MapList[i].MapName ~= COMPETITIVEMODE )
        {
            if( BT.EnableCompetitiveMode() )
            {
                Level.Game.Broadcast( self, "Competitive Mode is now enabled!" );
                MapList[i].bEnabled = false;
                NotifyMapVoteItemChanged(i);
            }

            CloseAllVoteWindows();
            ClearAllVotes();
            return;
        }
        else
        {
            j = MapData.Length;
            for( k = 0; k < j; k ++ )
            {
                MapData[k].R --;
                if( MapData[k].R <= 0 )
                {
                    MapData.Remove( k, 1 );
                    j = MapData.Length;
                    k --;
                }
            }
            SaveConfig();
        }

        if( IsRandom( MapList[i].MapName, randomModes ) )
        {
            GetRandomMapByPrefix( randomModes, i );
        }

        TextMessage = lmsgMapWon;
        TextMessage = repl(TextMessage,"%mapname%",MapList[i].MapName $ "(" $ GameConfig[topmap/MapCount].Acronym $ ")");
        Level.Game.Broadcast(self,TextMessage);

        CloseAllVoteWindows();

        MapInfo = History.PlayMap(MapList[i].MapName);

        ServerTravelString = SetupGameMap(MapList[i], topmap/MapCount, MapInfo);

        History.Save();

        if(bEliminationMode)
            RepeatLimit++;

        if(bAccumulationMode)
            SaveAccVotes(i, topmap/MapCount);

        //if(bEliminationMode || bAccumulationMode)
        CurrentGameConfig = topmap/MapCount;
        if( !bAutoDetectMode )
            SaveConfig();

        Level.ServerTravel(ServerTravelString, false);    // change the map
        SetTimer(Level.TimeDilation,true);  // timer() will monitor the server-travel and detect a failure
    }
}

Function ClearAllVotes()
{
    local int i, j, k, l;
    local array<MapVoteScore> MVCData;

    j = MapVoteCount.Length;
    for( i = 0; i < j; i ++ )
    {
        if( MapVoteCount[i].VoteCount > 0 )
        {
            MapVoteCount[i].VoteCount = 0;
            k = MVCData.Length;
            MVCData.Length = k + 1;
            MVCData[k] = MapVoteCount[i];
        }
    }

    if( j > 0 )
    {
        //MapVoteCount.Remove( j-1, j );
        MapVoteCount.Length = 0;
    }

    j = MVRI.Length;
    k = MVCData.Length;
    for( i = 0; i < j; i ++ )
    {
        if( MVRI[i] != None && MVRI[i].PlayerOwner != None )
        {
            for( l = 0; l < k; l ++ )
            {
                //UpdateVoteCount( MVRI[i].MapVote, MVRI[i].GameVote, MVRI[i].VoteCount );
                MVRI[i].ReceiveMapVoteCount( MVCData[l], False );
            }

            MVRI[i].VoteCount = -1;
            MVRI[i].MapVote = -1;
            MVRI[i].GameVote = -1;
        }
    }
    DisableMidGameVote();
}

Function DisableMidGameVote()
{
    bMidGameVote = False;
    SetTimer( 0, False );
    TimeLeft = 0;
    ScoreBoardTime = 0;
}

function AddRandomVotes()
{
    local int i, g, p;
    local array<string> modes;

    for( g = 0; g < GameConfig.Length; ++ g )
    {
        for( i = 0; i < RandomMapModes.Length; ++ i )
        {
            modes = GetRandomMapModePrefixes( Left( RandomMapModes[i], InStr( RandomMapModes[i], "|" ) ) );
            if( GetRandomMapByPrefix( modes, p ) )
            {
                MapList.Insert( 0, 1 );
                MapList[0].bEnabled = true;
                MapList[0].MapName = Left( MapList[p+1].MapName, InStr( MapList[p+1].MapName, "-" ) ) $ "-Random:" $ Left( RandomMapModes[i], InStr( RandomMapModes[i], "|" ) );
                MapCount = MapList.Length;
            }
        }
    }
}

function AddOtherVotes()
{
    if( !BT.bAllowCompetitiveMode || (!BT.bSoloMap || BT.bGroupMap) )
    {
        return;
    }

    MapList.Insert( 0, 1 );
    MapList[0].bEnabled = true;
    MapList[0].MapName = COMPETITIVEMODE;
    MapCount = MapList.Length;
}

function CheckMapData()
{
    local string ActiveMap;
    local int CurMap, CurData;
    local bool bHasMapData;

    ActiveMap = Left( string(Self),InStr( string(Self), "." ) );
    if( MapData.Length > 0 )
    {
        for( CurMap = 0; CurMap < MapList.Length; CurMap ++)
        {
            for( CurData = 0; CurData < MapData.Length; CurData ++ )
            {
                if( !bHasMapData && MapData[CurData].Map == ActiveMap )
                {
                    bHasMapData = true;
                    ThisMapDSlot = CurData;
                }

                if( (MapList[CurMap].MapName == MapData[CurData].Map && MapData[CurData].R > 0) && (MapList[CurMap].MapName != ActiveMap) )
                    MapList[CurMap].bEnabled = false;
            }
        }
    }

    if( !bHasMapData && !bThisMapHasD )
    {
        bThisMapHasD = true;
        CurData = MapData.Length;
        MapData.Length = CurData + 1;
        MapData[CurData].Map = ActiveMap;
        MapData[CurData].R = 2;
        ThisMapDSlot = CurData;

        SaveConfig();
    }
}

static function FillPlayInfo( PlayInfo Info )
{
    super.FillPlayInfo( Info );
    Info.AddSetting( default.MapVoteGroup, "QuickStartLimit", "QuickStart Limit", 0, 1, "Text", "10;0:9999",, true, true );
}

static function string GetDescriptionText( string PropName )
{
    switch( PropName )
    {
        case "QuickStartLimit":
            return "The amount of times people are allowed to vote for quickstart within one session";
    }
    return Super.GetDescriptionText(PropName);
}

DefaultProperties
{
    QuickStartLimit=10
    bMapVote=True

    RepeatLimit=0   // We have our own system and better!

    DefaultMapVoteDifficultyCategories(0)=(Label="Beginner",MaxTier=2.0,Tint=(R=244,G=248,B=252,A=255))
    DefaultMapVoteDifficultyCategories(1)=(Label="Easy",MaxTier=4.0,Tint=(R=75,G=208,B=136,A=255))
    DefaultMapVoteDifficultyCategories(2)=(Label="Intermediate",MaxTier=6.0,Tint=(R=255,G=161,B=82,A=255))
    DefaultMapVoteDifficultyCategories(3)=(Label="Hard",MaxTier=8.0,Tint=(R=248,G=92,B=100,A=255))
    DefaultMapVoteDifficultyCategories(4)=(Label="Expert",MaxTier=10.0,Tint=(R=182,G=131,B=247,A=255))
    DefaultMapVoteDifficultyCategories(5)=(Label="Master",MaxTier=12.0,Tint=(R=12,G=13,B=16,A=255))

    RandomMapModes(0)="Regular|AS|RTR"
    RandomMapModes(1)="Solo|AS-Solo|STR"
    RandomMapModes(2)="Group|AS-Group|GTR"
    RandomMapModes(3)="ShieldGun|AS-ShieldGun"

    // Useful defaults for servers using UT04TrialGame
    GameConfig(0)=(GameClass="UT04TrialGame.UT04Trial_SoloGameInfo",Prefix="STR,AS-Solo",Acronym="STR",GameName="Solo Trials",Mutators="ServerBTimes.MutBestTimes")
    GameConfig(1)=(GameClass="UT04TrialGame.UT04Trial_RegularGameInfo",Prefix="RTR,AS",Acronym="RTR",GameName="Regular Trials",Mutators="ServerBTimes.MutBestTimes")
    GameConfig(2)=(GameClass="UT04TrialGame.UT04Trial_GroupGameInfo",Prefix="GTR,AS-Group",Acronym="GTR",GameName="Group Trials",Mutators="ServerBTimes.MutBestTimes")
    GameConfig(3)=(GameClass="XGame.xCTFGame",Prefix="CTF-BT",Acronym="BT",GameName="Bunnytrack",Mutators="ServerBTimes.MutBestTimes")
}
