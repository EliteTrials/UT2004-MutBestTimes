// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTServer_RecentRecordsData extends Object
    dependson(BTClient_ClientReplication);

var int LastSequence, TopCount, PersonalCount, RingCapacity;
var array<BTClient_ClientReplication.sRecentRecordRow> TopRecords, PersonalRecords;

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
