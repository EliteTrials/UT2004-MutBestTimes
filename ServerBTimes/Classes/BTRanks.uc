class BTRanks extends Info;

const MAX_MAP_RECORDS = 15;
const MAX_RANKED_RECORDS = 15;
const MIN_PLAYER_RECORDS = 10;

var BTRanksList
	OverallTopList,
	QuarterlyTopList,
	DailyTopList;

var private MutBestTimes BT;
var protected BTServer_PlayersData PDat;
var protected BTServer_RecordsData RDat;

// Flat score lookup used while building the ranked-record lists.
var private transient array<int> ScoreOffsets;
var private transient array<float> RecordScores;

event PostBeginPlay()
{
	BT = MutBestTimes(Owner);
	PDat = BT.PDat;
	RDat = BT.RDat;
}

// Cache the personal and ranked record references for each player.
final function CacheRecords()
{
    local int mapIndex, mapCount;

    BT.MRI.RecordsCount = 0;
    BT.MedalTarget.BeginCache();
    mapCount = RDat.Rec.Length;
    ScoreOffsets.Length = mapCount;
    for (mapIndex = 0; mapIndex < mapCount; ++mapIndex) {
        if (RDat.Rec[mapIndex].bMapIsActive || BT.bDebugMode) {
            CacheRecord(mapIndex);
        }
    }
    BT.MedalTarget.CacheMapParents();
    ScoreOffsets.Length = 0;
    RecordScores.Length = 0;
}

private function CacheRecord(int mapIndex)
{
    local int recordReference, recordIndex, recordCount, playerIndex, playerCount, scoreOffset;
    local bool bRanked;
    local float totalTime, points;

    playerCount = PDat.Player.Length;
    recordCount = RDat.Rec[mapIndex].PSRL.Length;
    bRanked = RDat.IsRankedMap(mapIndex);
    if (bRanked) {
        ++BT.MRI.RecordsCount;
        scoreOffset = RecordScores.Length;
        ScoreOffsets[mapIndex] = scoreOffset;
        RecordScores.Length = scoreOffset + recordCount;
    }

    for (recordIndex = 0; recordIndex < recordCount; ++recordIndex) {
        totalTime += RDat.Rec[mapIndex].PSRL[recordIndex].SRT;
        playerIndex = RDat.Rec[mapIndex].PSRL[recordIndex].PLs - 1;
        if (playerIndex < 0 || playerIndex >= playerCount) {
            continue;
        }

        recordReference = (mapIndex << 16) | (recordIndex & 0x0000FFFF);
        PDat.Player[playerIndex].Records[PDat.Player[playerIndex].Records.Length] = recordReference;
        if (bRanked) {
            points = RDat.Rec[mapIndex].PSRL[recordIndex].Points;
            RecordScores[scoreOffset + recordIndex] = points;
            InsertRankedRecord(PDat.Player[playerIndex].RankedRecords, recordReference, points);
        }
    }
    BT.MedalTarget.UpdateMapTimeSum(mapIndex, totalTime);
}

private function InsertRankedRecord(out array<int> rankedRecords, int recordReference, float recordPoints)
{
    local int first, last, index, otherReference;
    local float otherPoints;

    if (rankedRecords.Length == 0) {
        rankedRecords[0] = recordReference;
        return;
    }

    last = rankedRecords.Length - 1;
    while (first <= last) {
        index = (first + last)/2;
        otherReference = rankedRecords[index];
        otherPoints = RecordScores[ScoreOffsets[otherReference >>> 16] + (otherReference & 0x0000FFFF)];
        if (recordPoints < otherPoints) {
            first = index + 1;
        } else if (recordPoints > otherPoints) {
            last = index - 1;
        } else {
            break;
        }
    }
    index += int(recordPoints < otherPoints);
    rankedRecords.Insert(index, 1);
    rankedRecords[index] = recordReference;
}

private function CachePlayers()
{
    local int i;
    local int today, firstOfYear, nextYear, firstOfMonth, nextMonth, month, year, day, timestamp;

    timestamp = BT.GetCurrentTimestamp();
    class'BTUnixTime'.static.ToDate(timestamp, year, month, day);
    today = class'BTUnixTime'.static.GetUnixDay(timestamp);
    firstOfYear = class'BTUnixTime'.static.GetUnixDay(class'BTUnixTime'.static.FromDate(year, 1, 1));
    nextYear = class'BTUnixTime'.static.GetUnixDay(class'BTUnixTime'.static.FromDate(year + 1, 1, 1));
    firstOfMonth = today - day + 1;
    year += int(month == 12);
    month = month % 12 + 1;
    nextMonth = class'BTUnixTime'.static.GetUnixDay(class'BTUnixTime'.static.FromDate(year, month, 1));
    if (nextYear == 0) {
        nextYear = class'BTUnixTime'.static.GetUnixDay(-1) + 1;
    }
    if (nextMonth == 0) {
        nextMonth = nextYear;
    }

    PDat.TotalActivePlayersCount = 0;
    for( i = 0; i < PDat.Player.Length; ++ i )
    {
        // Skip inactive players.
        if( BT.DaysCountToConsiderPlayerInactive != 0 )
        {
            // Skips most players that are inactive, as this is the most common case.
            if( PDat.Player[i].LastPlayedAt == 0 )
                continue;

            if (today - class'BTUnixTime'.static.GetUnixDay(PDat.Player[i].LastPlayedAt) > BT.DaysCountToConsiderPlayerInactive)
                continue;
        }

        PDat.Player[i].bIsActive = true;
        CachePlayer(i, PDat.Player[i].RankedRecords, firstOfYear, nextYear, firstOfMonth, nextMonth);
        ++ PDat.TotalActivePlayersCount;
        if (PDat.Player[i].PLRankedRecords[0] >= MIN_PLAYER_RECORDS) {
            OverallTopList.Items[OverallTopList.Items.Length] = i;
        }
        if (PDat.Player[i].PLRankedRecords[1] > 0) {
            QuarterlyTopList.Items[QuarterlyTopList.Items.Length] = i;
        }
        if (PDat.Player[i].PLRankedRecords[2] > 0) {
            DailyTopList.Items[DailyTopList.Items.Length] = i;
        }
    }
}

private function CachePlayer(
    int playerIndex,
    out array<int> rankedRecords,
    int firstOfYear,
    int nextYear,
    int firstOfMonth,
    int nextMonth)
{
	local int mapIndex, recordIndex;
    local int i, recordDay;
    local float meanRating;

    PDat.Player[playerIndex].PLPoints[0] = 0;
    PDat.Player[playerIndex].PLPoints[1] = 0;
    PDat.Player[playerIndex].PLPoints[2] = 0;
    PDat.Player[playerIndex].PLRankedRecords[0] = 0;
    PDat.Player[playerIndex].PLRankedRecords[1] = 0;
    PDat.Player[playerIndex].PLRankedRecords[2] = 0;
    PDat.Player[playerIndex].PLTopRecords[0] = 0;
    PDat.Player[playerIndex].PLTopRecords[1] = 0;
    PDat.Player[playerIndex].PLTopRecords[2] = 0;

    for( i = 0; i < rankedRecords.Length; ++ i )
    {
        mapIndex = rankedRecords[i] >> 16;
        recordIndex = rankedRecords[i] & 0x0000FFFF;

        // All time
        CachePlayerRecord( playerIndex, mapIndex, recordIndex, 0, i < MAX_RANKED_RECORDS );
        recordDay = class'BTUnixTime'.static.GetUnixDay(RDat.Rec[mapIndex].PSRL[recordIndex].RecordedAt);
        if (recordDay >= firstOfYear && recordDay < nextYear)
        {
            CachePlayerRecord( playerIndex, mapIndex, recordIndex, 1, PDat.Player[playerIndex].PLRankedRecords[1] < MAX_RANKED_RECORDS );
            if (recordDay >= firstOfMonth && recordDay < nextMonth)
            {
            	CachePlayerRecord( playerIndex, mapIndex, recordIndex, 2, PDat.Player[playerIndex].PLRankedRecords[2] < MAX_RANKED_RECORDS );
            }
        }
    }

    if( PDat.Player[playerIndex].RankedRecords.Length == 0 )
        return;

    for( i = 0; i < 3; ++ i )
    {
        if( (i == 0 && PDat.Player[playerIndex].PLRankedRecords[i] < MIN_PLAYER_RECORDS)
            || (i > 0 && PDat.Player[playerIndex].PLRankedRecords[i] < 1) )
        {
            PDat.Player[playerIndex].PLPoints[i] = 0.0;
            continue;
        }

        meanRating = (PDat.Player[playerIndex].PLPoints[i] / Min( PDat.Player[playerIndex].PLRankedRecords[i], MIN_PLAYER_RECORDS ));
		PDat.Player[playerIndex].PLPoints[i] = meanRating;
    }
}

private function CachePlayerRecord( int playerIndex, int mapIndex, int recordIndex, int listIndex, optional bool bAddPoints )
{
	if( bAddPoints )
	{
    	PDat.Player[playerIndex].PLPoints[listIndex] += RDat.Rec[mapIndex].PSRL[recordIndex].Points;
    }

	++ PDat.Player[playerIndex].PLRankedRecords[listIndex];
    // If the personal best time equals that of the #1 ranked time then it counts as Top Record,
    // - i.e. tied times with the best player are considered #1 as well!
    if( RDat.Rec[mapIndex].PSRL[recordIndex].SRT == RDat.Rec[mapIndex].PSRL[0].SRT )
    {
        ++ PDat.Player[playerIndex].PLTopRecords[listIndex];
    }
}

private function CacheRecordPoints()
{
	local int i;

	for( i = 0; i < RDat.Rec.Length; ++ i )
	{
        if( !RDat.IsRankedMap( i ) )
        {
            ResetRecordCache( i );
            continue;
        }

		CalcRecordPoints( i );
	}
}

private function ResetRecordCache( int mapIndex )
{
	local int i;

	for( i = 0; i < RDat.Rec[mapIndex].PSRL.Length; ++ i )
	{
		RDat.Rec[mapIndex].PSRL[i].Points = 0.0;
	}
}

// Return the slot for either the first matching map record or an empty bucket.
private function int FindMapBucket(string mapName, out array<int> mapSlots)
{
    local int i, nameLength, bucket, mask;
    local string normalizedName;

    normalizedName = Caps(mapName);
    nameLength = Len(normalizedName);
    mask = mapSlots.Length - 1;
    for (i = 0; i < nameLength; ++i) {
        bucket = (bucket*31 + Asc(Mid(normalizedName, i, 1))) & mask;
    }
    while (mapSlots[bucket] != 0 && !(RDat.Rec[mapSlots[bucket] - 1].TMN ~= mapName)) {
        bucket = (bucket + 1) & mask;
    }
    return bucket;
}

private function CacheActiveMaps()
{
    local array<string> installedMaps;
    local array<int> mapSlots;
    local int i, j, mapIndex, slotCount, bucket;

    BT.GetInstalledMaps(installedMaps);
    slotCount = 1;
    while (slotCount < RDat.Rec.Length*2) {
        slotCount *= 2;
    }
    mapSlots.Length = slotCount;
    for (i = 0; i < RDat.Rec.Length; ++i) {
        bucket = FindMapBucket(RDat.Rec[i].TMN, mapSlots);
        if (mapSlots[bucket] == 0) {
            mapSlots[bucket] = i + 1;
        }
    }
    for (i = 0; i < installedMaps.Length; ++i) {
        bucket = FindMapBucket(installedMaps[i], mapSlots);
        mapIndex = mapSlots[bucket] - 1;
        if (mapIndex < 0) {
            continue;
        }

        RDat.Rec[mapIndex].bMapIsActive = true;
        for (j = 0; j < RDat.Rec[mapIndex].SubLevels.Length; ++j) {
            RDat.Rec[RDat.Rec[mapIndex].SubLevels[j]].bMapIsActive = true;
        }
    }
    RDat.bCachVerified = true;
}

final function CalcTopLists()
{
    if( !RDat.bCachVerified )
    {
        CacheActiveMaps();
    }

    if( PDat.bCachedData )
    {
        PDat.InvalidateCache();
        PDat.bCachedData = false;
    }

    if( BT.bDebugMode || RDat.StatsNeedUpdate() )
    {
    	CacheRecordPoints();
    }
    CacheRecords();

    OverallTopList = new class'BTRanksList';
    OverallTopList.RanksTable = 0;
    QuarterlyTopList = new class'BTRanksList';
    QuarterlyTopList.RanksTable = 1;
    DailyTopList = new class'BTRanksList';
    DailyTopList.RanksTable = 2;

    CachePlayers();
    PDat.bCachedData = true;

    OverallTopList.Sort( BT );
    BT.MRI.RankedPlayersCount = OverallTopList.Items.Length;
    QuarterlyTopList.Sort( BT );
    DailyTopList.Sort( BT );
}

private function LogTimes( int mapIndex, out array<float> times )
{
	local int i;

	times.Length = RDat.Rec[mapIndex].PSRL.Length;
	for( i = 0; i < times.Length; ++ i )
	{
		times[i] = loge( loge( RDat.Rec[mapIndex].PSRL[i].SRT ) );
	}
}

private static function float Mean( out array<float> values )
{
    local int i, j;
    local float mean;

    j = Min( values.length, MAX_MAP_RECORDS );
    for( i = 0; i < j; ++ i )
    {
        mean += values[i];
    }
    return mean/j;
}

private static function float Std( out array<float> values, float meanValue )
{
	local int i, j;
	local float variance;

    j = Min( values.length, MAX_MAP_RECORDS );
	for( i = 0; i < j; ++ i )
	{
		variance += Square( values[i] - meanValue );
	}
	return Sqrt( variance/float(j - 1) );
}

final function CalcRecordPoints( int mapIndex )
{
	local int i;
	local array<float> times;
	local float timeMean, timeStd, timeMedian;

	LogTimes( mapIndex, times );
    if (times.Length == 0) {
        RDat.Rec[mapIndex].AverageRecordTime = 0.0;
        RDat.Rec[mapIndex].Rating = 0.0;
        return;
    }
	timeMean = Mean( times );
	timeStd = FMax( Std( times, timeMean ), 0.000001 );
	for( i = 0; i < times.Length; ++ i )
	{
		times[i] = -100.0*((times[i] - timeMean)/timeStd);
	}

    timeMedian = (Min( times.Length, MAX_MAP_RECORDS ) - 1)/2.0;
    timeMedian = (times[int(timeMedian)] + times[int(timeMedian + 0.5)])/2.0;
    for( i = 0; i < times.Length; ++ i )
    {
        RDat.Rec[mapIndex].PSRL[i].Points = 1000.00 + FMax( times[i] - timeMedian, -1000.0);
    }
    RDat.Rec[mapIndex].AverageRecordTime = Exp( Exp( timeMean ) );
    RDat.Rec[mapIndex].Rating = 1000.00 + FMax( timeMean - timeMedian, -1000.0);
}

final function int GetMaxMapRecords()
{
    return MAX_MAP_RECORDS;
}

final function int GetMinPlayerRecords()
{
    return MIN_PLAYER_RECORDS;
}

defaultproperties
{
}