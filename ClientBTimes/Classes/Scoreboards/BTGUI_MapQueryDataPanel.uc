// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_MapQueryDataPanel extends BTGUI_QueryDataPanel;

defaultproperties
{
    DataRows(0)=(Caption="First Played On",Bind=RegisterDate,Format=F_Date)
    DataRows(1)=(Caption="Last Played On",Bind=LastPlayedDate,Format=F_Date)
    DataRows(2)=(Caption="Is Ranked",Bind=bIsRanked,Format=F_Bool)
    DataRows(3)=(Caption="Is Available",Bind=bMapIsActive,Format=F_Bool)
    DataRows(4)=(Caption="Trial Rating",Bind=Rating,Format=F_Rating)
    DataRows(5)=(Caption="Mean Record Time",Bind=AverageRecordTime,Format=F_Time)
    DataRows(6)=(Caption="Played Hours",Bind=PlayHours,Format=F_Hours)
    DataRows(7)=(Caption="Completions",Bind=CompletedCount,Format=F_Numeric)
    DataRows(8)=(Caption="Record Hijacks",Bind=HijackedCount,Format=F_Numeric)
    DataRows(9)=(Caption="Failed Sessions",Bind=FailedCount,Format=F_Numeric)
}
