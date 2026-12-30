//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTServer_RecordsData extends Object
    hidedropdown;

// Data structure changelog:
//      Version 0:
//      Version 5: Initialized awarded medals for all eligible records.
//      Version 6: Converted packed and split dates to Unix timestamps.
//      Version 7: Saved checkpoint respawns with each record.
//      Version 8: Counted checkpoint respawns for the complete round session.
const VERSION = 8;
const VERSION_MEDAL_BACKFILL = 5;
const VERSION_UNIX_TIMESTAMPS = 6;
const VERSION_CHECKPOINT_USES = 8;
const SIGNATURE = "EliotVU"; // Change the signature if you bump the version unofficially.

// Independent versions that effect data interpretation, but not data structure:
const POINTS_VERSION = 2;
const ACHIEVEMENTS_VERSION = 4;
const MEDALS_VERSION = 1;

const MIN_MAP_RECORDS = 5;
const MAPFLAG_MEDALS_INITIALIZED = 0x01;
const MAPFLAG_RANK_POINTS_PENDING = 0x02;

const RFLAG_CP = 0x01;
// ONLY USED DURING REPLICATION
    const RFLAG_UNRANKED = 0x02;
    const RFLAG_STAR = 0x04;
// --End
const RFLAG_GHOST = 0x08;
// Medal flags.
const RFLAG_Sapphire = 0x10;
const RFLAG_Iron = 0x20;
const RFLAG_Copper = 0x40;
const RFLAG_Bronze = 0x80;
const RFLAG_Silver = 0x100;
const RFLAG_Gold = 0x200;
const RFLAG_Dev = 0x400;
const RFLAG_MEDALS = 0x7F0;
const RFLAG_MEDAL_SHIFT = 4;

struct sSoloRecord
{
    /**
     * Player id to sBTPlayerInfo for this record holder.
     * 0 = none.
     * The index is 1 value higher and so should always be decremented by 1 to get the real index.
     */
    var int PLs "PlayerId";

    /** The trial rating (+1000.00 / -1000.00) for this record time. */
    var float Points "Rating";

    /** The record time in seconds. */
    var float SRT "Time";

    var deprecated int SRD[3]; // Deprecated day/month/year fields, read only during migration.
    var int RecordedAt;
    var string GhostHistory; // Downloaded package identity. Empty for locally recorded ghosts.
    var int ForeignServerId; // Zero for a run owned by this server.
    var byte SyncedMedals; // Standard awards acknowledged by the group, independent of PB time.
    var int MapVersion; // One-based index into the owning board. Zero means unknown.

    /** Additional given points by this record e.g. Keys or GroupTasks. TODO: Migrate to record stats. */
    var int ExtraPoints;

    /** Objectives that were completed during recording this record. TODO: Migrate to record stats. */
    var int ObjectivesCount;

    /** Holds certain conditions for this record, such as if a player set this record with a client spawn. */
    var int Flags;

    /** TODO: The rank when this record time was set. 0 means N/A */
    var int Rank;

    /** TODO: Stats id to sSoloRecordStats for this record. 0 means N/A */
    var int StatsId;

    /**
     * TODO: Record id to the previous sSoloRecord for this record. 0 means N/A
     * These should be stored and mapped to a map and player specific .uvx file that preserves older solo records.
     */
    var int PreviousRecordId;

    /** Checkpoint respawns used for this record; -1 for records predating round-session tracking. */
    var int CheckpointUses;

    // One-based handle into BTRanks. It moves with the record when its time changes.
    var transient int RankCacheId;
};

/**
 * Record stats that don't need to be immediately available.
 * Not wired yet, these should be stored independently in its own .uvx file per map.
 */
struct sSoloRecordStats
{
    var int CheckpointSets;
    var int CheckpointUses;

    /** Total deaths. */
    var int Deaths;
};

// Read-only ranking projection. Local PSRL remains the gameplay/ghost store.
struct GroupRun
{
    var int PlayerId, ServerPlayerId, Millis, Hundredths, Stamp;
};

var string RosterCursor;
var bool bRosterReady, bRosterDirty;

struct long sBTRecordInfo
{
    /** Trial Map name. */
    var string TMN "MapName";
    var array<string> MapDigests;
    var int LastMapVersion;
    // Sapphire through Gold, in exact milliseconds. Empty means no group benchmark.
    var array<int> GroupTargets;
    var array<GroupRun> GroupRuns, PendingGroupRuns;
    var bool bPendingGroupRuns;
    var string GroupRatingSample; // Sorted group PB milliseconds, or 0 below qualification.
    // Fixed 32-character digest followed by the former name. Aliases move with this board.
    var array<string> MapAliases;

    /** Trial Map Time. */
    var deprecated float TMT "Time";

    /** (Regular) The index of the players that own this record. */
    var deprecated int PLs[4];

    /** The amount of objectives each player did in this record.
     * Only the first index(0) is used in Solo and Group records.
     */
    var deprecated int Objs[4];

    /** Amount of times this record was hijacked(beaten). */
    var int TMHijacks;

    /** Amount of times people have failed to beat this record, this includes revotes but not deaths. */
    var int TMFailures;

    /** Amount of times people have completed this map. */
    var int TMFinish;

    /** All individual records */
    var array<sSoloRecord> PSRL "Records";

    /** Whether to ignore any point rewards for this record. */
    var bool bIgnoreStats;

    /** The Ghost is disabled on this map. */
    var bool TMGhostDisabled;

    /** True if we have this map in our maps folder. */
    var transient bool bMapIsActive;

    // Deprecated packed dates, read only during migration.
    var deprecated int RegisterDate, LastPlayedDate, LastRecordedDate;
    var int RegisteredAt, LastPlayedAt, LastRecordedAt;

    /** Amount of times this map has been played inc revotes. */
    var int Played;

    /** How many hours this map has been played for. */
    var float PlayHours;

    /** Various booleans for this record. */
    var int RecordFlags;

    /** [Cached] The average record time of this map. Calculated from @PSRL. */
    var float AverageRecordTime;

    /** [Cached] The rating based on the average record time of this map. */
    var float Rating;

    /** Configured map difficulty rating. Added by voltz */
    var float MapTier;
    var transient bool bGroupUnranked;
    var transient int GroupTierPlusOne;

    /** List of players (index) whom rated this map as "like". */
    var array<int> Dislikers;

    /** List of players (index) whom rated this map as "dislike". */
    var array<int> Likers;

    var transient float ReviewRating;

    /** List of map indexes to levels that belong to this map. Used to track whether if those levels are active.  */
    var array<int> SubLevels;
};

/** The list of all records made on this server. FIXME: Should be called Maps, as it currently stands ambiguous with solo records. */
var array<sBTRecordInfo> Rec "Maps";
var transient bool bGroupTargets, bUseGroupRankings;
var bool bSavedGroupRankings;
var string TargetDestination;
var string RatingCursor;
var bool bStoresPendingCalibrations;
var int MedalResetBoard; // One-based next board to invalidate on a forced medal scan.
// Calibration can arrive before a snapshot creates its first local PB.
struct PendingCalibration
{
    var string BoardName, Sample;
};
var array<PendingCalibration> PendingCalibrations;

// Keep unsent awards even if a tombstone removes the local record.
struct DeferredAward
{
    var string BoardName, Guid;
    var byte Mask;
};
var array<DeferredAward> DeferredAwards;

var int DataVersion "SavedDataVersion";
var string SavedSignature;
var int SavedPointsVersion;
// Cleared when ranking inputs change and renewed when this data is saved.
var string RankingsDataStamp;
var int SavedAchievementsVersion;
var int SavedMedalsVersion;
var transient BTServer_PlayersData PlayersData;
var transient bool bWarnedOversizedRecordList;
// Saved with the medal flags so player totals and their source records travel together.
struct sPlayerMedalTotals
{
    var int Tiers[7];
};
var array<sPlayerMedalTotals> PlayerMedalTotals;
var bool bMedalTierTotalsInitialized;
var transient bool bCachVerified, bMedalAwardsReset;

static final function int GetMedalsVersion()
{
    return MEDALS_VERSION;
}

static final function int GetDataVersion()
{
    return VERSION;
}

static final function int GetCheckpointUsesVersion()
{
    return VERSION_CHECKPOINT_USES;
}

static final function int ClearAwardedMedalFlags(int flags)
{
    return flags & ~RFLAG_MEDALS;
}

static final function int GetEarnedMedalMask(int flags)
{
    return (flags & RFLAG_MEDALS) >> RFLAG_MEDAL_SHIFT;
}

final function AddRecordMedals(int mapIndex, int recordIndex, int mask)
{
    Rec[mapIndex].PSRL[recordIndex].Flags = Rec[mapIndex].PSRL[recordIndex].Flags | (mask << RFLAG_MEDAL_SHIFT);
}

static final function int GetPublicRecordFlags(int flags)
{
    return flags & ~(RFLAG_MEDALS | RFLAG_STAR | RFLAG_UNRANKED);
}

final function bool NeedsMedalBackfill(int mapIndex)
{
    return (Rec[mapIndex].RecordFlags & MAPFLAG_MEDALS_INITIALIZED) == 0;
}

final function SetMedalsInitialized(int mapIndex, bool bInitialized)
{
    if (bInitialized) {
        Rec[mapIndex].RecordFlags = Rec[mapIndex].RecordFlags | MAPFLAG_MEDALS_INITIALIZED;
    } else {
        Rec[mapIndex].RecordFlags = Rec[mapIndex].RecordFlags & ~MAPFLAG_MEDALS_INITIALIZED;
    }
}

static final function int GetMinMapRecords()
{
    return MIN_MAP_RECORDS;
}

final function bool HasMedalTargets(int board)
{
    if (bGroupTargets)
        return Rec[board].GroupTargets.Length == 6;
    return IsRankedMap(board);
}

final function float EffectiveTier(int board)
{
    if (Rec[board].GroupTierPlusOne > 0)
        return (Rec[board].GroupTierPlusOne - 1) / 100.0;
    return Rec[board].MapTier;
}

final function bool IgnoreStats(int board)
{
    return Rec[board].bIgnoreStats || Rec[board].bGroupUnranked;
}

final function bool HasRoster()
{
    return bUseGroupRankings && bRosterReady;
}

final function int BoardCount(int board)
{
    if (HasRoster()) {
        return Rec[board].GroupRuns.Length;
    }
    return Rec[board].PSRL.Length;
}

final function sSoloRecord BoardRun(int board, int slot)
{
    local GroupRun entry;
    local sSoloRecord run;
    local int source;

    if (!HasRoster()) {
        return Rec[board].PSRL[slot];
    }
    entry = Rec[board].GroupRuns[slot];
    source = FindRecordSlot(board, entry.PlayerId);
    if (source >= 0 && Round(Rec[board].PSRL[source].SRT * 1000) == entry.Millis) {
        run.Flags = Rec[board].PSRL[source].Flags;
    }
    run.PLs = entry.PlayerId;
    run.SRT = float(entry.Millis) / 1000.0;
    run.RecordedAt = entry.Stamp;
    run.Points = float(entry.Hundredths) / 100.0;
    return run;
}

final function bool IsRankedMap(int mapIndex)
{
    if (HasRoster()) {
        return Rec[mapIndex].GroupRuns.Length > 0 && Rec[mapIndex].GroupRuns[0].Hundredths >= 0;
    }
    // Only the group sample determines shared eligibility. bMapIsActive
    // describes installed files and their sublevels, including for map voting.
    if (bUseGroupRankings) {
        return Len(Rec[mapIndex].GroupRatingSample) > 1 && Rec[mapIndex].PSRL.Length > 0;
    }
    return Rec[mapIndex].bMapIsActive && !IgnoreStats(mapIndex) && Rec[mapIndex].PSRL.Length >= MIN_MAP_RECORDS;
}

final function bool IsCompatible()
{
    return (SavedSignature == "" || SavedSignature == SIGNATURE)
        && DataVersion >= 0 && DataVersion <= VERSION
        && SavedPointsVersion <= POINTS_VERSION && SavedMedalsVersion <= MEDALS_VERSION
        && SavedAchievementsVersion <= ACHIEVEMENTS_VERSION;
}

final function bool Init(MutBestTimes mut)
{
    bMedalAwardsReset = false;
    PlayersData = mut.PDat;
    return ConvertData();
}

final function bool ConvertData()
{
    local bool isDirty;

    if (SavedSignature == "") {
        SavedSignature = SIGNATURE;
    }

    if (SIGNATURE != SavedSignature) {
        Warn("Data incompatible, the existing data signature does not match the current BestTime's signature.");
        return false;
    }

    if (DataVersion > VERSION) {
        Warn("Data incompatible, the existing data is newer than the current BestTimes's version.");
        return isDirty;
    }

    if (SavedMedalsVersion < MEDALS_VERSION) {
        ResetMedalAwards();
        isDirty = true;
    }

    if (DataVersion == VERSION) {
        return IsDirty;
    }

    isDirty = ConvertRecords() || isDirty;
    RankingsDataStamp = "";
    DataVersion = VERSION;
    return isDirty;
}

final function bool NeedsAchievementMigration()
{
    return SavedSignature == SIGNATURE && DataVersion <= VERSION
        && SavedAchievementsVersion < ACHIEVEMENTS_VERSION;
}

final function int GetSavedAchievementsVersion()
{
    return SavedAchievementsVersion;
}

final function CompleteAchievementMigration()
{
    SavedAchievementsVersion = ACHIEVEMENTS_VERSION;
}

private function ResetMedalAwards()
{
    local int mapIndex;

    PlayerMedalTotals.Length = 0;
    bMedalTierTotalsInitialized = false;
    for (mapIndex = 0; mapIndex < Rec.Length; ++mapIndex) {
        ResetMapMedalAwards(mapIndex);
    }
    SavedMedalsVersion = MEDALS_VERSION;
    bMedalAwardsReset = true;
}

final function ResetMapMedalAwards(int mapIndex)
{
    local int i;

    SetMedalsInitialized(mapIndex, false);
    for (i = 0; i < Rec[mapIndex].PSRL.Length; ++i) {
        Rec[mapIndex].PSRL[i].Flags = ClearAwardedMedalFlags(Rec[mapIndex].PSRL[i].Flags);
    }
}

private function bool ConvertRecords()
{
    local int i, j, l;

    Log( "Updating the data format of records to version" @ VERSION @ "from version" @ DataVersion, 'MutBestTimes' );
    if( DataVersion == 0 )
    {
        for( i = 0; i < Rec.Length; ++ i )
        {
            // Make each solo/group record have atleast one objective.
            for( j = 0; j < Rec[i].PSRL.Length; ++ j )
            {
                Rec[i].PSRL[j].ObjectivesCount = 1;
            }

            // Convert RTR records to the solo format.
            if( Rec[i].TMT != 0 && Rec[i].PLs[0] != 0 && Rec[i].PSRL.Length == 0 )
            {
                for( l = 0; l < 4; ++ l )
                {
                    if( Rec[i].PLs[l] == 0 )
                    {
                        break;
                    }
                    j = Rec[i].PSRL.Length;
                    Rec[i].PSRL.Length = j + 1;
                    Rec[i].PSRL[j].PLs = Rec[i].PLs[l];
                    Rec[i].PSRL[j].SRT = Rec[i].TMT;
                    Rec[i].PSRL[j].RecordedAt = class'BTUnixTime'.static.ImportPackedDate(Rec[i].LastRecordedDate);
                    Rec[i].PSRL[j].ObjectivesCount = Rec[i].Objs[l];
                    Rec[i].PLs[l] = 0; // deprecated
                }
                Rec[i].TMT = 0; // deprecated
            }
        }
    }

    if (DataVersion < VERSION_MEDAL_BACKFILL) {
        // Ranked maps are detected after load. Invalidate the caches so medals are backfilled then.
        bMedalTierTotalsInitialized = false;
        for (i = 0; i < Rec.Length; ++i) {
            SetMedalsInitialized(i, false);
        }
    }

    if (DataVersion < VERSION_UNIX_TIMESTAMPS) {
        for (i = 0; i < Rec.Length; ++i) {
            if (Rec[i].RegisteredAt == 0) {
                Rec[i].RegisteredAt = class'BTUnixTime'.static.ImportPackedDate(Rec[i].RegisterDate);
            }
            if (Rec[i].LastPlayedAt == 0) {
                Rec[i].LastPlayedAt = class'BTUnixTime'.static.ImportPackedDate(Rec[i].LastPlayedDate);
            }
            if (Rec[i].LastRecordedAt == 0) {
                Rec[i].LastRecordedAt = class'BTUnixTime'.static.ImportPackedDate(Rec[i].LastRecordedDate);
            }
            Rec[i].RegisterDate = 0;
            Rec[i].LastPlayedDate = 0;
            Rec[i].LastRecordedDate = 0;
            for (j = 0; j < Rec[i].PSRL.Length; ++j) {
                if (Rec[i].PSRL[j].SRD[2] == 0) {
                    continue;
                }

                if (Rec[i].PSRL[j].RecordedAt == 0) {
                    Rec[i].PSRL[j].RecordedAt = class'BTUnixTime'.static.FromDate(
                        Rec[i].PSRL[j].SRD[2], Rec[i].PSRL[j].SRD[1], Rec[i].PSRL[j].SRD[0]);
                }
                Rec[i].PSRL[j].SRD[0] = 0;
                Rec[i].PSRL[j].SRD[1] = 0;
                Rec[i].PSRL[j].SRD[2] = 0;
            }
        }
    }

    if (DataVersion < VERSION_CHECKPOINT_USES) {
        for (i = 0; i < Rec.Length; ++i) {
            for (j = 0; j < Rec[i].PSRL.Length; ++j) {
                Rec[i].PSRL[j].CheckpointUses = -1;
            }
        }
    }

    return true;
}

final function bool HasPendingRankPoints(int mapIndex)
{
    return (Rec[mapIndex].RecordFlags & MAPFLAG_RANK_POINTS_PENDING) != 0;
}

final function SetPendingRankPoints(int mapIndex, bool bPending)
{
    if (bPending) {
        Rec[mapIndex].RecordFlags = Rec[mapIndex].RecordFlags | MAPFLAG_RANK_POINTS_PENDING;
    } else {
        Rec[mapIndex].RecordFlags = Rec[mapIndex].RecordFlags & ~MAPFLAG_RANK_POINTS_PENDING;
    }
}

final function bool StatsNeedUpdate()
{
    local bool needsUpdate;

    needsUpdate = SavedPointsVersion < POINTS_VERSION;
    if( needsUpdate )
    {
        SavedPointsVersion = POINTS_VERSION;
    }
    return needsUpdate;
}

/**
 * Takes another copy of BTServer_RecordsData, and imports its best records into the current instance.
 * The mapping of player slots is assumed to be identical to that of the current PlayersData instance!
 * The importing RecordsData is also assumed to be unique and thus not derived from the current RecordsData. (i.e. it has to be a save from a pre-reset)
 */
final function MergeDataFrom(
    BTServer_PlayersData PDat,
    BTServer_RecordsData other,
    optional bool onlyMergeTime,
    optional BTRanks liveRanks )
{
    local int i, mapIdx;
    local int j, recIdx;
    local bool bBestReplaced;

    // First convert the old format to our newest format, if possible at all? (compatible as far 2009)
    other.ConvertData();

    for( i = 0; i < other.Rec.Length; ++ i )
    {
        mapIdx = FindRecord( other.Rec[i].TMN );
        if( mapIdx != -1 )
        {
            // Add the old PlayedCount to our record instance.
            if( !onlyMergeTime )
            {
                Rec[mapIdx].Played += other.Rec[i].Played;
                Rec[mapIdx].PlayHours += other.Rec[i].PlayHours;
                Rec[mapIdx].TMHijacks += other.Rec[i].TMHijacks;
                Rec[mapIdx].TMFinish += other.Rec[i].TMFinish;
            }

            Rec[mapIdx].RecordFlags = Rec[mapIdx].RecordFlags & ~MAPFLAG_MEDALS_INITIALIZED;
            for( j = 0; j < other.Rec[i].PSRL.Length; ++ j )
            {
                recIdx = FindRecordSlot( mapIdx, other.Rec[i].PSRL[j].PLs );
                if( recIdx == -1 )
                {
                    // We didn't have this individuals record, so let's add it.
                    recIdx = Rec[mapIdx].PSRL.Length;
                    Rec[mapIdx].PSRL.Length = recIdx + 1;

                    // Log( "Adding new record to" @ other.Rec[i].TMN, 'MutBestTimes' );
                }

                // Copy all the data over, if this is a new record, or if the time is faster.
                if( Rec[mapIdx].PSRL[recIdx].SRT == 0.0 || Rec[mapIdx].PSRL[recIdx].SRT > other.Rec[i].PSRL[j].SRT )
                {
                    // Log( "Adding improved record to" @ other.Rec[i].TMN, 'MutBestTimes' );
                    Rec[mapIdx].PSRL[recIdx].PLs = other.Rec[i].PSRL[j].PLs;
                    Rec[mapIdx].PSRL[recIdx].SRT = other.Rec[i].PSRL[j].SRT;
                    Rec[mapIdx].PSRL[recIdx].MapVersion = InternVersion(mapIdx,
                        other.VersionHash(i, other.Rec[i].PSRL[j].MapVersion));
                    Rec[mapIdx].PSRL[recIdx].GhostHistory = other.Rec[i].PSRL[j].GhostHistory;
                    Rec[mapIdx].PSRL[recIdx].ForeignServerId = other.Rec[i].PSRL[j].ForeignServerId;
                    Rec[mapIdx].PSRL[recIdx].RecordedAt = other.Rec[i].PSRL[j].RecordedAt;
                    Rec[mapIdx].PSRL[recIdx].ExtraPoints = other.Rec[i].PSRL[j].ExtraPoints;
                    Rec[mapIdx].PSRL[recIdx].ObjectivesCount = other.Rec[i].PSRL[j].ObjectivesCount;
                    Rec[mapIdx].PSRL[recIdx].CheckpointUses = other.Rec[i].PSRL[j].CheckpointUses;
                    Rec[mapIdx].PSRL[recIdx].Flags = (other.Rec[i].PSRL[j].Flags & ~(RFLAG_STAR | RFLAG_UNRANKED))
                        | (Rec[mapIdx].PSRL[recIdx].Flags & RFLAG_MEDALS);

                    // Our first record time was improved.
                    if( recIdx == 0 )
                    {
                        // Log( "Adding best record to" @ other.Rec[i].TMN, 'MutBestTimes' );
                        bBestReplaced = true;
                    }
                }
                Rec[mapIdx].PSRL[recIdx].Flags = Rec[mapIdx].PSRL[recIdx].Flags
                    | (other.Rec[i].PSRL[j].Flags & RFLAG_MEDALS);
            }

            if( bBestReplaced )
            {
                bBestReplaced = false;

                // Fails since the last hijack.
                Rec[mapIdx].TMFailures = other.Rec[i].TMFailures;
            }

            // Re-sort the player records.
            SortRecords( Rec[mapIdx].PSRL );
        }
        else
        {
            // We don't have this map, copy the entire map's data.
            mapIdx = Rec.Length;
            Rec.Length = mapIdx + 1;
            Rec[mapIdx] = other.Rec[i];
            Log( "Registering new record" @ other.Rec[i].TMN, 'MutBestTimes' );
        }
        RankingsDataStamp = "";
        SetPendingRankPoints(mapIdx, true);
        if (liveRanks != none) {
            liveRanks.MapRecordsImported(mapIdx);
        }
    }
}

final function PreserveAwards(int board, int slot, string guid)
{
    local int mask, i;

    mask = GetEarnedMedalMask(Rec[board].PSRL[slot].Flags) & 63;
    if (mask == 0 || (mask == Rec[board].PSRL[slot].SyncedMedals
        && (MedalResetBoard == 0 || MedalResetBoard > board + 1)))
        return;
    for (i = 0; i < DeferredAwards.Length; ++i)
        if (DeferredAwards[i].BoardName ~= Rec[board].TMN && DeferredAwards[i].Guid ~= guid)
            break;
    if (i == DeferredAwards.Length)
        DeferredAwards.Length = i + 1;
    DeferredAwards[i].BoardName = Rec[board].TMN;
    DeferredAwards[i].Guid = guid;
    DeferredAwards[i].Mask = byte(DeferredAwards[i].Mask | mask);
}

final function CacheCalibration(string boardName, string sample)
{
    local int i;
    for (i = 0; i < PendingCalibrations.Length; ++i)
        if (PendingCalibrations[i].BoardName ~= boardName)
            break;
    if (i == PendingCalibrations.Length)
        PendingCalibrations.Length = i + 1;
    PendingCalibrations[i].BoardName = boardName;
    PendingCalibrations[i].Sample = sample;
}

// TODO: Rename to CreateMapIndex
final function int CreateRecord(string mapName, int registeredAt)
{
    local int i, j;

    i = Rec.Length;
    Rec.Length = i + 1;
    Rec[i].TMN = mapName;
    Rec[i].RegisteredAt = registeredAt;
    if (bUseGroupRankings)
    {
        for (j = 0; j < PendingCalibrations.Length; ++j)
        {
            if (!(PendingCalibrations[j].BoardName ~= mapName))
                continue;
            Rec[i].GroupRatingSample = PendingCalibrations[j].Sample;
            PendingCalibrations.Remove(j, 1);
            break;
        }
    }

    return i;
}

// TODO: Rename to DeleteMapIndex
final function DeleteMapRecord(int mapIndex)
{
    local int i, j, sublevelIndex;

    Rec.Remove(mapIndex, 1);
    RankingsDataStamp = "";
    for (i = 0; i < Rec.Length; ++i) {
        for (j = Rec[i].SubLevels.Length - 1; j >= 0; --j) {
            sublevelIndex = Rec[i].SubLevels[j];
            if (sublevelIndex == mapIndex) {
                Rec[i].SubLevels.Remove(j, 1);
            } else if (sublevelIndex > mapIndex) {
                Rec[i].SubLevels[j] = sublevelIndex - 1;
            }
        }
    }
}

final function string VersionHash(int board, int version)
{
    if (version > 0 && version <= Rec[board].MapDigests.Length)
        return Rec[board].MapDigests[version - 1];
    return "";
}

final function int InternVersion(int board, string digest)
{
    local int i;
    if (!class'BTDiscordAuth'.static.IsHex(digest, 32))
        return 0;
    for (i = 0; i < Rec[board].MapDigests.Length; ++i)
        if (Rec[board].MapDigests[i] ~= digest)
            return i + 1;
    Rec[board].MapDigests[i] = digest;
    return i + 1;
}

static final function string ModernName(string mapName)
{
    if (Left(mapName, 8) ~= "AS-Solo-")
        return "STR-" $ Mid(mapName, 8);
    if (Left(mapName, 9) ~= "AS-Group-")
        return "GTR-" $ Mid(mapName, 9);
    if (Left(mapName, 3) ~= "AS-")
        return "RTR-" $ Mid(mapName, 3);
    return "";
}

final function int AliasBoard(string mapName, string digest, out int known)
{
    local int i, j;
    known = 0;
    for (i = 0; i < Rec.Length; ++i)
        for (j = 0; j < Rec[i].MapAliases.Length; ++j)
            if (Mid(Rec[i].MapAliases[j], 32) ~= mapName)
            {
                known = 1;
                if (Left(Rec[i].MapAliases[j], 32) ~= digest)
                    return i;
            }
    return -1;
}

final function string ResolveLoadedMap(string mapName, string digest, optional out int created)
{
    local int board, i;
    local int known;
    local string candidate;
    if (!class'BTDiscordAuth'.static.IsHex(digest, 32))
        return mapName;
    board = AliasBoard(mapName, digest, known);
    if (board >= 0)
        return Rec[board].TMN;
    candidate = ModernName(mapName);
    if (known != 0 || candidate == "" || FindRecord(mapName) >= 0)
        return mapName;
    board = FindRecord(candidate);
    if (board < 0)
        return mapName;
    for (i = 0; i < Rec[board].MapDigests.Length; ++i)
        if (Rec[board].MapDigests[i] ~= digest)
            break;
    if (i > 0 && i == Rec[board].MapDigests.Length)
        return mapName;
    created = 1;
    Rec[board].MapAliases[Rec[board].MapAliases.Length] = digest $ mapName;
    return Rec[board].TMN;
}

// Returns the map index for the given map name, -1 if none.
// TODO: Rename to FindMapIndex
final function int FindRecord( string mapName )
{
    local int i;

    for( i = 0; i < Rec.Length; ++ i )
    {
        if( Rec[i].TMN ~= mapName )
        {
            return i;
        }
    }
    return -1;
}

final function bool HasMapPersonalBest(int mapIndex, int playerId)
{
    return FindRecordSlot(mapIndex, playerId) >= 0 || HasSubLevelPersonalBest(mapIndex, playerId);
}

private function bool HasSubLevelPersonalBest(int mapIndex, int playerId)
{
    local int i, levelIndex;

    for (i = 0; i < Rec[mapIndex].SubLevels.Length; ++i) {
        levelIndex = Rec[mapIndex].SubLevels[i];
        if (FindRecordSlot(levelIndex, playerId) >= 0) {
            return true;
        }
    }
    return false;
}

final function PopulateMapVoteStats(
    int mapIndex,
    BTServer_PlayersData playerData,
    int requesterPlayerId,
    bool bDailyTrophy,
    out BTClient_VRI.MapVoteItem item,
    optional bool bSublevel)
{
    local int playerIndex, i, levelIndex, personalRecordIndex;

    item.bHasStats = true;
    item.PlayCentihours = int(Rec[mapIndex].PlayHours*100.0);
    item.Tier = EffectiveTier(mapIndex);
    item.RecordCount = Rec[mapIndex].PSRL.Length;

    if (!bSublevel) {
        // Trial times belong to individual levels, but their record counts can be combined.
        for (i = 0; i < Rec[mapIndex].SubLevels.Length; ++i) {
            levelIndex = Rec[mapIndex].SubLevels[i];
            if (levelIndex >= 0 && levelIndex < Rec.Length && levelIndex != mapIndex) {
                item.RecordCount += Rec[levelIndex].PSRL.Length;
            }
        }
    }

    if (bDailyTrophy) {
        item.Flags = item.Flags | class'BTClient_VRI'.default.MVF_DailyTrophy;
    }
    item.MedalMask = 0;
    if (requesterPlayerId > 0) {
        personalRecordIndex = FindRecordSlot(mapIndex, requesterPlayerId);
        if (personalRecordIndex >= 0) {
            item.MedalMask = class'BTMedals'.static.GetDisplayMask(self, mapIndex, personalRecordIndex);
        }
        if (personalRecordIndex >= 0 || (!bSublevel && HasSubLevelPersonalBest(mapIndex, requesterPlayerId))) {
            item.Flags = item.Flags | class'BTClient_VRI'.default.MVF_PersonalBest;
        }
    }
    if (Rec[mapIndex].PSRL.Length > 0) {
        item.BestTime = Rec[mapIndex].PSRL[0].SRT;
        if ((Rec[mapIndex].PSRL[0].Flags & RFLAG_CP) != 0) {
            item.Flags = item.Flags | class'BTClient_VRI'.default.MVF_Checkpoint;
        }
        playerIndex = Rec[mapIndex].PSRL[0].PLs - 1;
        if (playerIndex >= 0 && playerIndex < playerData.Player.Length) {
            item.HolderName = playerData.Player[playerIndex].PLName;
            item.HolderCountryCode = playerData.Player[playerIndex].IpCountry;
        }
    }
}

// TODO: Rename to FindMapIndexByPartialName
final function int FindRecordMatch( string mapName )
{
    local int i;

    i = FindRecord( mapName );
    if( i != -1 )
        return i;

    mapName = Locs( mapName );
    for( i = 0; i < Rec.Length; ++ i )
    {
        if( InStr( Locs( Rec[i].TMN ), mapName ) != -1 )
        {
            return i;
        }
    }
    return -1;
}

// TODO: Rename to FindMapRecordIndex
final function int FindRecordSlot( int mapIndex, int playerId )
{
    local int i, j;

    if (playerId == 0) {
        return -1;
    }

    j = Rec[mapIndex].PSRL.Length;
    if (j > PlayersData.Player.Length) {
        if (!bWarnedOversizedRecordList) {
            Warn("Personal record list for" @ Rec[mapIndex].TMN @ "exceeds registered player count:" @ j @ ">" @ PlayersData.Player.Length);
            bWarnedOversizedRecordList = true;
        }
        j = PlayersData.Player.Length;
    }
    for( i = 0; i < j; ++ i )
    {
        if( Rec[mapIndex].PSRL[i].PLs == playerId )
        {
            return i;
        }
    }
    return -1;
}

// TODO: Rename to FindMapIndexByPlayerIndex
final function int FindRecordByPlayerIndex( int mapIndex, int playerIndex )
{
    local int i;

    for( i = 0; i < Rec[mapIndex].PSRL.Length; ++ i )
    {
        if( Rec[mapIndex].PSRL[i].PLs-1 == playerIndex )
        {
            return i;
        }
    }
    return -1;
}

// 0 = no rank
final function int GetPlayerRank( int mapIndex, int playerId )
{
    local int rank;

    if (playerId == 0) {
        return -1;
    }

    rank = FindRecordSlot( mapIndex, playerId );
    if( rank != -1 )
        return rank + 1;

    return 0;
}

final function int OpenRecordSlot( out array<sSoloRecord> times, float recordTime )
{
    local int i, j, k;
    local float p;

    if( times.Length == 0 )
    {
        times.Length = 1;
        return 0;
    }

    j = times.Length - 1;
    while( i <= j )
    {
        k = (i + j)/2.0;
        p = times[k].SRT;
        if( recordTime < p )
        {
            j = k - 1;
        }
        else if( recordTime > p )
        {
            i = k + 1;
        }
        else break;
    }
    k += int(recordTime >= p);
    times.Insert( k, 1 );
    return k;
}

final function SortRecords( out array<sSoloRecord> times )
{
    local int i, j, y, z;
    local sSoloRecord tmp;

    j = times.Length;
    for( i = 0; i < (j - 1); ++ i )
    {
        z = i;
        for( y = (i + 1); y < j; ++ y )
            if( times[y].SRT < times[z].SRT )
                z = y;

        tmp = times[z];
        times[z] = times[i];
        times[i] = tmp;
    }
}

final function bool PlayerLikeMap( int mapIndex, int playerIndex )
{
    local int i;

    for( i = 0; i < Rec[mapIndex].Likers.Length; ++ i )
    {
        if( Rec[mapIndex].Likers[i] == playerIndex )
        {
            return false;
        }
    }

    for( i = 0; i < Rec[mapIndex].Dislikers.Length; ++ i )
    {
        if( Rec[mapIndex].Dislikers[i] == playerIndex )
        {
            Rec[mapIndex].Dislikers.Remove( i, 1 );
            break;
        }
    }

    Rec[mapIndex].Likers[Rec[mapIndex].Likers.Length] = playerIndex;
    UpdateMapRating( mapIndex );
    return true;
}

final function bool PlayerDislikeMap( int mapIndex, int playerIndex )
{
    local int i;

    for( i = 0; i < Rec[mapIndex].Dislikers.Length; ++ i )
    {
        if( Rec[mapIndex].Dislikers[i] == playerIndex )
        {
            return false;
        }
    }

    for( i = 0; i < Rec[mapIndex].Likers.Length; ++ i )
    {
        if( Rec[mapIndex].Likers[i] == playerIndex )
        {
            Rec[mapIndex].Likers.Remove( i, 1 );
            break;
        }
    }

    Rec[mapIndex].Dislikers[Rec[mapIndex].Dislikers.Length] = playerIndex;
    UpdateMapRating( mapIndex );
    return true;
}

private function UpdateMapRating( int mapIndex )
{
    Rec[mapIndex].ReviewRating = float(Rec[mapIndex].Likers.Length)/float(Rec[mapIndex].Dislikers.Length + Rec[mapIndex].Likers.Length);
}

final function string GetMapRating( int mapIndex )
{
    return string(Rec[mapIndex].ReviewRating*10.00);
}

defaultproperties
{
}
