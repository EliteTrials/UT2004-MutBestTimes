// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTMedals extends Info;

enum ERecordMedal
{
    RM_None,
    RM_Sapphire,
    RM_Iron,
    RM_Copper,
    RM_Bronze,
    RM_Silver,
    RM_Gold,
    RM_Dev
};

var private MutBestTimes BT;
var protected BTServer_PlayersData PDat;
var protected BTServer_RecordsData RDat;

event PostBeginPlay()
{
	BT = MutBestTimes(Owner);
	PDat = BT.PDat;
	RDat = BT.RDat;
}

final static function ERecordMedal GetRecordMedal(int rank, float recordTime, float avgTime)
{
    if (rank == 1)
        return RM_Gold;

    if (rank == 2)
        return RM_Silver;

    if (rank == 3)
        return RM_Bronze;

    if (rank == 4)
        return RM_Copper;

    if (rank == 5)
        return RM_Iron;

    if (recordTime < avgTime)
        return RM_Sapphire;

    return RM_None;
}
