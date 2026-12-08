//=============================================================================
// Copyright 2005-2010 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTServer_VotingCommands extends Object
    hidedropdown;

final static function VoteMapSeq( PlayerController sender, int sequence )
{
    local int i, j, gameIndex;
    local xVotingHandler H;

    if( sequence < 1 )
    {
        sender.ClientMessage( sequence @ "is too low, please enter an higher sequence number" );
        return;
    }

    H = xVotingHandler(sender.Level.Game.VotingHandler);
    if( H != None && H.bMapVote )
    {
        j = H.MapCount;
        for( i = 0; i < j; ++ i )
        {
            if( H.MapList[i].Sequence == sequence )
            {
                if( H.MapList[i].bEnabled || sender.PlayerReplicationInfo.bAdmin )
                {
                    gameIndex = FindBestGameConfig(H, i);
                    if (gameIndex >= 0) {
                        H.SubmitMapVote(i, gameIndex, sender);
                    } else {
                        sender.ClientMessage("No game mode is available for this map.");
                    }
                    return;
                }
                else
                {
                    sender.ClientMessage( "Sorry this map is not enabled" );
                    return;
                }
            }
        }
        sender.ClientMessage( "Sorry no map with this sequence was found in the map list..." );
    }
    else
    {
        sender.ClientMessage( "Sorry mapvoting is not enabled on this server!" );
    }
}

final static function string VoteExactMap(PlayerController sender, string mapName)
{
    local xVotingHandler voting;
    local VotingReplicationInfo voteInfo;
    local int mapIndex, gameIndex, voteIndex;

    voting = xVotingHandler(sender.Level.Game.VotingHandler);
    if (voting == none || !voting.bMapVote) {
        return "Map voting is unavailable.";
    }
    if (voting.bLevelSwitchPending) {
        return "A map change is underway.";
    }
    voteIndex = voting.GetMVRIIndex(sender);
    if (voteIndex < 0 || voting.MVRI[voteIndex] == none || voting.MapCount == 0) {
        return "Map voting is still loading.";
    }
    voteInfo = voting.MVRI[voteIndex];

    for (mapIndex = 0; mapIndex < voting.MapCount; ++mapIndex) {
        if (!(voting.MapList[mapIndex].MapName ~= mapName)
            || (!voting.MapList[mapIndex].bEnabled && !sender.PlayerReplicationInfo.bAdmin)) {
            continue;
        }
        gameIndex = FindBestGameConfig(voting, mapIndex);
        if (gameIndex < 0) {
            continue;
        }
        if (voteInfo.GameVote == gameIndex && voteInfo.MapVote == mapIndex) {
            return "You already voted for this map.";
        }
        voting.SubmitMapVote(mapIndex, gameIndex, sender);
        if (voting.bLevelSwitchPending || sender.Level.bLevelChange || sender.Level.NextURL != "") {
            return "Changing map...";
        }
        if (voteInfo.GameVote == gameIndex && voteInfo.MapVote == mapIndex) {
            return "Vote submitted.";
        }
        return "Vote unavailable. Try again.";
    }
    return "This map is unavailable for voting.";
}

private static function int FindBestGameConfig(xVotingHandler voting, int mapIndex)
{
    local int i, best, specificity, bestSpecificity;

    i = voting.CurrentGameConfig;
    if (i >= 0 && i < voting.GameConfig.Length && voting.IsValidVote(mapIndex, i)) {
        return i;
    }

    best = -1;
    bestSpecificity = -1;
    for (i = 0; i < voting.GameConfig.Length; ++i) {
        if (voting.IsValidVote(mapIndex, i)) {
            specificity = class'BTClient_MapVoteMultiColumnList'.static.GetVotingModeSpecificity(
                voting.MapList[mapIndex].MapName, voting.GameConfig[i].Prefix);
            if (specificity > bestSpecificity) {
                best = i;
                bestSpecificity = specificity;
            }
        }
    }
    return best;
}

final static function VoteMap(PlayerController sender, string mapName)
{
    local int i, matchAt, quality, bestQuality, bestMapIndex, bestGameIndex, gameIndex;
    local string candidate;
    local xVotingHandler voting;

    if (Len(mapName) < 4) {
        sender.ClientMessage("Please input a map name longer than 3 characters");
        return;
    }
    voting = xVotingHandler(sender.Level.Game.VotingHandler);
    if (voting == none || !voting.bMapVote) {
        sender.ClientMessage("Sorry map voting is not enabled on this server!");
        return;
    }

    mapName = Caps(mapName);
    bestMapIndex = -1;
    bestQuality = 3;
    for (i = 0; i < voting.MapCount; ++i) {
        candidate = Caps(voting.MapList[i].MapName);
        matchAt = InStr(candidate, mapName);
        if (matchAt < 0 || (!voting.MapList[i].bEnabled && !sender.PlayerReplicationInfo.bAdmin)) {
            continue;
        }

        quality = 2;
        if (candidate == mapName) {
            quality = 0;
        } else if (matchAt == 0 || Mid(candidate, matchAt - 1, 1) == "-") {
            quality = 1;
        }
        if (quality > bestQuality || (quality == bestQuality
            && Len(candidate) >= Len(voting.MapList[bestMapIndex].MapName))) {
            continue;
        }
        gameIndex = FindBestGameConfig(voting, i);
        if (gameIndex >= 0) {
            bestMapIndex = i;
            bestGameIndex = gameIndex;
            bestQuality = quality;
            if (quality == 0) {
                break;
            }
        }
    }

    if (bestMapIndex >= 0) {
        voting.SubmitMapVote(bestMapIndex, bestGameIndex, sender);
    } else {
        sender.ClientMessage("No matching map is available for voting.");
    }
}
