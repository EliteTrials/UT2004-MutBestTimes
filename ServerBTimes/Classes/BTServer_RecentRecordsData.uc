// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTServer_RecentRecordsData extends Object;

const VERSION = 1;

struct sRecentRecord
{
    var int Sequence, PlayerId, Rank, Flags, RecordedAt;
    var string MapName;
    var float RecordTime, TimeDelta, Rating;
    var transient int MapId;
};

struct sLegacyRecord
{
    var int Sequence, Rank, Flags;
    var string MapName, PlayerName, CountryCode;
    var float RecordTime, TimeDelta, Rating;
    var int Date, RecordedAt;
};

var int SavedDataVersion, SavedMedalsVersion, LastSequence, TopCount, PersonalCount, RingCapacity;
var array<sRecentRecord> TopEntries, PersonalEntries;
// Read once when migrating existing saves, then cleared before saving.
var array<sLegacyRecord> TopRecords, PersonalRecords;

struct sPlayerRecord
{
    var string MapName;
    var float RecordTime;
};

struct sPlayerHistory
{
    var int PlayerId; // The same one-based player ID used by the record tables.
    var array<sPlayerRecord> Records;
};

var array<sPlayerHistory> PlayerHistories;
var int LastWebsiteSequence;
var bool bLegacyImported, bUnixDatesMigrated;

struct sLostRecord
{
    var string MapName;
    var int NewHolderId;
    var float TimeGained;
};

struct sPendingLostRecords
{
    var int PlayerId, Count;
    var array<sLostRecord> Records;
};

var array<sPendingLostRecords> PendingLostRecords;
var bool bLegacyLostRecordsImported;

final function bool IsCompatible()
{
    return SavedDataVersion >= 0 && SavedDataVersion <= VERSION
        && SavedMedalsVersion <= class'BTServer_RecordsData'.static.GetMedalsVersion();
}

final function bool NeedsEntryMigration()
{
    return SavedDataVersion < VERSION;
}

final function FinishEntryMigration()
{
    TopRecords.Length = 0;
    PersonalRecords.Length = 0;
    bUnixDatesMigrated = true;
    SavedDataVersion = VERSION;
}
