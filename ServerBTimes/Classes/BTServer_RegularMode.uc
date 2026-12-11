//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTServer_RegularMode extends BTServer_ASMode;

static function bool DetectMode( MutBestTimes M )
{
    // Not solo then were obviously a team mode
    return !Class'BTServer_SoloMode'.static.DetectMode( M );
}

static function bool IsRegular( string mapName )
{
    return !class'BTServer_SoloMode'.static.IsSolo( mapName )
        && !class'BTServer_GroupMode'.static.IsGroup( mapName )
        && (Left( mapName, 2 ) ~= "AS" || Left( mapName, 3 ) ~= default.ModePrefix);
}

protected function InitializeMode()
{
    local int mapIndex;
    local BTClient_LevelReplication myLevel;

    super.InitializeMode();
    bRegularMap = true;

    myLevel = Spawn( class'BTClient_LevelReplication', none );
    MRI.AddLevelReplication( myLevel );

    mapIndex = UsedSlot;
    myLevel.MapIndex = mapIndex;
    RefreshLevelTopRecords(myLevel);
    MRI.MapLevel = MRI.BaseLevel;
    for( myLevel = MRI.BaseLevel; myLevel != none; myLevel = myLevel.NextLevel )
    {
        myLevel.InitializeLevel( MRI );
    }
}

function ModeModifyPlayer( Pawn other, Controller c, BTClient_ClientReplication CRI )
{
    super.ModeModifyPlayer( other, c, CRI );

    if (GhostManager != none) {
        GhostManager.Saver.RecordPlayer( PlayerController(c) );
    }
}

function PlayerCompletedMap( PlayerController player, int playerIndex, float playSeconds )
{
    super.PlayerCompletedMap( player, playerIndex, playSeconds );

    // Completed a regular map.
    PDatManager.ProgressAchievementByID( playerIndex, 'mode_2' );
    // Has 10 or more regular records.
    if( PDat.FindAchievementStatusByID( playerIndex, 'records_4' ) == -1 && CountRecordsNum( regularNum, playerIndex ) >= 10 )
    {
        // Regular gamer.
        PDatManager.ProgressAchievementByID( playerIndex, 'records_4' );
    }
}

function PlayerCompletedMapForPlayerIndex(int playerIndex, float playSeconds)
{
    super.PlayerCompletedMapForPlayerIndex(playerIndex, playSeconds);

    PDatManager.ProgressAchievementByID(playerIndex, 'mode_2');
    if (PDat.FindAchievementStatusByID(playerIndex, 'records_4') == -1
        && CountRecordsNum(regularNum, playerIndex) >= 10) {
        PDatManager.ProgressAchievementByID(playerIndex, 'records_4');
    }
}

defaultproperties
{
    ModeName="Regular"
    ModePrefix="RTR"
    ConfigClass=class'BTServer_RegularModeConfig'

    ExperienceBonus=25

    // 60 Seconds
    MinRecordTime=60.00
    // Obsolete
    MaxRecordTIme=0.00
}
