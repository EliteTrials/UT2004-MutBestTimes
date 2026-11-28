//=============================================================================
// Copyright 2005-2011 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTChallenges extends Object
    config(BTChallenges);

struct sChallenge
{
    var() string Title;
    var() string Description;
    var() string ID;
    var() int Points;

    /** If accomplished then reward the store item(with this ItemID) */
    //var() string ItemID;

    /** If not "" then use this as the map completion logic. */
    //var() string LevelTitle;
};

var() globalconfig array<sChallenge> Challenges;
var() globalconfig sChallenge DailyChallenge;
var() globalconfig byte MaxDailyChallenges;

// DO NOT EDIT
var public globalconfig array<string> TodayChallenges;
var private globalconfig int ChallengesGeneratedTime;

/** Necessary to load up the challenges collection. */
final static function BTChallenges Load()
{
    return new(none) default.Class;
}

final function GenerateTodayChallenges(LevelInfo Level, BTServer_RecordsData RDat, string currentMap)
{
    local array<string> candidates, previousMaps;
    local string firstMap, mapFile, nextMap, mapName;
    local BTServer_VotingHandler voting;
    local int index, extension, today;

    today = Level.Year*10000 + Level.Month*100 + Level.Day;
    if (today == ChallengesGeneratedTime && (TodayChallenges.Length > 0 || MaxDailyChallenges == 0)) {
        return;
    }

    firstMap = Level.GetMapName("", "", 0);
    mapFile = firstMap;
    while (mapFile != "") {
        mapName = mapFile;
        extension = InStr(Caps(mapFile), ".UT2");
        if (extension != -1) {
            mapName = Left(mapFile, extension);
        }
        index = RDat.FindRecord(mapName);
        if (index >= 0) {
            candidates[candidates.Length] = RDat.Rec[index].TMN;
        }

        nextMap = Level.GetMapName("", mapFile, 1);
        if (nextMap ~= firstMap || nextMap ~= mapFile) {
            break;
        }
        mapFile = nextMap;
    }

    if (candidates.Length == 0 && RDat.FindRecord(currentMap) >= 0) {
        candidates[0] = currentMap;
    }

    voting = BTServer_VotingHandler(Level.Game.VotingHandler);
    if (voting != none) {
        previousMaps = TodayChallenges;
    }
    TodayChallenges.Length = 0;
    while (TodayChallenges.Length < MaxDailyChallenges && candidates.Length > 0) {
        index = Rand(candidates.Length);
        TodayChallenges[TodayChallenges.Length] = candidates[index];
        candidates.Remove(index, 1);
    }
    ChallengesGeneratedTime = today;
    SaveConfig();
    if (voting != none) {
        voting.NotifyDailyMapVoteItemsChanged(previousMaps, TodayChallenges);
    }
}

final function bool IsTodaysChallenge( string mapName )
{
    local int i;

    for( i = 0; i < TodayChallenges.Length; ++ i )
    {
        if( TodayChallenges[i] == mapName )
            return true;
    }
    return false;
}

final function sChallenge GetChallenge( string trophyID )
{
    local int i;

    for( i = 0; i < Challenges.Length; ++ i )
    {
        if( Challenges[i].ID ~= trophyID )
            return Challenges[i];
    }
    return DailyChallenge;
}

defaultproperties
{
    ChallengesGeneratedTime=-1

    DailyChallenge=(Title="%MAPNAME%",Description="Complete the map %MAPNAME% to receive a trophy!",ID="MAP_%MAPNAME%",Points=3)
    MaxDailyChallenges=10
}
