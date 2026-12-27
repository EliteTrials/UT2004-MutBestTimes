//=============================================================================
// Copyright 2005-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGhostManager extends Info
    dependson(BTGhostSaver);

const GHOST_OBJECT_NAME = "BTGhost";

var() const int MaxGhosts;
var() const string GhostTag;
var() const string GhostDataPackagePrefix;
var() const class<BTGhostData> GhostDataClass;
var() const class<BTGhostPlayback> GhostPlaybackClass;

// Active playback is independent of locally retained packages.
var array<BTGhostPlayback> Ghosts, CustomGhosts;
var BTGhostSaver Saver;
var private transient bool bQuickStartPrepared;

var private MutBestTimes BT;

struct PendingPlayback
{
    var string MapName, Guid;
    var int Stamp, Millis, Attempts;
};
var private array<PendingPlayback> PendingGhosts;

event PreBeginPlay()
{
    assert Owner != none;

    BT = MutBestTimes(Owner);
    Saver = Spawn( class'BTGhostSaver', Owner );
    Saver.Manager = self;
}

private function string GetPackageNameFor(string mapName, optional string playerGuid)
{
    return PackageFor(mapName, playerGuid, BT.bUseCompactGhostFormat) $ BT.DatabaseSuffix;
}

static final function string PackageFor(string mapName, string playerGuid, bool compact)
{
    local string packagePrefix;

    packagePrefix = default.GhostDataPackagePrefix;
    if (compact) {
        packagePrefix = "BT_";
        playerGuid = Left(playerGuid, 6);
    }

    return Eval(playerGuid != "", packagePrefix $ mapName $ "_" $ playerGuid, packagePrefix $ mapName);
}

// A loaded UT package can remain locked and cached for the entire match.
// Give each archived run an immutable package name independent of local saves.
static final function string DownloadPackage(string history, string guid)
{
    return "BT_Run_" $ history $ "_" $ Locs(guid);
}

private function string FormatGhostName(string playerName)
{
    return playerName $ GhostTag;
}

private function BTGhostData LoadOrMigrateGhostData(
    string mapName,
    string playerGuid,
    int playerId,
    int mapId,
    string history,
    bool bForSave,
    optional out int knownGhostRank,
    optional out string rejectedPackage)
{
    local string packageName, legacyPackageName;
    local BTGhostData ghostData, legacyGhostData;
    local int recordIndex;
    local bool bNeedsSave, bDynamic;

    knownGhostRank = 0;
    if (history != "")
        packageName = DownloadPackage(history, playerGuid);
    else
        packageName = GetPackageNameFor(mapName, playerGuid);
    ghostData = Level.Game.LoadDataObject(GhostDataClass, GHOST_OBJECT_NAME, packageName);
    // Native downloads arrive after GameInfo builds its saved-game manifest.
    // Read through the package loader without rewriting the downloaded file.
    if (ghostData == none && !bForSave) {
        ghostData = BTGhostData(DynamicLoadObject(packageName $ "." $ GHOST_OBJECT_NAME, GhostDataClass, true));
        bDynamic = ghostData != none;
        if (bDynamic && (!(ghostData.PLID ~= playerGuid) || !(ghostData.MapName ~= mapName)))
            return none;
    }
    // Distinguish an unsupported recording from a missing one before any migration or creation.
    if ((ghostData != none && !ghostData.IsCompatible())
        || (ghostData == none && bForSave && class'BTDataManagerBase'.static.PackageExists(Level.Game, packageName))) {
        rejectedPackage = packageName;
        Warn("Preserving incompatible ghost package" @ packageName);
        return none;
    }
    if (history != "" && (ghostData == none || !(ghostData.PLID ~= playerGuid) || !(ghostData.MapName ~= mapName)))
        return none;
    if (ghostData != none) {
        if (ghostData.PLID == "" || ghostData.PLID ~= playerGuid) {
            // Numeric IDs are local to the originating server. Only rely on them
            // for legacy recordings without a stable player or map identity.
            if ((ghostData.PLID == "" && ghostData.PlayerId > 0 && ghostData.PlayerId != playerId)
                || (ghostData.MapName == "" && ghostData.MapId > 0 && ghostData.MapId != mapId)
                || (ghostData.MapName != "" && !(ghostData.MapName ~= mapName))) {
                Warn("Ghost identity mismatch in" @ packageName);
                return none;
            }
            if (!bForSave && ghostData.PlayerRecordTime <= 0.0)
                return none;
            bNeedsSave = ghostData.UpgradeData();
            if (ghostData.PLID != playerGuid || ghostData.GhostId == "" || ghostData.GhostId ~= playerGuid
                || ghostData.PlayerId != playerId || ghostData.MapId != mapId || ghostData.MapName != mapName) {
                bNeedsSave = true;
            }
            ghostData.PLID = playerGuid;
            if (ghostData.GhostId == "" || ghostData.GhostId ~= playerGuid) {
                ghostData.GhostId = class'BTGhostData'.static.MakeCurrentGhostId(mapName, playerGuid);
            }
            ghostData.PlayerId = playerId;
            ghostData.MapId = mapId;
            ghostData.MapName = mapName;
            if (!bForSave && mapId > 0 && playerId > 0
                && (ghostData.RecordId <= 0 || ghostData.PlayerRecordTime <= 0.0 || ghostData.RecordDate == 0)) {
                recordIndex = BT.RDat.FindRecordSlot(mapId - 1, playerId);
                knownGhostRank = recordIndex + 1;
                if (recordIndex < 0) {
                    knownGhostRank = -1;
                }
                if (SetGhostRecordMetadata(ghostData, mapId - 1, recordIndex)) {
                    bNeedsSave = true;
                }
            }
            if (bNeedsSave && !bForSave && history == "" && !bDynamic && !Level.Game.SavePackage(packageName)) {
                Warn("Could not persist updated ghost metadata in" @ packageName);
            }
            return ghostData;
        }

        Warn("Compact ghost package ID collision in" @ packageName @ "for" @ playerGuid);
        return none;
    }

    if (!BT.bUseCompactGhostFormat) {
        return none;
    }

    legacyPackageName = GhostDataPackagePrefix $ mapName $ "_" $ playerGuid $ BT.DatabaseSuffix;
    legacyGhostData = Level.Game.LoadDataObject(GhostDataClass, GHOST_OBJECT_NAME, legacyPackageName);
    if (legacyGhostData == none || !legacyGhostData.IsCompatible() || (!bForSave && legacyGhostData.PlayerRecordTime <= 0.0)
        || (legacyGhostData.MapName != "" && !(legacyGhostData.MapName ~= mapName))
        || (legacyGhostData.PLID != "" && !(legacyGhostData.PLID == playerGuid))) {
        return none;
    }

    ghostData = Level.Game.CreateDataObject(GhostDataClass, GHOST_OBJECT_NAME, packageName);
    if (ghostData == none || (ghostData.PLID != "" && !(ghostData.PLID == playerGuid))) {
        Warn("Unable to migrate ghost data because compact package ID is already in use:" @ packageName);
        return none;
    }

    ghostData.CopyRecordingFrom(legacyGhostData);
    ghostData.PlayerRecordTime = legacyGhostData.PlayerRecordTime;
    ghostData.RecordId = legacyGhostData.RecordId;
    ghostData.RecordDate = legacyGhostData.RecordDate;
    ghostData.PLID = playerGuid;
    ghostData.GhostId = legacyGhostData.GhostId;
    if (ghostData.GhostId == "" || ghostData.GhostId ~= playerGuid) {
        ghostData.GhostId = class'BTGhostData'.static.MakeCurrentGhostId(mapName, playerGuid);
    }
    ghostData.PlayerId = playerId;
    ghostData.MapId = mapId;
    ghostData.MapName = mapName;
    ghostData.UpgradeData();
    if (!bForSave && mapId > 0 && playerId > 0
        && (ghostData.RecordId <= 0 || ghostData.PlayerRecordTime <= 0.0 || ghostData.RecordDate == 0)) {
        recordIndex = BT.RDat.FindRecordSlot(mapId - 1, playerId);
        knownGhostRank = recordIndex + 1;
        if (recordIndex < 0) {
            knownGhostRank = -1;
        }
        SetGhostRecordMetadata(ghostData, mapId - 1, recordIndex);
    }
    Level.Game.SavePackage(packageName);

    BT.FullLog("Migrated ghost package" @ legacyPackageName @ "to" @ packageName);
    return ghostData;
}

private function bool SetGhostRecordMetadata(BTGhostData ghostData, int mapIndex, int recordIndex)
{
    local bool bChanged;

    if (ghostData == none || mapIndex < 0 || mapIndex >= BT.RDat.Rec.Length
        || recordIndex < 0 || recordIndex >= BT.RDat.Rec[mapIndex].PSRL.Length) {
        return false;
    }

    if (ghostData.RecordId <= 0) {
        ghostData.RecordId = recordIndex + 1;
        bChanged = true;
    }
    if (ghostData.PlayerRecordTime <= 0.0) {
        ghostData.PlayerRecordTime = BT.RDat.Rec[mapIndex].PSRL[recordIndex].SRT;
        bChanged = true;
    }
    if (ghostData.RecordDate == 0 && BT.RDat.Rec[mapIndex].PSRL[recordIndex].RecordedAt != 0) {
        ghostData.RecordDate = BT.RDat.Rec[mapIndex].PSRL[recordIndex].RecordedAt;
        bChanged = true;
    }

    return bChanged;
}

// Remove obsolete ghosts from the loaded ghost packages.
final function SqueezeGhosts( optional bool byRank )
{
    local int i, ghostRank;

    for( i = 0; i < Ghosts.Length; ++ i )
    {
        // Only erase low ranked ghosts!
        if( byRank )
        {
            ghostRank = GetGhostRank( Ghosts[i] );
            if( ghostRank != 0 && ghostRank <= MaxGhosts )
            {
                continue;
            }
        }

        BT.FullLog( "Removed old ghost data from map" @ Ghosts[i].GhostMapName @ "belonging to" @ Ghosts[i].GhostData.PLID );
        Ghosts[i].Destroy();
        Ghosts.Remove( i --, 1 ); // This ghost's data will be deleted on the next saving event.
    }
}

// 0 = no rank
private function int GetGhostRank( BTGhostPlayback playback )
{
    local int ghostRank, mapIndex;

    mapIndex = playback.GhostMapIndex;
    if (mapIndex < 0 || mapIndex >= BT.RDat.Rec.Length
        || !(BT.RDat.Rec[mapIndex].TMN ~= playback.GhostMapName)) {
        mapIndex = BT.RDat.FindRecord(playback.GhostMapName);
    }
    if (mapIndex == -1) // To delete or keep for nostalgie?
        return 0;

    ghostRank = BT.RDat.GetPlayerRank( mapIndex, playback.GhostPlayerId );
    return ghostRank;
}

private function ConvertGhosts( BTClient_LevelReplication myLevel, string packageName )
{
    local Object data;
    local BTGhostData ghostData, newGhostData;
    local string mapName, newPackageName;
    local int playerIndex, recordIndex, knownGhostRank;
    local bool isDirty;

    mapName = BT.RDat.Rec[myLevel.MapIndex].TMN;

    // Dirty hack to prevent the engine from crashing in case the package is nonexistent!
    Level.Game.CreateDataObject( class'Object', "ConvertGhosts", packageName );
    foreach Level.Game.AllDataObjects( GhostDataClass, data, packageName )
    {
        ghostData = BTGhostData(data);
        if (ghostData == none || !ghostData.IsCompatible() || ghostData.GetMoveCount() == 0 || ghostData.PLID == "")
            continue;

        playerIndex = BT.PDat.FindPlayerByID(ghostData.PLID);
        if ((ghostData.MapName != "" && !(ghostData.MapName ~= mapName))
            || !MatchesRun(ghostData, myLevel.MapIndex, playerIndex + 1))
            continue;

        newPackageName = GetPackageNameFor( mapName, ghostData.PLID );
        if (Level.Game.LoadDataObject(GhostDataClass, GHOST_OBJECT_NAME, newPackageName) != none)
            continue;
        newGhostData = Level.Game.CreateDataObject( class'BTGhostData', GHOST_OBJECT_NAME, newPackageName );
        newGhostData.CopyRecordingFrom(ghostData);
        newGhostData.PlayerRecordTime = ghostData.PlayerRecordTime;
        newGhostData.RecordId = ghostData.RecordId;
        newGhostData.RecordDate = ghostData.RecordDate;
        newGhostData.PLID = ghostData.PLID;
        newGhostData.GhostId = ghostData.GhostId;
        if (newGhostData.GhostId == "" || newGhostData.GhostId ~= newGhostData.PLID) {
            newGhostData.GhostId = class'BTGhostData'.static.MakeCurrentGhostId(mapName, newGhostData.PLID);
        }
        newGhostData.MapId = myLevel.MapIndex + 1;
        newGhostData.MapName = mapName;
        newGhostData.UpgradeData();

        newGhostData.PlayerId = playerIndex + 1;
        recordIndex = BT.RDat.FindRecordSlot(myLevel.MapIndex, playerIndex+1);
        knownGhostRank = recordIndex + 1;
        SetGhostRecordMetadata(newGhostData, myLevel.MapIndex, recordIndex);
        if (Level.Game.SavePackage(newPackageName)) {
            BT.RDat.Rec[myLevel.MapIndex].PSRL[recordIndex].Flags = BT.RDat.Rec[myLevel.MapIndex].PSRL[recordIndex].Flags | 0x08;
            isDirty = true;
            AddGhost(CreateGhostPlayback(newGhostData, mapName, myLevel.MapIndex, false, false, knownGhostRank));
        }
    }

    if (isDirty) {
        // The source may also contain historical runs skipped above.
        BT.SaveRecords();
    }
}

/**
 *  Loads and spawns all ghosts for the specified map.
 *  Can load multiple map instances.
 */
final function SpawnGhosts(BTClient_LevelReplication myLevel, array<string> playerGuids)
{
    local int i, knownGhostRank;
    local BTGhostData ghostData;
    local string mapName;
    local string ghostPackageName, legacyPackageName;
    local bool bFoundGhostPackage;
    local Manifest manifest;

    mapName = BT.RDat.Rec[myLevel.MapIndex].TMN;
    if (MapHasGhosts(mapName)) {
        // Don't spawn the ghosts multiple times.
        return;
    }

    // Lookup a manifest of old ghost files for conversion.
    manifest = Level.Game.GetSavedGames();
    if (manifest != none) {
        ghostPackageName = GetPackageNameFor( mapName );
        for (i = 0; i < manifest.ManifestEntries.Length; ++ i) {
            if (manifest.ManifestEntries[i] ~= ghostPackageName) {
                ConvertGhosts(myLevel, ghostPackageName);
                bFoundGhostPackage = true;
                break;
            }
        }

        if (!bFoundGhostPackage && BT != none && BT.bUseCompactGhostFormat) {
            legacyPackageName = GhostDataPackagePrefix $ mapName $ BT.DatabaseSuffix;
            for (i = 0; i < manifest.ManifestEntries.Length; ++ i) {
                if (manifest.ManifestEntries[i] ~= legacyPackageName) {
                    ConvertGhosts(myLevel, legacyPackageName);
                    break;
                }
            }
        }
    }

    if (MapHasGhosts(mapName)) {
        return;
    }

    for (i = 0; i < playerGuids.Length; ++i) {
        ghostData = GetGhostData(mapName, playerGuids[i], false, 0, myLevel.MapIndex + 1,, knownGhostRank);
        if (ghostData == none) {
            BT.FullLog("Unable to load ghost data for" @ mapName @ playerGuids[i]);
            continue;
        }

        AddGhost(CreateGhostPlayback(ghostData, mapName, myLevel.MapIndex, true, false, knownGhostRank));
    }
}

private function bool ShouldPlay(int board, int slot)
{
    return slot >= 0 && slot < MaxGhosts && !Level.bLevelChange
        && ((BT.MRI.MapLevel != none && BT.MRI.MapLevel.MapIndex == board) || HasLevelOccupants(board));
}

// The file can become visible to the package loader a few ticks after the native transfer.
final function OnGhostRestored(int board, int slot)
{
    local PendingPlayback item;
    local int i;

    if (!ShouldPlay(board, slot))
        return;
    item.MapName = BT.RDat.Rec[board].TMN;
    item.Guid = BT.PDat.Player[BT.RDat.Rec[board].PSRL[slot].PLs - 1].PLID;
    item.Stamp = BT.RDat.Rec[board].PSRL[slot].RecordedAt;
    item.Millis = Round(BT.RDat.Rec[board].PSRL[slot].SRT * 1000.0);
    for (i = 0; i < PendingGhosts.Length; ++i) {
        if (PendingGhosts[i].MapName ~= item.MapName && PendingGhosts[i].Guid ~= item.Guid) {
            PendingGhosts[i] = item;
            return;
        }
    }
    PendingGhosts[PendingGhosts.Length] = item;
    if (PendingGhosts.Length == 1)
        SetTimer(0.25, true);
}

event Timer()
{
    local int i;

    for (i = PendingGhosts.Length - 1; i >= 0; --i) {
        if (TryPlayRestored(PendingGhosts[i]) || ++PendingGhosts[i].Attempts >= 20)
            PendingGhosts.Remove(i, 1);
    }
    if (PendingGhosts.Length == 0)
        SetTimer(0, false);
}

// Re-resolve mutable indices. A replacement or deletion cancels a pending start.
private function bool TryPlayRestored(PendingPlayback item)
{
    local int i, board, slot, playerId;
    local BTGhostData data;

    board = BT.RDat.FindRecord(item.MapName);
    playerId = BT.FindPlayerId(item.Guid);
    if (board < 0 || playerId <= 0)
        return true;
    slot = BT.RDat.FindRecordSlot(board, playerId);
    if (!ShouldPlay(board, slot) || BT.RDat.Rec[board].PSRL[slot].RecordedAt != item.Stamp
        || Round(BT.RDat.Rec[board].PSRL[slot].SRT * 1000.0) != item.Millis)
        return true;
    for (i = 0; i < Ghosts.Length; ++i) {
        if (Ghosts[i] != none && Ghosts[i].GhostMapName ~= item.MapName && Ghosts[i].GhostPlayerId == playerId)
            return true;
    }
    data = GetGhostData(item.MapName, item.Guid, false, playerId, board + 1);
    if (data == none)
        return false;
    if (data.GetMoveCount() > 0 && data.UsedGhostFPS > 0) {
        SqueezeGhosts(true);
        AddGhost(CreateGhostPlayback(data, item.MapName, board, true, false, slot + 1));
    }
    return true;
}

private function bool HasLevelOccupants(int mapIndex, optional Controller leaving)
{
    local Controller other;
    local BTClient_ClientReplication client;

    for (other = Level.ControllerList; other != none; other = other.NextController) {
        if (other == leaving || other.bDeleteMe || PlayerController(other) == none) {
            continue;
        }

        client = class'BTClient_ClientReplication'.static.GetCRI(other.PlayerReplicationInfo);
        if (client != none && client.PlayingLevel != none && client.PlayingLevel.MapIndex == mapIndex) {
            return true;
        }
    }

    return false;
}

final function RemoveEmptyLevelGhosts(BTClient_LevelReplication previousLevel, Controller leaving)
{
    local int i, mapIndex;
    local string mapName;

    if (BT.MRI.MapLevel != none || previousLevel == none) {
        return;
    }

    mapIndex = previousLevel.MapIndex;
    if (HasLevelOccupants(mapIndex, leaving)) {
        return;
    }

    mapName = BT.RDat.Rec[mapIndex].TMN;
    for (i = Ghosts.Length - 1; i >= 0; --i) {
        if (Ghosts[i] == none) {
            Ghosts.Remove(i, 1);
        } else if (Ghosts[i].GhostMapName ~= mapName) {
            Ghosts[i].Destroy();
            Ghosts.Remove(i, 1);
        }
    }
}

private function bool MapHasGhosts( string mapName )
{
    local int i;

    for (i = 0; i < Ghosts.Length; ++ i) {
        if (Ghosts[i].GhostMapName == mapName) {
            return true;
        }
    }

    return false;
}

private function AddGhost( BTGhostPlayback playback )
{
    if (playback != none)
        Ghosts[Ghosts.Length] = playback;
}

final function PrepareForQuickStart()
{
    local int i;

    bQuickStartPrepared = true;
    for (i = CustomGhosts.Length - 1; i >= 0; --i) {
        if (CustomGhosts[i] == none || CustomGhosts[i].bDeleteMe) {
            continue;
        }

        RestoreWatchView(CustomGhosts[i]);
        CustomGhosts[i].Destroy();
    }
    CustomGhosts.Length = 0;

    for (i = 0; i < Ghosts.Length; ++i) {
        if (Ghosts[i] != none && !Ghosts[i].bDeleteMe) {
            Ghosts[i].ClearControllerForQuickStart();
        }
    }
}

final function RestartAfterQuickStart()
{
    local int i;

    bQuickStartPrepared = false;
    for (i = 0; i < Ghosts.Length; ++i) {
        if (Ghosts[i] != none && !Ghosts[i].bDeleteMe) {
            Ghosts[i].RestartPlay();
        }
    }
}

// knownGhostRank: 0 means lookup; -1 means lookup completed with no record.
private function BTGhostPlayback CreateGhostPlayback(
    BTGhostData data,
    string mapName,
    int mapIndex,
    optional bool instantPlay,
    optional bool isCustom,
    optional int knownGhostRank)
{
    local int playerId;
    local int ghostRank;
    local BTGhostPlayback playback;
    local float elapsed;

    playerId = data.PlayerId;
    if (playerId == 0) {
        playerId = BT.FindPlayerId(data.PLID);
    }

    if (!MatchesRun(data, mapIndex, playerId))
        return none;
    Clock(elapsed);
    playback = Spawn( GhostPlaybackClass, Owner );
    UnClock(elapsed);
    BT.ReportSlowWork("ghost playback spawn", elapsed);
    if (playback == none) {
        return none;
    }

    playback.GhostPackageName = string(data.Outer.Name);
    playback.GhostMapName = mapName;
    playback.GhostMapIndex = mapIndex;
    playback.GhostData = data;
    playback.GhostPlayerId = playerId;
    if( playback.GhostPlayerId != -1 )
    {
        playback.GhostName = FormatGhostName(BT.PDat.Player[playerId-1].PLName) @ "in" @ mapName;
        playback.GhostChar = BT.PDat.Player[playerId-1].PLChar;
    }
    else
    {
        playback.GhostName = FormatGhostName("Unknown");
    }

    if( isCustom )
    {
        return playback;
    }

    BT.FullLog("Loaded ghost" @ playback.GhostData.PLID @ "for" @ mapName @ "with" @ data.GetMoveCount() @ "frames");
    ghostRank = knownGhostRank;
    if (ghostRank == 0) {
        ghostRank = GetGhostRank(playback);
    }
    if( ghostRank == 1 )
    {
        playback.InstallMarkers( instantPlay/**replace old*/ );
    }

    playback.OnGhostEndPlay = InternalOnGhostEndPlay;
    if( instantPlay )
    {
        playback.StartPlay();
    }

    return playback;
}

static final function bool MatchesRecording(float seconds, int recorded, float best, int stamp, bool remote)
{
    local int difference;

    if (seconds <= 0 || best <= 0)
        return false;
    difference = Round(seconds * 1000.0) - Round(best * 1000.0);
    if (stamp == 0 || recorded == 0)
        return difference == 0;
    // Legacy remote submissions rounded to hundredths. Require the exact date.
    return recorded == stamp && (difference == 0 || (remote && Abs(difference) <= 5));
}

private function bool MatchesRun(BTGhostData data, int mapIndex, int playerId)
{
    local int slot;

    if (data == none || mapIndex < 0 || mapIndex >= BT.RDat.Rec.Length
        || playerId <= 0 || playerId > BT.PDat.Player.Length
        || !(BT.PDat.Player[playerId - 1].PLID ~= data.PLID))
        return false;
    slot = BT.RDat.FindRecordSlot(mapIndex, playerId);
    if (slot < 0)
        return false;
    return MatchesRecording(data.PlayerRecordTime, data.RecordDate, BT.RDat.Rec[mapIndex].PSRL[slot].SRT,
        BT.RDat.Rec[mapIndex].PSRL[slot].RecordedAt, BT.RDat.Rec[mapIndex].PSRL[slot].ForeignServerId != 0);
}

final function BTGhostData GetGhostData(
    string mapName,
    string playerGuid,
    optional bool bNew,
    optional int playerId,
    optional int mapId,
    optional out int resolvedPlayerId,
    optional out int knownGhostRank)
{
    local int i, loadedGhostRank, slot;
    local string rejectedPackage;
    local string history;
    local BTGhostData ghostData;
    local BTGhostPlayback playback;
    local string ghostPackageName;
    local float elapsed;

    if (playerId == 0) {
        playerId = BT.FindPlayerId(playerGuid);
    }
    if (mapId == 0) {
        mapId = BT.RDat.FindRecord(mapName) + 1;
    }
    resolvedPlayerId = playerId;
    if (!bNew) {
        if (mapId <= 0 || mapId > BT.RDat.Rec.Length || playerId <= 0)
            return none;
        slot = BT.RDat.FindRecordSlot(mapId - 1, playerId);
        if (slot < 0)
            return none;
        history = BT.RDat.Rec[mapId - 1].PSRL[slot].GhostHistory;
    }
    knownGhostRank = 0;
    if (history != "")
        ghostPackageName = DownloadPackage(history, playerGuid);
    else
        ghostPackageName = GetPackageNameFor(mapName, playerGuid);
    for (i = 0; i < Ghosts.Length + CustomGhosts.Length; ++i) {
        if (i < Ghosts.Length) {
            playback = Ghosts[i];
        } else {
            playback = CustomGhosts[i - Ghosts.Length];
        }
        if (playback != none && playback.GhostPackageName ~= ghostPackageName
            && playback.GhostData != none && playback.GhostData.PLID == playerGuid) {
            if (!bNew && !MatchesRun(playback.GhostData, mapId - 1, playerId))
                return none;
            resolvedPlayerId = playback.GhostData.PlayerId;
            return playback.GhostData;
        }
    }

    Clock(elapsed);
    ghostData = LoadOrMigrateGhostData(mapName, playerGuid, playerId, mapId, history, bNew, loadedGhostRank, rejectedPackage);
    UnClock(elapsed);
    BT.ReportSlowWork("ghost data loading", elapsed);
    if (rejectedPackage != "" || (!bNew && !MatchesRun(ghostData, mapId - 1, playerId)))
        return none;
    knownGhostRank = loadedGhostRank;
    if (bNew) {
        if (ghostData == none) {
            return CreateGhostData(mapName, playerGuid, playerId, mapId);
        } else {
            ghostData.bIsDirty = true;
        }
    }

    return ghostData;
}

/** Returns a player's record when its ghost is already active, including on another objective level. */
final function int FindActiveGhostRecord(string playerGuid, int requestedRank, out int mapIndex)
{
    local int i, playerId, recordIndex;
    local BTGhostPlayback playback;

    mapIndex = -1;
    playerId = BT.FindPlayerId(playerGuid);
    if (playerId <= 0) {
        return -1;
    }

    for (i = 0; i < Ghosts.Length + CustomGhosts.Length; ++i) {
        if (i < Ghosts.Length) {
            playback = Ghosts[i];
        } else {
            playback = CustomGhosts[i - Ghosts.Length];
        }
        if (playback == none || playback.GhostData == none || playback.GhostData.PLID != playerGuid
            || playback.GhostData.GetMoveCount() == 0 || playback.GhostMapIndex < 0
            || playback.GhostMapIndex >= BT.RDat.Rec.Length) {
            continue;
        }

        recordIndex = BT.RDat.FindRecordSlot(playback.GhostMapIndex, playerId);
        if (recordIndex < 0 || (requestedRank > 0 && recordIndex + 1 != requestedRank)) {
            continue;
        }

        mapIndex = playback.GhostMapIndex;
        return recordIndex;
    }

    return -1;
}

private function BTGhostData CreateGhostData(string mapName, string playerGuid, int playerId, int mapId)
{
    local BTGhostData data;
    local string ghostPackageName;

    ghostPackageName = GetPackageNameFor(mapName, playerGuid);
    data = Level.Game.CreateDataObject( GhostDataClass, GHOST_OBJECT_NAME, ghostPackageName );
    if( data != none )
    {
        if (data.PLID != "" && !(data.PLID == playerGuid)) {
            Warn("Unable to create ghost data because compact package ID is already in use:" @ ghostPackageName);
            return none;
        }

        data.Init();
        data.PLID = playerGuid;
        data.GhostId = class'BTGhostData'.static.MakeCurrentGhostId(mapName, playerGuid);
        data.PlayerId = playerId;
        data.MapId = mapId;
        data.MapName = mapName;
        data.bIsDirty = true;
    }

    return data;
}

// Note: CustomGhosts array doesn't require updates because such ghosts are non spectatable!
final function UpdateGhostsName( int playerIndex, string newName )
{
    local int i;

    // BT.FullLog( "Ghost::UpdateGhostsName" );
    for( i = 0; i < Ghosts.Length; ++ i )
    {
        // Ghost owner??
        if( Ghosts[i].GhostPlayerId-1 != playerIndex )
        {
            continue;
        }

        Ghosts[i].GhostName = FormatGhostName(newName) @ "in" @ Ghosts[i].GhostMapName;
        if( Ghosts[i].Controller != none )
        {
            Ghosts[i].Controller.PlayerReplicationInfo.PlayerName = Ghosts[i].GhostName;
        }
    }
}

// Keep packages available to pending archive uploads. A file alone never grants playback.
final function RetirePlayback(string mapName, optional int playerId)
{
    local int i;

    for (i = Ghosts.Length - 1; i >= 0; --i) {
        if (Ghosts[i] != none && Ghosts[i].GhostMapName ~= mapName
            && (playerId == 0 || Ghosts[i].GhostPlayerId == playerId)) {
            Ghosts[i].Destroy();
            Ghosts.Remove(i, 1);
        }
    }
    for (i = CustomGhosts.Length - 1; i >= 0; --i) {
        if (CustomGhosts[i] != none && CustomGhosts[i].GhostMapName ~= mapName
            && (playerId == 0 || CustomGhosts[i].GhostPlayerId == playerId)) {
            RestoreWatchView(CustomGhosts[i]);
            CustomGhosts[i].Destroy();
            CustomGhosts.Remove(i, 1);
        }
    }
}

final function BTGhostPlayback SetCustomGhostsFor(
    string mapName,
    int mapIndex,
    array<string> playerGuids,
    PlayerController player,
    optional bool bFromCheckpoint,
    optional vector startLocation,
    optional bool bPersonalBest,
    optional bool bWatchReplay,
    optional bool bLoopWatch,
    optional BTGhostData medalData,
    optional string medal)
{
    local int i, j, frameIndex, playerId;
    local float distance;
    local BTGhostData data;
    local BTGhostPlayback playback;
    local array<BTGhostPlayback> newGhosts;

    for (i = 0; i < playerGuids.Length; ++i) {
        if (medalData != none) {
            playback = Spawn(GhostPlaybackClass, Owner);
            if (playback == none) return none;
            playback.GhostData = medalData;
            playback.GhostMapName = mapName;
            playback.GhostMapIndex = mapIndex;
            playback.GhostPackageName = string(medalData.Outer.Name);
            playback.GhostPlayerId = -1;
            playback.GhostName = FormatGhostName(medal) @ "in" @ mapName;
            playback.GhostChar = "Jakob";
        } else {
            data = GetGhostData(mapName, playerGuids[i], false, 0, mapIndex + 1, playerId);
            playback = none;
            if (data != none && data.GetMoveCount() > 0 && data.UsedGhostFPS > 0) {
                playback = CreateGhostPlayback(data, mapName, mapIndex,, true);
            } else {
                ClearMissingGhostFlag(mapIndex, playerId);
            }
        }

        if (playback == none) {
            for (j = 0; j < newGhosts.Length; ++j) {
                newGhosts[j].Destroy();
            }

            return none;
        }

        playback.CustomController = player;
        playback.bPersonalBest = bPersonalBest;
        playback.bWatchReplay = bWatchReplay;
        playback.bLoopWatch = bWatchReplay && bLoopWatch;
        newGhosts[newGhosts.Length] = playback;
    }

    if (newGhosts.Length == 0) {
        return none;
    }

    KillGhostFor(player);
    for (i = 0; i < newGhosts.Length; ++i) {
        CustomGhosts[CustomGhosts.Length] = newGhosts[i];
    }

    if (bWatchReplay) {
        for (i = 0; i < newGhosts.Length; ++i) {
            playback = newGhosts[i];
            frameIndex = playback.FindClosestMarkerFrame(startLocation, distance);
            playback.RestartPlay(Max(0, frameIndex), true);
            if (playback.Controller == none || playback.Controller.Pawn == none) {
                KillGhostFor(player, true);
                return none;
            }
            if (bLoopWatch) {
                playback.OnGhostEndPlay = InternalOnWatchEndPlay;
            }
        }

        playback = newGhosts[0];
        playback.bControlsWatchView = true;
        playback.OnGhostEndPlay = InternalOnWatchEndPlay;
        player.SetViewTarget(playback.Controller.Pawn);
        player.ClientSetViewTarget(playback.Controller.Pawn);
    } else {
        RestartGhostFor(player, bFromCheckpoint, startLocation);
    }
    for (i = 0; i < newGhosts.Length; ++i) {
        newGhosts[i].RefreshSpectatorRecord();
    }
    return newGhosts[0];
}

final function RestartGhostFor(Controller c, optional bool bFromCheckpoint, optional vector startLocation)
{
    local int i, frameIndex;
    local float distance;

    for (i = 0; i < CustomGhosts.Length; ++i) {
        if (CustomGhosts[i] == none || CustomGhosts[i].CustomController != c || CustomGhosts[i].bWatchReplay) {
            continue;
        }

        frameIndex = -1;
        if (bFromCheckpoint) {
            frameIndex = CustomGhosts[i].FindClosestMarkerFrame(startLocation, distance);
        }

        CustomGhosts[i].RestartPlay(Max(0, frameIndex), frameIndex >= 0);
    }
}

final function bool KillGhostFor(
    Controller c,
    optional bool bOnlyKillWatchReplay,
    optional bool bOnlyPersonalBest)
{
    local int i;
    local bool bKilled;
    local BTClient_ClientReplication CRI;

    for (i = CustomGhosts.Length - 1; i >= 0; --i) {
        if (CustomGhosts[i] == none) {
            CustomGhosts.Remove(i, 1);
        } else if (CustomGhosts[i].CustomController == c) {
            if ((bOnlyKillWatchReplay && !CustomGhosts[i].bWatchReplay)
                || (bOnlyPersonalBest && !CustomGhosts[i].bPersonalBest)) {
                continue;
            }

            RestoreWatchView(CustomGhosts[i]);
            CustomGhosts[i].Destroy();
            CustomGhosts.Remove(i, 1);
            bKilled = true;
        }
    }

    if (bKilled && c != none) {
        CRI = class'BTClient_ClientReplication'.static.GetCRI(c.PlayerReplicationInfo);
        if (CRI != none) {
            CRI.ClientClearGhostSpectatorRecords();
        }
    }

    return bKilled;
}

private function InternalOnWatchEndPlay(BTGhostPlayback playback)
{
    if (playback.bLoopWatch) {
        playback.RestartPlay(0, true);
        return;
    }
    KillGhostFor(playback.CustomController, true);
}

private function RestoreWatchView(BTGhostPlayback playback)
{
    local PlayerController player;
    local Actor returnTarget;

    player = playback.CustomController;
    if (!playback.bWatchReplay || player == none || player.bDeleteMe || playback.Controller == none
        || playback.Controller.Pawn == none || player.ViewTarget != playback.Controller.Pawn) {
        return;
    }

    returnTarget = player.Pawn;
    if (returnTarget == none || returnTarget.bDeleteMe) {
        returnTarget = player;
    }
    player.SetViewTarget(returnTarget);
    player.ClientSetViewTarget(returnTarget);
}

final function bool FindClosestGhostMarker(
    PlayerController player,
    string mapName,
    out vector location,
    out rotator viewRotation,
    out vector velocity,
    out vector acceleration,
    out EPhysics physics,
    out int health,
    out float elapsedTime)
{
    local BTGhostData.sGhostFrameDataType move;
    local BTGhostPlayback playback, nearestGhost;
    local int i, frameIndex, nearestFrame;
    local float distance, nearestDistance;
    local vector queryLocation;

    if (player == none || player.Pawn == none) {
        return false;
    }

    queryLocation = player.Pawn.Location;
    for (i = 0; i < CustomGhosts.Length; ++i) {
        playback = CustomGhosts[i];
        if (playback == none || playback.CustomController != player || !(playback.GhostMapName ~= mapName)) {
            continue;
        }

        frameIndex = playback.FindClosestMarkerFrame(queryLocation, distance);
        if (frameIndex >= 0 && (nearestGhost == none || distance < nearestDistance)) {
            nearestGhost = playback;
            nearestFrame = frameIndex;
            nearestDistance = distance;
        }
    }

    if (nearestGhost == none) {
        for (i = 0; i < Ghosts.Length; ++i) {
            playback = Ghosts[i];
            if (playback == none || !(playback.GhostMapName ~= mapName)) {
                continue;
            }

            frameIndex = playback.FindClosestMarkerFrame(queryLocation, distance);
            if (frameIndex >= 0 && (nearestGhost == none || distance < nearestDistance)) {
                nearestGhost = playback;
                nearestFrame = frameIndex;
                nearestDistance = distance;
            }
        }
    }

    if (nearestGhost == none || nearestGhost.GhostData.UsedGhostFPS <= 0) {
        return false;
    }

    nearestGhost.GetRelativeFrame(nearestFrame, location, viewRotation);
    nearestGhost.GhostData.GetMoveData(nearestFrame, move);
    velocity = move.Velocity;
    acceleration = move.Acceleration;
    health = nearestGhost.GhostData.GetFrameHealth(nearestFrame);
    physics = nearestGhost.GetFramePhysics(nearestFrame);
    elapsedTime = nearestGhost.GhostData.GetMoveTime(nearestFrame);

    return true;
}

// Respawn all ghosts once the ghosts have reached the end of their playback.
final function InternalOnGhostEndPlay( BTGhostPlayback playback )
{
    local int i;

    for( i = 0; i < Ghosts.Length; ++ i )
    {
        if( Ghosts[i].GhostMapName == playback.GhostMapName && !Ghosts[i].GhostDisabled )
            return;
    }

    for( i = 0; i < Ghosts.Length; ++ i )
    {
        if( Ghosts[i].GhostMapName != playback.GhostMapName )
            continue;

        Ghosts[i].RestartPlay();
    }
}

final function RefreshPlayerTitle(BTClient_ClientReplication client)
{
    local int i;
    local BTGhostPlayback playback;
    local BTClient_GhostReplication replay;

    for (i = 0; i < Ghosts.Length + CustomGhosts.Length; ++i) {
        if (i < Ghosts.Length) {
            playback = Ghosts[i];
        } else {
            playback = CustomGhosts[i - Ghosts.Length];
        }
        if (playback == none || playback.GhostPlayerId != client.PlayerId || playback.Controller == none) {
            continue;
        }
        replay = playback.Controller.GhostReplication;
        if (replay != none) {
            replay.Title = client.Title;
            replay.PersonalTitleEffectColor = client.PersonalTitleEffectColor;
            replay.PersonalTitleEffectType = client.PersonalTitleEffectType;
            replay.NetUpdateTime = Level.TimeSeconds - 1.0;
        }
    }
}

final function int FindCurrentGhostRecord(BTGhostSaver.sGhostInfo ghostInfo, out int mapIndex)
{
    local int playerId, recordIndex;

    mapIndex = ghostInfo.MapIndex;
    playerId = ghostInfo.PlayerIndex + 1;
    if (mapIndex < 0 || mapIndex >= BT.RDat.Rec.Length || !(BT.RDat.Rec[mapIndex].TMN ~= ghostInfo.MapName))
        return -1;
    recordIndex = BT.RDat.FindRecordSlot(mapIndex, playerId);
    if (recordIndex < 0 || BT.RDat.Rec[mapIndex].PSRL[recordIndex].SRT != ghostInfo.RecordTime
        || (BT.RDat.Rec[mapIndex].PSRL[recordIndex].RecordedAt != 0
            && BT.RDat.Rec[mapIndex].PSRL[recordIndex].RecordedAt != ghostInfo.RecordDate)) {
        return -1;
    }

    return recordIndex;
}

final function bool SaveCompletedGhost(
    BTGhostSaver.sGhostInfo ghostInfo,
    int mapIndex,
    int recordIndex,
    bool bLeavingMap)
{
    local int i;
    local string packageName;
    local BTGhostPlayback playback;
    local float saveTime;
    local bool bSaved;

    // Use the package the data object actually belongs to, even if the naming option changed mid-save.
    packageName = string(ghostInfo.Data.Outer.Name);
    Clock(saveTime);
    bSaved = Level.Game.SavePackage(packageName);
    UnClock(saveTime);
    if (saveTime >= 1.0) {
        Warn("Slow ghost package save for" @ ghostInfo.MapName @ "took" @ saveTime @ "seconds.");
    }
    if (!bSaved) {
        Warn("Could not write the completed ghost for" @ ghostInfo.MapName);
        return false;
    }

    if (ghostInfo.RecordEvent != "" && BT.GhostSync != none)
        BT.GhostSync.QueueSaved(ghostInfo.RecordEvent, packageName $ ".uvx");

    BT.RDat.Rec[mapIndex].PSRL[recordIndex].Flags = BT.RDat.Rec[mapIndex].PSRL[recordIndex].Flags | 0x08;
    if (!bLeavingMap && Level.NetMode == NM_DedicatedServer)
        BT.RDatManager.ScheduleSave();
    if (!bLeavingMap) {
        BT.RefreshRecentRecordGhost(mapIndex, recordIndex);
    }
    BT.PDatManager.ProgressAchievementByID(BT.RDat.Rec[mapIndex].PSRL[recordIndex].PLs - 1, 'ghost_0');
    BT.FullLog("Saved" @ ghostInfo.Data.GetMoveCount() @ "ghost frames for" @ ghostInfo.MapName);
    if (bLeavingMap) {
        return true;
    }
    BT.UpdateLevelReplicationState(mapIndex);

    for (i = 0; i < CustomGhosts.Length; ++i) {
        playback = CustomGhosts[i];
        if (playback != none && playback.GhostMapIndex == mapIndex && playback.GhostPlayerId == ghostInfo.PlayerIndex + 1) {
            playback.RefreshSpectatorRecord(ghostInfo.Data);
        }
    }

    for (i = 0; i < Ghosts.Length; ++i) {
        if (Ghosts[i] == none || Ghosts[i].GhostData != ghostInfo.Data) {
            continue;
        }
        if (recordIndex == 0) {
            Ghosts[i].InstallMarkers(true);
        }
        Ghosts[i].RestartPlay();
        return true;
    }

    // Only run looping ghosts for occupied hub levels or the current standalone level.
    if (recordIndex < MaxGhosts && (BT.MRI.MapLevel != none || HasLevelOccupants(mapIndex))) {
        SqueezeGhosts(true);
        AddGhost(CreateGhostPlayback(ghostInfo.Data, ghostInfo.MapName, mapIndex, true, false, recordIndex + 1));
    }

    return true;
}

private function ClearMissingGhostFlag(int mapIndex, int playerId)
{
    local int recordIndex;

    if (playerId <= 0) {
        return;
    }

    recordIndex = BT.RDat.FindRecordSlot(mapIndex, playerId);
    if (recordIndex >= 0 && (BT.RDat.Rec[mapIndex].PSRL[recordIndex].Flags & 0x08) != 0) {
        BT.RDat.Rec[mapIndex].PSRL[recordIndex].Flags = BT.RDat.Rec[mapIndex].PSRL[recordIndex].Flags & ~0x08;
        BT.RDatManager.ScheduleSave();
        BT.RefreshRecentRecordGhost(mapIndex, recordIndex);
        BT.UpdateLevelReplicationState(mapIndex);
    }
}

function Reset()
{
    local int i;

    super.Reset();

    if (bQuickStartPrepared) {
        return;
    }

    // BT.FullLog( "Ghost::GhostsRespawn" );
    for( i = 0; i < Ghosts.Length; ++ i )
    {
        Ghosts[i].RestartPlay();
    }
}

defaultproperties
{
    MaxGhosts=3
    GhostTag="' ghost"
    GhostDataPackagePrefix="BTGhost_"
    GhostDataClass=class'BTGhostData'
    GhostPlaybackClass=class'BTGhostPlayback'
}
