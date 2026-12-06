class BTRanksList extends BTList;

var() int RanksTable;

function Sort(MutBestTimes BT)
{
    local array<float> points;
    local int i, bestIndex, candidate, playerIndex, count;
    local BTServer_PlayersData PDat;

    count = Items.Length;
    if (count == 0) {
        return;
    }

    PDat = BT.PDat;
    points.Length = count;
    for (i = 0; i < count; ++i) {
        points[i] = PDat.Player[Items[i]].PLPoints[RanksTable];
    }

    for (i = 0; i < count; ++i) {
        bestIndex = i;
        for (candidate = i + 1; candidate < count; ++candidate) {
            if (points[candidate] > points[bestIndex]) {
                bestIndex = candidate;
            }
        }

        playerIndex = Items[bestIndex];
        if (bestIndex != i) {
            Items[bestIndex] = Items[i];
            Items[i] = playerIndex;
            points[bestIndex] = points[i];
        }

        switch (RanksTable) {
            case 0:
                PDat.Player[playerIndex].PLARank = i + 1;
                break;

            case 1:
                PDat.Player[playerIndex].PLQRank = i + 1;
                break;

            case 2:
                PDat.Player[playerIndex].PLDRank = i + 1;
                break;
        }
    }
}

defaultproperties
{
	RanksTable=0
}
