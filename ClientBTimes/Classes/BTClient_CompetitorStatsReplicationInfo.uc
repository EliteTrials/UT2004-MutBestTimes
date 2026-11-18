//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTClient_CompetitorStatsReplicationInfo extends LinkedReplicationInfo;

struct sCompetitorStats
{
    var bool bReady;
    var int OverallRank;
    var int RankedPlayersCount;
    var float Rating;
    var int RankedRecords;
    var int NumberOneRecords;
    var int PersonalRecords;
    var int SoloFinishes;
    var int Objectives;
    var int Hijacks;
    var int RoundsPlayed;
    var int Accolades;
    var int AccoladePoints;
    var int Trophies;
    var int Level;
    var int Experience;
    var int Currency;
    var float PlayHours;
};

var sCompetitorStats Stats;

delegate OnRequestStats(BTClient_CompetitorStatsReplicationInfo StatsRep);

replication
{
    reliable if (Role == ROLE_Authority && bNetOwner)
        Stats;

    reliable if (Role < ROLE_Authority)
        ServerRequestStats;
}

final function ServerRequestStats()
{
    if (Role != ROLE_Authority) {
        return;
    }

    OnRequestStats(self);
}

static function BTClient_CompetitorStatsReplicationInfo GetRep(PlayerController PC)
{
    local LinkedReplicationInfo LRI;

    if (PC == none || PC.PlayerReplicationInfo == none) {
        return none;
    }

    for (LRI = PC.PlayerReplicationInfo.CustomReplicationInfo; LRI != none; LRI = LRI.NextReplicationInfo) {
        if (BTClient_CompetitorStatsReplicationInfo(LRI) != none) {
            return BTClient_CompetitorStatsReplicationInfo(LRI);
        }
    }

    return none;
}

defaultproperties
{
    bOnlyRelevantToOwner=true
    RemoteRole=ROLE_SimulatedProxy
}
