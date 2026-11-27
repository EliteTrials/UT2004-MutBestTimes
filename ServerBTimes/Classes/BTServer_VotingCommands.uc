//=============================================================================
// Copyright 2005-2010 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTServer_VotingCommands extends Object
    hidedropdown;

final static function VoteMapSeq( PlayerController sender, int sequence )
{
    local int i, j;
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
                    H.SubmitMapVote( i, H.CurrentGameConfig, sender );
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
        gameIndex = voting.CurrentGameConfig;
        if (gameIndex < 0 || gameIndex >= voting.GameConfig.Length || !voting.IsValidVote(mapIndex, gameIndex)) {
            for (gameIndex = 0; gameIndex < voting.GameConfig.Length; ++gameIndex) {
                if (voting.IsValidVote(mapIndex, gameIndex)) {
                    break;
                }
            }
        }
        if (gameIndex >= voting.GameConfig.Length) {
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

final static function VoteMap( PlayerController sender, string mapName )
{
    local int i, j;
    local xVotingHandler H;

    if( Len( mapName ) < 4 )
    {
        sender.ClientMessage( "Please input a map name longer than 3 characters" );
        return;
    }

    mapName = Caps( mapName );
    H = xVotingHandler(sender.Level.Game.VotingHandler);
    if( H != None && H.bMapVote )
    {
        j = H.MapCount;
        for( i = 0; i < j; ++ i )
        {
            if( H.MapList[i].MapName ~= mapName )
            {
                if( H.MapList[i].bEnabled || sender.PlayerReplicationInfo.bAdmin )
                {
                    H.SubmitMapVote( i, H.CurrentGameConfig, sender );
                }
                else
                {
                    sender.ClientMessage( "Sorry" @ H.MapList[i].MapName @ "is currently disabled!" );
                }
                return;
            }
        }

        for( i = 0; i < j; ++ i )
        {
            if( InStr( Caps( H.MapList[i].MapName ), mapName ) != -1 )
            {
                if( H.MapList[i].bEnabled || sender.PlayerReplicationInfo.bAdmin )
                {
                    H.SubmitMapVote( i, H.CurrentGameConfig, sender );
                }
                else
                {
                    sender.ClientMessage( "Sorry" @ H.MapList[i].MapName @ "is currently disabled!" );
                }
                return;
            }
        }
        sender.ClientMessage( "Sorry this map was not found in the map list..." );
    }
    else
    {
        sender.ClientMessage( "Sorry mapvoting is not enabled on this server!" );
    }
}
