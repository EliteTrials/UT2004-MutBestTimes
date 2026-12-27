// Copyright 2014-2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTRecordsDataManager extends BTDataManagerBase;

var private BTServer_RecordsData RDat;
var private MutBestTimes BT;

final function bool TryLoad(string suffix)
{
    DataFileName = default.DataFileName $ suffix;
    RDat = Level.Game.LoadDataObject(class'BTServer_RecordsData', DataFileName, DataFileName);
    if (RDat == none) {
        if (!PackageExists(Level.Game, DataFileName)) {
            return true;
        }
        Warn("Cannot read existing package" @ DataFileName);
        return false;
    }
    if (!RDat.IsCompatible()) {
        Warn("Incompatible package" @ DataFileName @ "version" @ RDat.DataVersion @ "signature" @ RDat.SavedSignature);
        return false;
    }
    return true;
}

final function BTServer_RecordsData Init()
{
    BT = MutBestTimes(Owner);
    if (RDat == none) {
        RDat = Level.Game.CreateDataObject(class'BTServer_RecordsData', DataFileName, DataFileName);
    }
    if (RDat.Init(BT)) {
        MarkDirty();
    }
    return RDat;
}

// A local session can disappear without travel or logout. Dedicated servers
// coalesce finishes on a fixed deadline so continuous play cannot defer the save.
final function PersistFinish()
{
    if (Level.NetMode == NM_DedicatedServer) {
        ScheduleSave();
        return;
    }
    FlushRecords(true);
}

final function ScheduleSave()
{
    if (TimerRate == 0)
        SetTimer(5.0, false);
}

event Timer()
{
    FlushRecords(false);
}

final function bool FlushRecords(bool drainGhosts)
{
    SetTimer(0, false);
    if (drainGhosts && BT.GhostManager != none && BT.GhostManager.Saver != none)
        BT.GhostManager.Saver.FlushSaveQueue();

    // Record slots refer to player IDs. Persist new players first.
    if (BT.SavePlayers() && BT.SaveRecords())
        return true;

    Warn("Failed to persist Trials players or records. Retrying in 30 seconds.");
    SetTimer(30.0, false);
    return false;
}

final function GetTopPlayerGuids(int mapIndex, out array<string> outPlayerGuids)
{
    local int i;

    for( i = 0; i < Min(RDat.Rec[mapIndex].PSRL.Length, 3); ++ i )
    {
        if ((RDat.Rec[mapIndex].PSRL[i].Flags & 0x08/* RFLAG_GHOST */) != 0)
        {
            outPlayerGuids[outPlayerGuids.Length] = BT.PDat.Player[RDat.Rec[mapIndex].PSRL[i].PLs-1].PLID;
        }
    }
}

defaultproperties
{
    DataFileName="BestTimes_RecordsData"
}
