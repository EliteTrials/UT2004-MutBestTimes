class BTServer_MaplistRecord extends MaplistRecord;

const CACHE_INDEX_BUCKETS = 4093;

struct sCacheIndexEntry
{
    var string MapName;
    var int MapIndex, Next;
};

var private transient array<int> CacheIndexBuckets;
var private transient array<sCacheIndexEntry> CacheIndexEntries;
var private transient string SourceRecordName;

final function InitializeFromStockRecord(MaplistRecord record, string recordName)
{
    SourceRecordName = recordName;
    Title = record.GetTitle();
    GameType = record.GetGameType();
    Active = record.GetActiveMapIndex();
    Maps = record.GetMaps();
    bDirty = false;
}

final function string GetSourceRecordName()
{
    return SourceRecordName;
}

function SetCacheMaps(array<MaplistRecord.MapItem> cacheMaps)
{
    CachedMaps = cacheMaps;
    BuildCacheIndex();
    VerifyMaps();
}

function int GetCacheIndex(string mapName)
{
    local int bucket, entry, visited;

    mapName = class'MaplistRecord'.static.GetBaseMapName(mapName);
    mapName = Caps(mapName);
    if (mapName == "") {
        return -1;
    }

    bucket = GetCacheIndexBucket(mapName);
    entry = CacheIndexBuckets[bucket];
    for (visited = 0; entry >= 0 && entry < CacheIndexEntries.Length
        && visited < CacheIndexEntries.Length; ++visited) {
        if (CacheIndexEntries[entry].MapName == mapName) {
            return CacheIndexEntries[entry].MapIndex;
        }
        entry = CacheIndexEntries[entry].Next;
    }

    return -1;
}

function Save()
{
    local MaplistRecord record;

    if (!bDirty) {
        return;
    }

    record = new(None, Repl(SourceRecordName, " ", Chr(27))) class'MaplistRecord';
    record.SetTitle(GetTitle());
    record.SetGameType(GetGameType());
    record.SetMapItemList(GetMaps());
    record.SetActiveMap(GetActiveMapIndex());
    record.Save();
    bDirty = false;
}

private function BuildCacheIndex()
{
    local int i, bucket, entry;
    local string mapName;

    CacheIndexBuckets.Length = CACHE_INDEX_BUCKETS;
    for (i = 0; i < CacheIndexBuckets.Length; ++i) {
        CacheIndexBuckets[i] = -1;
    }
    CacheIndexEntries.Length = 0;

    // Build backwards so duplicate map names keep the stock lookup's first-match behavior.
    for (i = CachedMaps.Length - 1; i >= 0; --i) {
        mapName = Caps(CachedMaps[i].MapName);
        bucket = GetCacheIndexBucket(mapName);
        entry = CacheIndexEntries.Length;
        CacheIndexEntries.Length = entry + 1;
        CacheIndexEntries[entry].MapName = mapName;
        CacheIndexEntries[entry].MapIndex = i;
        CacheIndexEntries[entry].Next = CacheIndexBuckets[bucket];
        CacheIndexBuckets[bucket] = entry;
    }
}

private static function int GetCacheIndexBucket(string mapName)
{
    local int i, hash;

    for (i = 0; i < Len(mapName); ++i) {
        hash = (hash*31 + Asc(Mid(mapName, i, 1))) % CACHE_INDEX_BUCKETS;
    }
    return hash;
}
