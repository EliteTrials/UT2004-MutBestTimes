// Copyright 2014-2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTRanksList extends BTList;

var() int RanksTable;
var transient BTServer_PlayersData GroupPlayers;
var private transient array<float> PlayerScores;

private function bool ComesBefore(int first, int second)
{
    local float firstPoints, secondPoints;

    firstPoints = PlayerScores[first];
    secondPoints = PlayerScores[second];
    if (firstPoints == secondPoints && GroupPlayers != none) {
        return class'BTServer_PlayersData'.static.GroupOrder(GroupPlayers, first, second);
    }
    return firstPoints > secondPoints || (firstPoints == secondPoints && first < second);
}

private function int FindPosition(int playerIndex)
{
    local int first, last, middle;

    last = Items.Length;
    while (first < last) {
        middle = (first + last)/2;
        if (ComesBefore(Items[middle], playerIndex)) {
            first = middle + 1;
        } else {
            last = middle;
        }
    }

    return first;
}

// The list index is unique, but SQL RANK gives equal scores a shared place.
final function int GetRank(int playerIndex)
{
    local int position;

    position = GetPosition(playerIndex);
    if (GroupPlayers != none && GroupPlayers.GroupPlayerIds.Length > 0) {
        while (position > 1 && PlayerScores[Items[position - 2]] == PlayerScores[playerIndex]) {
            --position;
        }
    }
    return position;
}

final function int GetPosition(int playerIndex)
{
    local int position;

    if (playerIndex < 0 || playerIndex >= PlayerScores.Length || Items.Length == 0) {
        return 0;
    }
    position = FindPosition(playerIndex);
    if (position < Items.Length && Items[position] == playerIndex) {
        return position + 1;
    }

    return 0;
}

final function InsertPlayer(int playerIndex, float points)
{
    local int position;

    PlayerScores[playerIndex] = points;
    position = FindPosition(playerIndex);
    Items.Insert(position, 1);
    Items[position] = playerIndex;
}

final function InitializeScores(BTServer_PlayersData players)
{
    local int i, playerIndex;

    PlayerScores.Length = players.Player.Length;
    for (i = 0; i < Items.Length; ++i) {
        playerIndex = Items[i];
        PlayerScores[playerIndex] = players.Player[playerIndex].PLPoints[RanksTable];
    }
}

function Sort(MutBestTimes BT)
{
    local array<int> buffer;
    local int count, runLength, start, middle, end, left, right, dest;

    InitializeScores(BT.PDat);
    count = Items.Length;
    buffer.Length = count;
    for (runLength = 1; runLength < count; runLength *= 2) {
        for (start = 0; start < count; start += 2*runLength) {
            middle = Min(start + runLength, count);
            end = Min(middle + runLength, count);
            left = start;
            right = middle;
            for (dest = start; dest < end; ++dest) {
                if (right == end || (left < middle && ComesBefore(Items[left], Items[right]))) {
                    buffer[dest] = Items[left++];
                } else {
                    buffer[dest] = Items[right++];
                }
            }
        }
        Items = buffer;
    }
}

defaultproperties
{
    RanksTable=0
}
