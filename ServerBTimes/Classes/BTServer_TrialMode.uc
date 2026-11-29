//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTServer_TrialMode extends BTServer_Mode;

#exec obj load file="AnnouncerSexy.uax"

var() float MinRecordTime;
var() float MaxRecordTime;
var() float PointsPenalty;

protected function InitializeMode()
{
    super.InitializeMode();

    UsedSlot = RDat.FindRecord( CurrentMapName );
    if( UsedSlot == -1 )
    {
        UsedSlot = RDat.CreateRecord( CurrentMapName, RDat.MakeCompactDate( Level ) );
    }

    FullLog( "Found map index:"$UsedSlot$" for "$CurrentMapName );
    RDat.Rec[UsedSlot].bMapIsActive = true;
    RDat.Rec[UsedSlot].LastPlayedDate = RDat.MakeCompactDate( Level );
    MRI.OnRequestLevelMenu = InternalOnRequestLevelMenu;
}

protected function bool CanEnterTrialLevel(BTClient_LevelReplication levelRep)
{
    return false;
}

private function InternalOnRequestLevelMenu(BTClient_ClientReplication CRI, int requestId)
{
    local BTClient_LevelReplication levelRep;
    local BTClient_ClientReplication.sLevelMenuEntry entry, previous;
    local int mapIndex, recordIndex, rowIndex;

    for (levelRep = MRI.BaseLevel; levelRep != none; levelRep = levelRep.NextLevel) {
        mapIndex = levelRep.MapIndex;
        if (mapIndex < 0 || mapIndex >= RDat.Rec.Length) {
            continue;
        }

        entry.MapIndex = mapIndex;
        entry.RecordName = RDat.Rec[mapIndex].TMN;
        entry.Title = Level.Game.StripColor(levelRep.GetLevelName());
        if (entry.Title == "" || entry.Title ~= "untitled") {
            entry.Title = entry.RecordName;
        }
        entry.bCanEnter = CanEnterTrialLevel(levelRep);
        entry.bCanResumeCheckpoint = CheckPointHandler != none && CheckPointHandler.HasSavedCheckpoint(CRI, levelRep);
        entry.bLocked = IsTrialLevelLocked(levelRep, CRI.PlayerId, entry.Prerequisite);
        recordIndex = RDat.FindRecordSlot(mapIndex, CRI.PlayerId);
        entry.bHasPersonalGhost = class'BTTrialBriefing'.static.HasPersonalGhost(Outer, mapIndex, recordIndex);
        entry.PersonalRank = recordIndex + 1;
        entry.PersonalTime = 0;
        if (recordIndex >= 0) {
            entry.PersonalTime = RDat.Rec[mapIndex].PSRL[recordIndex].SRT;
        }

        // Level actors already replicate the public record count, time, and holders.
        if (rowIndex < CRI.SentLevelMenuEntries.Length) {
            previous = CRI.SentLevelMenuEntries[rowIndex];
        }
        if (rowIndex >= CRI.SentLevelMenuEntries.Length || previous.MapIndex != entry.MapIndex
            || previous.RecordName != entry.RecordName || previous.Title != entry.Title
            || previous.bCanEnter != entry.bCanEnter || previous.bLocked != entry.bLocked
            || previous.bCanResumeCheckpoint != entry.bCanResumeCheckpoint || previous.bHasPersonalGhost != entry.bHasPersonalGhost
            || previous.Prerequisite != entry.Prerequisite || previous.PersonalRank != entry.PersonalRank
            || previous.PersonalTime != entry.PersonalTime) {
            CRI.SentLevelMenuEntries[rowIndex] = entry;
            CRI.ClientReceiveLevelMenuEntry(requestId, entry);
        }
        ++rowIndex;
    }
}

function ModeMatchStarting()
{
    local array<string> playerGuids;

    super.ModeMatchStarting();

    if( bSpawnGhost && GhostManager == none )
    {
        FullLog( "Loading Ghost Playback data" );
        GhostManager = Spawn( class'BTGhostManager', Outer );
        if (MRI.MapLevel != none) {
            RDatManager.GetTopPlayerGuids(MRI.MapLevel.MapIndex, playerGuids);
            GhostManager.SpawnGhosts(MRI.MapLevel, playerGuids);
        }
    }
}

function ModeReset()
{
    super.ModeReset();
    RecordByTeam = RT_None;
}

function bool ModeValidatePlayerStart( Controller player, PlayerStart start )
{
    local int i, j;
    local string newPawn;
    local byte teamIndex;

    if( player.PlayerReplicationInfo.Team != none )
    {
        teamIndex = player.PlayerReplicationInfo.Team.TeamIndex;
    }
    else
    {
        teamIndex = 255;
    }
    if( ASGameInfo(Level.Game) != none )
    {
        if( !start.bEnabled )
        {
            return false;
        }

        j = ASGameInfo(Level.Game).SpawnManagers.Length;
        for( i = 0; i < j; ++ i )
        {
            if( ASGameInfo(Level.Game).SpawnManagers[i] == none )
                continue;

            if( ASGameInfo(Level.Game).SpawnManagers[i].ApprovePlayerStart( start, teamIndex, player ) )
            {
                newPawn = ASGameInfo(Level.Game).SpawnManagers[i].PawnClassOverride( player, start, teamIndex );
                if( newPawn != "" )
                    ASPlayerReplicationInfo(player.PlayerReplicationInfo).PawnOverrideClass = newPawn;

                return true;
            }
        }
        return j == 0;
    }
    else
    {
        if( start.TeamNumber == teamIndex )
        {
            return true;
        }
    }
    return false;
}

function ModeModifyPlayer( Pawn other, Controller c, BTClient_ClientReplication CRI )
{
    super.ModeModifyPlayer( other, c, CRI );

    other.SetCollision(CheckPointHandler == none || !CheckPointHandler.IsCheckpointPractice(c), false, false);
    if (CheckPointHandler != none) {
        if (CheckPointHandler.ApplyCheckpointSpawn(other, CRI) || CheckPointHandler.IsRestoringCheckpoint(c)) {
            return;
        }
        CheckPointHandler.ClearStaleStart(c, other.LastStartSpot);
        CheckPointHandler.RefreshCheckpointAvailability(CRI, other);
    }

    if (bKeyMap && ASPlayerReplicationInfo(other.PlayerReplicationInfo) != none
        && BTServer_CheckPointNavigation(other.LastStartSpot) == none) {
        ASPlayerReplicationInfo(other.PlayerReplicationInfo).DisabledObjectivesCount = 0;
        ASPlayerReplicationInfo(other.PlayerReplicationInfo).DisabledFinalObjective = 0;
    }
}

function PlayerMadeRecord( PlayerController player, int rankSlot, int rankUps )
{
    super.PlayerMadeRecord( player, rankSlot, rankUps );
    PerformItemDrop( player, float(rankUps) );
}

function PlayerCompletedObjective( PlayerController player, BTClient_ClientReplication LRI, float score )
{
    super.PlayerCompletedObjective( player, LRI, score );
    // FullLog( "Objective accomplished" );
    if( Level.TimeSeconds - LRI.LastDropChanceTime >= DropChanceCooldown )
    {
        // FullLog( "Performing drop chance" );
        PerformItemDrop( player, score/10 );
        LRI.LastDropChanceTime = Level.TimeSeconds;
    }
}

function ProcessPlayerRecord( PlayerController player, BTClient_ClientReplication CRI, BTClient_LevelReplication myLevel, float playTime )
{
    super.ProcessPlayerRecord( player, CRI, myLevel, playTime );

    NotifyNewRecord( CRI.myPlayerSlot, myLevel.MapIndex, playTime );
}

function PerformItemDrop( PlayerController player, float bonus )
{
    local int itemIndex;
    local float chance, resalcePrice;
    local string itemName;
    local BTClient_ClientReplication LRI;
    local string s;

    LRI = GetRep( player );
    if( LRI == none )
    {
        return;
    }

    itemIndex = Store.GetRandomItem();
    if( itemIndex == -1 )
    {
        return;
    }
    chance = GetItemDropChance( LRI, itemIndex, bonus );
    if( chance >= FRand()*100 )
    {
        itemName = Store.Items[itemIndex].Name;
        if( PDat.HasItem( LRI.myPlayerSlot, Store.Items[itemIndex].ID ) )
        {
            resalcePrice = Store.GetResalePrice( itemIndex );
            PDat.GiveCurrencyPoints( Outer, LRI.myPlayerSlot, resalcePrice );
            SendSucceedMessage( player, "You found" @ resalcePrice @ "LC" );
            s = "%PLAYER% found" @ resalcePrice @ "LC";
        }
        else
        {
            PDatManager.GiveItem( LRI, Store.Items[itemIndex].ID );
            SendSucceedMessage( player, "You found an item" @ Store.Items[itemIndex].Name$"!" );
            s = "%PLAYER% has found an item" @ itemName$"!";
        }
        BroadcastLocalMessage( player, class'BTClient_RewardLocalMessage', s );
        BroadcastSound( Sound'AnnouncerSEXY.GodLike', SLOT_Misc );
    }
}

function float GetItemDropChance( BTClient_ClientReplication LRI, int itemIndex, float bonus )
{
    local float dropChance;

    dropChance = DropChanceBonus + Store.GetItemDropChance( itemIndex );
    if( LRI.bIsPremiumMember )
    {
        dropChance += 0.05;
    }
    if( PDat.HasItem( LRI.myPlayerSlot, "drop_bonus_1" ) )
    {
        dropChance += 0.05;
    }
    return dropChance;
}

function bool ChatCommandExecuted(PlayerController sender, string command, string value)
{
    switch (command) {
        case "cp":
        case "setcp":
        case "nocp":
            if (CheckPointHandler != none) {
                return CheckPointHandler.HandleChatCommand(sender, command, value);
            }
            break;
    }

    return super.ChatCommandExecuted(sender, command, value);
}

defaultproperties
{
    ConfigClass=class'BTServer_TrialModeConfig'
    PointsPenalty=0.25
}
