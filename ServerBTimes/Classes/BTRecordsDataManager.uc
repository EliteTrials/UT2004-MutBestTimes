// Copyright 2014-2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTRecordsDataManager extends BTDataManagerBase;

var private BTServer_RecordsData RDat;
var private MutBestTimes BT;

final function BTServer_RecordsData Init()
{
    BT = MutBestTimes(Owner);
    RDat = Level.Game.LoadDataObject( class'BTServer_RecordsData', DataFileName, DataFileName );
    if( RDat == none )
    {
        RDat = Level.Game.CreateDataObject( class'BTServer_RecordsData', DataFileName, DataFileName );
    }
    if (RDat.Init(BT)) {
        MarkDirty();
    }
    return RDat;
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
