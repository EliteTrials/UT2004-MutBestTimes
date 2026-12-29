// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
// The .uvx file is safe to delete; this data only used for caching player rankings.
class BTServer_RankingsDataCache extends Object;

const VERSION = 1;
const PackageName = "BestTimes_RankingsDataCache";

struct PlayerSummary
{
    var float Points[3];
    var int RecordCounts[3], LeadCounts[3];
    var bool bActive;
};

var int SavedDataVersion, Revision;
var string PlayersStamp, RecordsStamp;
var int PlayersDataVersion, RecordsDataVersion, RecordPointsVersion;
var int InactivityDays, PeriodStart;
var array<int> RankedMaps;
var array<PlayerSummary> Players;
var array<int> OverallPlayers, YearlyPlayers, MonthlyPlayers;

static final function int GetDataVersion()
{
    return VERSION;
}

static final function string GetPackageName()
{
    return PackageName;
}

static final function string MakeSourceStamp(int timestamp)
{
    return string(timestamp)$"-"$Rand(2147483647)$"-"$Rand(2147483647)$"-"$Rand(2147483647);
}

final function bool HasValidOrder(out array<int> playerIds, int table, optional BTServer_PlayersData groupPlayers)
{
    local int i, playerIndex, previousIndex;
    local float score, previousScore;

    for (i = 0; i < playerIds.Length; ++i) {
        playerIndex = playerIds[i];
        if (playerIndex < 0 || playerIndex >= Players.Length) {
            return false;
        }
        score = Players[playerIndex].Points[table];
        if (i > 0 && score > previousScore) {
            return false;
        }
        if (i > 0 && score == previousScore) {
            if (groupPlayers != none) {
                if (!class'BTServer_PlayersData'.static.GroupOrder(groupPlayers, previousIndex, playerIndex)) {
                    return false;
                }
            } else if (playerIndex <= previousIndex) {
                return false;
            }
        }
        previousScore = score;
        previousIndex = playerIndex;
    }

    return true;
}
