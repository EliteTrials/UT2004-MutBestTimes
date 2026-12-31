class BTPlayerProfileReplicationInfo extends BTQueryDataReplicationInfo;

// Account variables
var string PlayerId, PlayerName;
var string CountryCode;
var int RegisterDate, LastPlayedDate;

// Record variables
var float RankedELORating, RankedELORatingChange;
var int
	NumStars, NumRankedRecords, NumRecords,
	NumObjectives, NumRounds, NumHijacks, NumFinishes,
	AchievementPoints;
var float PlayTime;

replication
{
	reliable if( bNetInitial )
        PlayerId, PlayerName,
		CountryCode,
		RegisterDate, LastPlayedDate,
		RankedELORating, RankedELORatingChange,
		NumStars, NumRankedRecords, NumRecords,
		NumObjectives, NumRounds,  NumHijacks, NumFinishes,
		AchievementPoints,
		PlayTime;
}

defaultproperties
{
	DataPanelClass=class'BTGUI_PlayerQueryDataPanel'
}
