class BTRecordReplicationInfo extends BTQueryDataReplicationInfo;

var string PlayerId, MapId, PlayerName, MapName;

var int RecordRank, RecordDate, Completed;
var float RecordTime;
var int Targets[6];
var int ArchitectMillis, TasMillis;
var bool bTargetsPending, bComparable;
var float AverageDodgeTiming, BestDodgeTiming, WorstDodgeTiming;
var int GhostId;
var bool bIsCurrentMap;

var float RequesterRecordTime;
var bool bRequesterHasRecord, bRequesterRecordUsedCheckpoint;

replication
{
    reliable if (bNetInitial)
        PlayerId, MapId, PlayerName, MapName,
        Targets, bComparable, RecordRank, RecordTime, RecordDate,
        Completed,
        AverageDodgeTiming, BestDodgeTiming, WorstDodgeTiming,
        GhostId,
        bIsCurrentMap;

    reliable if (bNetInitial)
        RequesterRecordTime, bRequesterHasRecord, bRequesterRecordUsedCheckpoint;

    reliable if (Role == ROLE_Authority)
        ArchitectMillis, TasMillis, bTargetsPending;
}

defaultproperties
{
    DataPanelClass=class'BTGUI_RecordQueryDataPanel'
    Completed=1
    AverageDodgeTiming=0.43
    BestDodgeTiming=0.40
    WorstDodgeTiming=0.47
}
