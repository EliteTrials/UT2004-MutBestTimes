// Explicit admin backfill. Only completed boards survive map travel.
class BTRecordSync extends Info config(BTRecordSync);

struct BoardState
{
    var string BoardName;
    var int Rows, LastRecord;
};

var config array<BoardState> Completed;
var config string Destination;
var config bool bRunning, bPulling, bVersions, bActivity;
var config int ActivityCursor, ActivityAdded, ActivitySkipped;
var private int ActivityCount;
var config int HoursReported;
var config string LastScannedFile;
var config bool bTrustLegacyLevels;
var config int LevelsQueued, LevelsSkipped;
var private array<string> VersionFiles;
var private bool bInventoryReady, bPublishLoaded;
var config string LastSyncAt, LastCursor;
var config string RepairCursor;
var private string PendingPage, Ack, LastResult, ConnectionState;
var private bool bStopped, bScheduled;
var private int PullFailures;
var private float NextPullAt;
var private int PageRow, BufferedPages;
var private string ReadAhead;
var private bool bStartSnapshot, bSnapshot;
var private bool bCalibrating, bStartupCalibrated, bRosterDone;
var private string RosterPage;
var private array<BTServer_RecordsData.GroupRun> RosterRows;
var private bool bNeedsSave;
var private array<BTServer_PlayersData.GroupVisit> PendingActivity;
var private string ActivityRevision;
var private int ActivityOffset;
struct HubLink
{
    var string HubName, Digest, ChildName;
};
var private array<HubLink> PendingLinks;
var private array<string> InstalledMaps;
var private int HubCursor;
var private bool bApplyingHubs, bReadingSettings, bHaveMaps;
var private string SettingsRevision, PendingRevision, SettingsCursor;
struct BoardOverride
{
    var string BoardName;
    var int TierPlusOne;
    var byte Unranked;
};
var private array<BoardOverride> PendingOverrides;
var private array<int> PendingTiers;
var private array<byte> PendingUnranked;
var private bool bReplayFeed;
var config bool bForceMedals;
var private BTMedalSync MedalSync;
var private int PlayerHead[256];
var private array<int> NextPlayer;

var private MutBestTimes BT;
var private BTDiscordRecordNotifier Request;
var private int BoardIndex, Cursor, NextCursor, PendingWrites, Failed, SkippedRows;
var private bool bWaiting, bIncomplete;
var private BoardState Current;

final function Initialize(MutBestTimes mutator)
{
    local int i;
    BT = mutator;
    BT.RDat.bGroupTargets = Level.NetMode != NM_Standalone && CanPublishVersions();
    BT.RDat.bUseGroupRankings = BT.RDat.bGroupTargets && class'BTOnlineService'.default.bUseGroupRankings;
    if (BT.RDat.bSavedGroupRankings != BT.RDat.bUseGroupRankings) {
        BT.RDat.bSavedGroupRankings = BT.RDat.bUseGroupRankings;
        BT.RDat.RankingsDataStamp = "";
        for (i = 0; i < BT.RDat.Rec.Length; ++i) {
            BT.RDat.SetPendingRankPoints(i, true);
        }
        BT.RDatManager.MarkDirty();
    }
    if (BT.RDat.bGroupTargets && BT.RDat.TargetDestination != Target())
    {
        for (i = 0; i < BT.RDat.Rec.Length; ++i)
            BT.RDat.Rec[i].GroupTargets.Length = 0;
        ResetRatings();
        BT.RDat.TargetDestination = Target();
        BT.RDatManager.MarkDirty();
    }
    if (BT.RDat.RatingCursor != "" && !BT.RDat.bUseGroupRankings) {
        ResetRatings();
    }
    if (BT.RDat.bUseGroupRankings && !BT.RDat.bStoresPendingCalibrations) {
        // Older saves advanced beyond samples for boards that did not exist yet.
        // Re-read that scope once without dropping already usable samples.
        if (BT.RDat.RatingCursor != "")
            BT.RDat.RatingCursor = Left(BT.RDat.RatingCursor, 64) $ ":0";
        BT.RDat.bStoresPendingCalibrations = true;
        BT.RDatManager.MarkDirty();
    }
    if (BT.RDat.bUseGroupRankings && BT.PDat.GroupActivityRevision != "") {
        BT.PDat.IndexGroupActivity();
    }
    ConnectionState = "not checked this map";
    LastResult = "none";
    // GameReplicationInfo receives the configured server name after PostBeginPlay.
    bPublishLoaded = CanPublishVersions() && BT.CurrentMapMD5 != "";
    if (bRunning && bPulling)
        BeginPull();
    if (bRunning || bPublishLoaded || AutoEnabled())
        SetTimer(1.0, bRunning);
}

private final function bool AutoEnabled()
{
    return !bStopped && class'BTOnlineService'.default.SyncIntervalSeconds > 0
        && Level.NetMode != NM_Standalone && CanPublishVersions();
}

private final function SchedulePull()
{
    local int delay;
    NextPullAt = 0;
    if (!AutoEnabled())
        return;
    delay = Max(10, class'BTOnlineService'.default.SyncIntervalSeconds);
    if (PullFailures > 0)
        delay = Min(delay, 10 << Min(PullFailures - 1, 5));
    NextPullAt = Level.TimeSeconds + delay;
    SetTimer(delay, false);
}

private final function SelectDestination()
{
    if (Destination != Target())
    {
        if (MedalSync != none)
            MedalSync.Destroy();
        MedalSync = none;
        bStartupCalibrated = false;
        bForceMedals = true;
        Completed.Length = 0;
        LastSyncAt = "";
        LastCursor = "";
        RepairCursor = "";
        Destination = Target();
    }
}

private final function BeginPull()
{
    bRosterDone = false;
    RosterPage = "";
    RosterRows.Length = 0;
    bCalibrating = BT.RDat.bUseGroupRankings && !bStartupCalibrated;
    bReadingSettings = bCalibrating;
    if (!bCalibrating)
        QueueMedals();
}

private final function StartScheduled()
{
    if (!AutoEnabled())
        return;
    if (BT.RecordOutbox.HasPending() && (!BT.RDat.bUseGroupRankings || bStartupCalibrated))
    {
        NextPullAt = Level.TimeSeconds + 2.0;
        SetTimer(2.0, false);
        return;
    }
    SelectDestination();
    bActivity = false;
    bScheduled = true;
    bRunning = true;
    bVersions = false;
    bPulling = true;
    BeginPull();
    NextPullAt = 0;
    SetTimer(0.05, true);
}

final function OnlineStatus(PlayerController sender)
{
    sender.ClientMessage("Record endpoint:" @ ConnectionState);
    sender.ClientMessage("Group rankings=" $ BT.RDat.bUseGroupRankings
        @ "roster ready=" $ BT.RDat.HasRoster() @ "pending=" $ BT.RDat.bRosterDirty
        @ "activity synced=" $ (BT.PDat.GroupActivityRevision != ""));
    sender.ClientMessage("Trials configured=" $ class'BTOnlineService'.static.IsConfigured()
        @ "auto=" $ AutoEnabled() @ "running=" $ bRunning);
    if (AutoEnabled() && !bRunning)
        sender.ClientMessage("Interval" @ Max(10, class'BTOnlineService'.default.SyncIntervalSeconds)
            @ "seconds, next check in" @ Max(0, int(NextPullAt - Level.TimeSeconds)) @ "seconds.");
    if (LastSyncAt != "" && Destination == Target())
        sender.ClientMessage("Last pull UTC (Unix):" @ LastSyncAt @ "cursor" @ LastCursor @ "ghost checkpoint" @ RepairCursor);
    if (bRunning && bPulling)
        sender.ClientMessage("Pull checkpoint" @ Ack @ "read ahead" @ ReadAhead @ "buffered pages=" $ BufferedPages);
    if (MedalSync != none)
        sender.ClientMessage(MedalSync.Status());
    sender.ClientMessage("Pull failures=" $ PullFailures @ "last result:" @ LastResult);
    if (BT.RecordOutbox != none)
        BT.RecordOutbox.Report(sender, false);
    if (BT.GhostSync != none)
        BT.GhostSync.Command(sender, "status");
}

final function string ServerName()
{
    local string value;
    if (Level.Game.GameReplicationInfo != none)
        value = Level.Game.StripColor(Level.Game.GameReplicationInfo.ServerName);
    if (value == "")
        return "UT2004";
    return Left(value, 128);
}

private final function string Target()
{
    local string key;
    key = class'BTOnlineService'.default.RecordServerKey;
    if (key == "")
        key = ServerName();
    return class'BTOnlineService'.static.GetHost() $ "|" $ Caps(key);
}

private final function Pause(string reason)
{
    if (reason == "Pull complete." && bNeedsSave)
    {
        if (!BT.SavePlayers() || !BT.SaveRecords())
            reason = "Could not save pulled records.";
        else
        {
            bNeedsSave = false;
            RefreshVoting();
        }
    }
    ActivityOffset = 0;
    ActivityRevision = "";
    PendingActivity.Length = 0;
    bReadingSettings = false;
    bCalibrating = false;
    PendingRevision = "";
    SettingsCursor = "";
    PendingLinks.Length = 0;
    HubCursor = 0;
    bApplyingHubs = false;
    PendingOverrides.Length = 0;
    PendingTiers.Length = 0;
    PendingUnranked.Length = 0;
    LastResult = reason;
    if (bPulling && bRunning && !bStopped)
    {
        if (reason == "Pull complete.")
            PullFailures = 0;
        else
            ++PullFailures;
    }
    bReplayFeed = false;
    bStartSnapshot = false;
    bSnapshot = false;
    bScheduled = false;
    bRunning = false;
    SetTimer(0, false);
    if (Request != none)
        Request.Destroy();
    bWaiting = false;
    PendingPage = "";
    Ack = "";
    ReadAhead = "";
    BufferedPages = 0;
    SaveConfig();
    SchedulePull();
    if (bActivity)
        Log(reason @ ActivityStatus(), 'BTRecordSync');
    else if (bPulling)
        Log(reason, 'BTRecordSync');
    else if (bVersions)
        Log(reason @ "Failed map hashes:" @ Failed, 'BTRecordSync');
    else
        Log(reason @ "Completed boards:" @ Completed.Length @ "Incomplete boards:" @ Failed
            @ "Skipped rows:" @ SkippedRows, 'BTRecordSync');
}

final function Command(PlayerController sender, string action)
{
    local int index;
    if (action ~= "retarget")
    {
        if (BT.RecordOutbox != none)
            BT.RecordOutbox.Retarget(sender);
        return;
    }
    if (BT.RecordOutbox != none)
        BT.RecordOutbox.Report(sender, action ~= "retry");
    if (BT.ParticipationTracker != none && BT.ParticipationTracker.Queue != none && action ~= "retry")
        BT.ParticipationTracker.Queue.Report(sender, true);
    if (Left(action, 4) ~= "map ")
    {
        index = FindBoard(Mid(action, 4));
        if (index >= 0)
            sender.ClientMessage("Last sync:" @ Completed[index].BoardName @ Completed[index].Rows @ "records.");
        else
            sender.ClientMessage("No completed sync for" @ Mid(action, 4));
        return;
    }
    if (action ~= "stop")
    {
        bStopped = true;
        if (MedalSync != none)
            MedalSync.Destroy();
        MedalSync = none;
        Pause("Stopped.");
    }
    else if (action ~= "resume")
    {
        bStopped = false;
        if (!bRunning && AutoEnabled())
            SetTimer(1.0, false);
    }
    else if (action ~= "medals")
    {
        if (!CanPublishVersions() || (bRunning && Destination != Target()))
        {
            sender.ClientMessage("Check the record server destination and credentials.");
            return;
        }
        SelectDestination();
        bForceMedals = true;
        if (!bCalibrating)
            QueueMedals();
        sender.ClientMessage("Background medal upload requested.");
        return;
    }
    else if (action ~= "profiles" || action ~= "snapshot" || action ~= "activity" || action ~= "versions" || action ~= "versionslegacy" || action ~= "start" || action ~= "rescan" || action ~= "pull")
    {
        if (BT.RecordOutbox != none && BT.RecordOutbox.HasPending())
        {
            sender.ClientMessage("Wait for pending online record changes before starting a sync.");
            return;
        }
        if (bRunning)
        {
            sender.ClientMessage("Sync already running. Stop it before restarting.");
            return;
        }
        if (!class'BTOnlineService'.static.IsConfigured())
        {
            sender.ClientMessage("Check BTOnlineService host and API key.");
            return;
        }
        if (action ~= "rescan")
            Completed.Length = 0;
        if ((action ~= "profiles" || action ~= "snapshot" || action ~= "versions" || action ~= "versionslegacy" || action ~= "activity") && !CanPublishVersions())
        {
            sender.ClientMessage("Enable bSubmitRecords and configure RecordServerKey with a server-specific API key.");
            return;
        }
        bActivity = action ~= "activity";
        if (bActivity)
        {
            ActivityCursor = 0;
            ActivityAdded = 0;
            HoursReported = 0;
            ActivitySkipped = 0;
        }
        bTrustLegacyLevels = action ~= "versionslegacy";
        bVersions = action ~= "versions" || bTrustLegacyLevels;
        LevelsQueued = 0;
        LevelsSkipped = 0;
        bInventoryReady = false;
        LastScannedFile = "";
        bReplayFeed = action ~= "profiles";
        bStartSnapshot = action ~= "snapshot";
        bPulling = action ~= "pull" || bReplayFeed || bStartSnapshot;
        SelectDestination();
        if (bPulling)
            BeginPull();
        BoardIndex = 0;
        Cursor = 0;
        Failed = 0;
        SkippedRows = 0;
        bRunning = true;
        SaveConfig();
        SetTimer(0.25, true);
    }
    if (Destination == Target() && LastSyncAt != "")
        sender.ClientMessage("Last completed pull (Unix UTC):" @ LastSyncAt @ "cursor" @ LastCursor);
    if (bActivity)
    {
        sender.ClientMessage(ActivityStatus());
        return;
    }
    if (bVersions)
    {
        sender.ClientMessage("Map version sync running=" $ bRunning @ "files=" $ BoardIndex $ "/" $ VersionFiles.Length @ "failed=" $ Failed
            @ "sublevels queued=" $ LevelsQueued @ "skipped=" $ LevelsSkipped);
        return;
    }
    if (MedalSync != none)
        sender.ClientMessage(MedalSync.Status());
    sender.ClientMessage("Record sync running=" $ bRunning @ "saved boards=" $ Completed.Length
        @ "scan=" $ BoardIndex $ "/" $ BT.RDat.Rec.Length @ "incomplete boards=" $ Failed @ "skipped rows=" $ SkippedRows);
}

private final function string ActivityStatus()
{
    return "Activity sync running=" $ bRunning @ "players=" $ ActivityCursor $ "/" $ BT.PDat.Player.Length
        @ "dates added=" $ ActivityAdded @ "dates skipped=" $ ActivitySkipped @ "hours reported=" $ HoursReported;
}

private final function ActivityReply(int status, string response)
{
    local string prefix;
    local int added;

    prefix = "activity|" $ ActivityCount $ "|";
    added = int(Mid(response, Len(prefix)));
    if (status != 200 || added < 0 || added > ActivityCount || response != (prefix $ added))
    {
        Log("Activity sync rejected. HTTP" @ status @ "at player" @ ActivityCursor, 'BTRecordSync');
        // Timer pauses the sync when the notifier is destroyed.
        return;
    }
    HoursReported += ActivityCount;
    ActivityAdded += added;
    ActivitySkipped += NextCursor - ActivityCursor - added;
    ActivityCursor = NextCursor;
    bWaiting = false;
}

private final function SendActivity()
{
    local string body, entry, guid;
    local int stamp, now;

    if (!CanPublishVersions())
    {
        Pause("Activity sync disabled. Check server credentials.");
        return;
    }
    if (ActivityCursor >= BT.PDat.Player.Length)
    {
        Pause("Activity sync complete.");
        return;
    }
    body = "kind=activity&server_key=" $ class'BTOnlineService'.static.EncodeField(class'BTOnlineService'.default.RecordServerKey, 128)
        $ "&server=" $ class'BTOnlineService'.static.EncodeField(ServerName(), 128) $ "&entries=";
    now = BT.GetCurrentTimestamp();
    ActivityCount = 0;
    NextCursor = ActivityCursor;
    while (NextCursor < BT.PDat.Player.Length && NextCursor - ActivityCursor < 128 && ActivityCount < 30)
    {
        guid = BT.PDat.Player[NextCursor].PLID;
        stamp = BT.PDat.Player[NextCursor].LastPlayedAt;
        // Legacy saves can have hours without a date. Never infer a login.
        if (stamp < 0 || stamp > now)
            stamp = 0;
        if ((stamp > 0 || BT.PDat.Player[NextCursor].PlayHours >= 0.01) && class'BTDiscordAuth'.static.IsHex(guid, 32))
        {
            entry = guid $ ":" $ stamp $ ":" $ Max(0, int(BT.PDat.Player[NextCursor].PlayHours * 100.0));
            if (Len(body) + Len(entry) + 1 > 2000)
                break;
            if (ActivityCount > 0)
                body $= ",";
            body $= entry;
            ++ActivityCount;
        }
        ++NextCursor;
    }
    if (ActivityCount == 0)
    {
        ActivitySkipped += NextCursor - ActivityCursor;
        ActivityCursor = NextCursor;
        return;
    }
    Request = Spawn(class'BTDiscordRecordNotifier', self);
    if (Request == none)
    {
        Pause("Cannot start activity sync request.");
        return;
    }
    bWaiting = true;
    Request.OnWrite = ActivityReply;
    Request.Begin(body, -2);
}

private final function int FindBoard(string board)
{
    local int i;
    for (i = 0; i < Completed.Length; ++i)
        if (Completed[i].BoardName ~= board)
            return i;
    return -1;
}

static final function string ModeFor(string board)
{
    if (class'BTServer_SoloMode'.static.IsSolo(board))
        return "Solo";
    if (class'BTServer_GroupMode'.static.IsGroup(board))
        return "Group";
    if (Left(board, 4) ~= "CTF-")
        return "BT";
    if (Left(board, 3) ~= "DM-")
        return "Inv";
    return "Regular";
}

// Keep the audit and live backfill on the same validation path. PLs is one-based.
static final function string InvalidRowReason(BTServer_PlayersData players, BTServer_RecordsData.sSoloRecord run)
{
    local string guid;
    if (run.PLs <= 0)
        return "missing player reference";
    if (run.PLs > players.Player.Length)
        return "player reference exceeds player count " $ players.Player.Length;
    if (run.SRT <= 0)
        return "non-positive time " $ run.SRT;
    guid = players.Player[run.PLs - 1].PLID;
    if (guid == "")
        return "missing player GUID";
    if (Len(guid) == 37 && (Right(guid, 5) ~= "_test") && class'BTDiscordAuth'.static.IsHex(Left(guid, 32), 32))
        return "player GUID has _test suffix (37 characters, expected 32)";
    if (Len(guid) != 32)
        return "invalid GUID length " $ Len(guid) $ " (expected 32)";
    if (!class'BTDiscordAuth'.static.IsHex(guid, 32))
        return "non-hexadecimal player GUID";
    return "";
}

private final function string Row(int index)
{
    local int playerIndex;
    local string guid, display, reason;
    local BTServer_RecordsData.sSoloRecord run;
    run = BT.RDat.Rec[BoardIndex].PSRL[index];
    reason = InvalidRowReason(BT.PDat, run);
    if (reason != "")
    {
        Log("Invalid row" @ index @ "on" @ Current.BoardName @ "rank=" $ (index + 1)
            @ "PLs=" $ run.PLs @ "reason=" $ reason, 'BTRecordSync');
        return "";
    }
    playerIndex = run.PLs - 1;
    guid = BT.PDat.Player[playerIndex].PLID;
    display = Left(Level.Game.StripColor(BT.PDat.Player[playerIndex].PLNAME), 64);
    if (display == "")
        display = "Unknown";
    return guid $ "," $ class'BTOnlineService'.static.RecordTimeText(run.SRT) $ "," $ (index + 1) $ "," $ int((run.Flags & 1) != 0)
        $ "," $ Max(0, run.RecordedAt) $ "," $ class'BTOnlineService'.static.EncodeField(display, 64);
}

private final function Accepted()
{
    if (bWaiting)
    {
        Cursor = NextCursor;
        bWaiting = false;
    }
}

private final function SendBatch()
{
    local string body, entry;
    local int count, scanned;
    body = "kind=sync&map=" $ class'BTOnlineService'.static.EncodeField(Current.BoardName, 200) $ "&server=" $ class'BTOnlineService'.static.EncodeField(ServerName(), 128)
        $ "&mode=" $ ModeFor(Current.BoardName) $ "&total=" $ Current.Rows;
    if (class'BTOnlineService'.default.RecordServerKey != "")
        body $= "&server_key=" $ class'BTOnlineService'.static.EncodeField(class'BTOnlineService'.default.RecordServerKey, 128);
    NextCursor = Cursor;
    while (NextCursor < Current.Rows && scanned < 24)
    {
        // A rescan must never claim a peer's imported PB as a local run.
        if (BT.RDat.Rec[BoardIndex].PSRL[NextCursor].ForeignServerId != 0)
        {
            ++NextCursor;
            ++scanned;
            continue;
        }
        entry = Row(NextCursor);
        if (entry == "")
        {
            ++SkippedRows;
            bIncomplete = true;
        }
        else
        {
            entry = "&r" $ count $ "=" $ entry;
            if (BT.RDat.Rec[BoardIndex].PSRL[NextCursor].MapVersion > 0)
                entry $= "&h" $ count $ "=" $ BT.RDat.VersionHash(BoardIndex, BT.RDat.Rec[BoardIndex].PSRL[NextCursor].MapVersion);
            entry $= "&d" $ count $ "=" $ class'BTOnlineService'.static.RecordDetails(BT, BoardIndex, NextCursor);
            if (Len(body) + Len(entry) > 2036)
            {
                if (count == 0)
                    Pause("Row exceeds request limit on" @ Current.BoardName);
                break;
            }
            body $= entry;
            ++count;
        }
        ++NextCursor;
        ++scanned;
    }
    if (count == 0)
    {
        Cursor = NextCursor;
        return;
    }
    Request = Spawn(class'BTDiscordRecordNotifier', self);
    if (Request == none)
    {
        Pause("Cannot start request.");
        return;
    }
    bWaiting = true;
    Request.OnBatchAccepted = Accepted;
    Request.Begin(body $ "&count=" $ count, count);
}

final function bool HasInFlightBatch()
{
    return bRunning && bWaiting && !bCalibrating;
}

private final function bool CanPublishVersions()
{
    return BT.RecordOutbox != none && class'BTOnlineService'.default.bSubmitRecords
        && class'BTOnlineService'.default.RecordServerKey != "" && class'BTOnlineService'.static.IsConfigured();
}

private final function bool PublishVersion(string fileName, string digest, optional string sublevel)
{
    local int board;
    local string tierField;

    board = BT.RDat.FindRecord(fileName);
    if (board < 0)
        board = BT.RDat.FindRecord(BT.RDat.ModernName(fileName));
    if (board >= 0)
        tierField = "&tier=" $ Clamp(Round(BT.RDat.Rec[board].MapTier * 100.0), 0, 99999)
            $ "&play_centihours=" $ Max(0, int(BT.RDat.Rec[board].PlayHours * 100.0));
    if (sublevel != "")
    {
        tierField = "&sublevel=" $ class'BTOnlineService'.static.EncodeField(sublevel, 200);
        board = BT.RDat.FindRecord(sublevel);
        if (board >= 0)
            tierField $= "&play_centihours=" $ Max(0, int(BT.RDat.Rec[board].PlayHours * 100.0));
    }
    return BT.RecordOutbox.Enqueue("kind=map_version&server_key="
        $ class'BTOnlineService'.static.EncodeField(class'BTOnlineService'.default.RecordServerKey, 128)
        $ "&server=" $ class'BTOnlineService'.static.EncodeField(ServerName(), 128)
        $ "&mode=" $ ModeFor(fileName) $ "&map=" $ class'BTOnlineService'.static.EncodeField(fileName, 200)
        $ "&md5=" $ digest $ tierField);
}

private final function BuildInventory()
{
    local BTServer_MapInventory catalog;
    local array<string> files;
    local int i, pass;
    local string prefix;

    catalog = new class'BTServer_MapInventory';
    catalog.Build(Level);
    catalog.GetMaps(files);
    VersionFiles.Length = 0;
    // Register modern names first so legacy files can resolve to those boards.
    for (pass = 0; pass < 2; ++pass)
    {
        for (i = 0; i < files.Length; ++i)
        {
            prefix = Caps(Left(files[i], 4));
            if (pass == 0 && prefix != "STR-" && prefix != "GTR-" && prefix != "RTR-")
                continue;
            if (pass == 1 && !(Left(prefix, 3) ~= "AS-"))
                continue;
            // A plain AS map may be stock Assault. Include only known boards or aliases.
            if (pass == 1 && !(Left(files[i], 8) ~= "AS-Solo-") && !(Left(files[i], 9) ~= "AS-Group-")
                && BT.RDat.FindRecord(files[i]) < 0 && BT.RDat.FindRecord(BT.RDat.ModernName(files[i])) < 0)
                continue;
            VersionFiles[VersionFiles.Length] = files[i];
            if (files[i] ~= LastScannedFile)
                BoardIndex = VersionFiles.Length;
        }
    }
    bInventoryReady = true;
}

private final function PublishSavedLevels(string fileName, string digest)
{
    local int board, known, i, child;
    local string savedHash, childName;

    if (ModeFor(fileName) != "Solo")
        return;
    board = BT.RDat.AliasBoard(fileName, digest, known);
    if (board < 0)
        board = BT.RDat.FindRecord(fileName);
    if (board < 0 && known == 0)
        board = BT.RDat.FindRecord(BT.RDat.ModernName(fileName));
    if (board < 0 || BT.RDat.Rec[board].SubLevels.Length == 0)
        return;

    savedHash = BT.RDat.VersionHash(board, BT.RDat.Rec[board].LastMapVersion);
    if (!(savedHash ~= digest) && !(bTrustLegacyLevels && savedHash == "" && BT.RDat.Rec[board].LastMapVersion == 0))
    {
        LevelsSkipped += BT.RDat.Rec[board].SubLevels.Length;
        Log("Skipped saved sublevels for" @ fileName @ "missing or changed package version", 'BTRecordSync');
        return;
    }

    for (i = 0; i < BT.RDat.Rec[board].SubLevels.Length; ++i)
    {
        child = BT.RDat.Rec[board].SubLevels[i];
        if (child < 0 || child >= BT.RDat.Rec.Length || child == board)
        {
            ++LevelsSkipped;
            continue;
        }
        childName = BT.RDat.Rec[child].TMN;
        if (childName != "" && !(childName ~= fileName) && PublishVersion(fileName, digest, childName))
            ++LevelsQueued;
        else
            ++LevelsSkipped;
    }
}

private final function ScanVersion()
{
    local string fileName, digest;
    if (!CanPublishVersions())
    {
        Pause("Map version sync requires server-specific record submission.");
        return;
    }
    if (!bInventoryReady)
        BuildInventory();
    if (BoardIndex >= VersionFiles.Length)
    {
        Pause("Map version scan finished. Files:" @ BoardIndex @ "sublevels queued=" $ LevelsQueued @ "skipped=" $ LevelsSkipped);
        return;
    }

    // Only one disk hash and one outstanding package at a time. Replaying a checkpoint is safe.
    fileName = VersionFiles[BoardIndex++];
    digest = BT.ReadMapMD5(fileName);
    if (digest == "")
    {
        ++Failed;
        Log("Failed to hash" @ fileName, 'BTRecordSync');
    }
    else if (PublishVersion(fileName, digest))
        PublishSavedLevels(fileName, digest);
    else
        ++Failed;
    LastScannedFile = fileName;
    if (BoardIndex % 10 == 0)
        SaveConfig();
}

event Timer()
{
    local int i, budget;
    local BoardState stateNow;
    local BTClient_LevelReplication trial;
    if (bRunning || bPublishLoaded) {
        BT.TrackWork('RecordSync');
    }
    if (!bRunning && !bStartupCalibrated && BT.RDat.bUseGroupRankings && AutoEnabled())
        StartScheduled();
    if (bPublishLoaded && !bCalibrating)
    {
        bPublishLoaded = false;
        if (CanPublishVersions())
        {
            PublishVersion(BT.PhysicalMapName, BT.CurrentMapMD5);
            // Only the loaded package knows its objectives. Inventory scans reuse saved links.
            if (ModeFor(BT.PhysicalMapName) == "Solo" && BT.MRI != none
                && BT.MRI.BaseLevel != none && BT.MRI.BaseLevel.NextLevel != none)
                for (trial = BT.MRI.BaseLevel; trial != none; trial = trial.NextLevel)
                    if (trial.MapIndex >= 0 && trial.MapIndex < BT.RDat.Rec.Length
                        && !(BT.RDat.Rec[trial.MapIndex].TMN ~= BT.CurrentMapName))
                        PublishVersion(BT.PhysicalMapName, BT.CurrentMapMD5, BT.RDat.Rec[trial.MapIndex].TMN);
        }
    }
    if (!bRunning)
    {
        StartScheduled();
        return;
    }
    if (bWaiting)
    {
        if (Request == none || Request.bDeleteMe)
        {
            if (bCalibrating)
            {
                // A new server may still need to register its loaded map.
                Log("Startup calibration unavailable. Retrying with final settings.", 'BTRecordSync');
                bWaiting = false;
                bReadingSettings = false;
                bCalibrating = false;
                PendingActivity.Length = 0;
                ActivityOffset = 0;
                ActivityRevision = "";
                QueueMedals();
            }
            else if (bActivity)
                Pause("Activity batch failed. Run activity again to retry.");
            else if (bPulling)
            {
                if (ConnectionState == "checking")
                    ConnectionState = "no response";
                Pause("Pull failed. Check the record endpoint and server credentials.");
            }
            else
                Pause("Batch failed on" @ Current.BoardName @ "at row" @ Cursor);
        }
        return;
    }
    // Finish the outstanding request before live writes, then refetch any unacknowledged
    // pull page so a concurrent admin deletion cannot be undone by cached data.
    if (!bCalibrating && BT.RecordOutbox != none && BT.RecordOutbox.HasPending())
    {
        PendingPage = "";
        PageRow = 0;
        SetTimer(0.25, true);
        return;
    }
    if (Destination != Target() || !class'BTOnlineService'.static.IsConfigured())
    {
        Pause("Destination changed. Start again to confirm.");
        return;
    }
    if (bActivity)
    {
        SetTimer(0.1, true);
        SendActivity();
        return;
    }
    if (bVersions)
    {
        ScanVersion();
        return;
    }
    if (bPulling)
    {
        SetTimer(0.05, true);
        Pull();
        return;
    }
    SetTimer(0.25, true);
    for (budget = 0; budget < 8 && BoardIndex < BT.RDat.Rec.Length; ++budget)
    {
        stateNow.BoardName = BT.RDat.Rec[BoardIndex].TMN;
        stateNow.Rows = BT.RDat.Rec[BoardIndex].PSRL.Length;
        stateNow.LastRecord = BT.RDat.Rec[BoardIndex].LastRecordedAt;
        if (Cursor == 0 || stateNow != Current)
        {
            Current = stateNow;
            Cursor = 0;
            bIncomplete = false;
            i = FindBoard(Current.BoardName);
            if (i >= 0 && Completed[i] == Current)
            {
                ++BoardIndex;
                continue;
            }
            if (i >= 0)
                Completed.Remove(i, 1);
        }
        if (Cursor < Current.Rows)
        {
            SendBatch();
            return;
        }
        if (bIncomplete)
            ++Failed;
        else
        {
            Completed[Completed.Length] = Current;
            ++PendingWrites;
            if (PendingWrites >= 10)
            {
                SaveConfig();
                PendingWrites = 0;
            }
        }
        ++BoardIndex;
        Cursor = 0;
    }
    if (BoardIndex >= BT.RDat.Rec.Length)
        Pause("Scan finished.");
}

private final function PullResponse(int status)
{
    if (status == 200)
        ConnectionState = "reachable (HTTP 200)";
    else if (status > 0)
        ConnectionState = "HTTP" @ status;
    else
        ConnectionState = "no response";
}

private final function ReceiveChanges(string response)
{
    if (!bWaiting || !bPulling)
        return;
    bWaiting = false;
    if (response == "")
    {
        Pause("Empty change response.");
        return;
    }
    PendingPage = response;
    PageRow = 0;
}

private final function string DecodeField(string value)
{
    local int i, code;
    local string result;
    if (Len(value) % 4 != 0)
        return "";
    for (i = 0; i < Len(value); i += 4)
    {
        code = class'HttpUtil'.static.HexToDec(Mid(value, i, 4));
        if (code < 32)
            return "";
        result $= Chr(code);
    }
    return result;
}

// Index player IDs incrementally, avoiding a full player scan per downloaded row.
private final function IndexPlayers()
{
    local int i, bucket, limit;
    limit = Min(BT.PDat.Player.Length, NextPlayer.Length + 256);
    for (i = NextPlayer.Length; i < limit; ++i)
    {
        bucket = class'HttpUtil'.static.HexToDec(Left(BT.PDat.Player[i].PLID, 2)) & 255;
        NextPlayer[i] = PlayerHead[bucket];
        PlayerHead[bucket] = i + 1;
    }
}

private final function QueueMedals()
{
    if (!CanPublishVersions())
        return;
    if (MedalSync == none)
        MedalSync = Spawn(class'BTMedalSync', self);
    if (MedalSync == none)
        return;
    MedalSync.Start(BT, bForceMedals);
    bForceMedals = false;
}

final function bool CanSendMedals()
{
    return !bCalibrating && Destination == Target() && CanPublishVersions()
        && !BT.RecordOutbox.HasPending() && (!bRunning || bPulling);
}

private final function bool ApplyTargets(int board, string encoded)
{
    local array<string> parts;
    local int i, ms;
    local bool changed;

    if (encoded == "" || !BT.RDat.bGroupTargets) return true;
    if (encoded != "0")
    {
        Split(encoded, ":", parts);
        if (parts.Length != 6) return false;
        for (i = 0; i < parts.Length; ++i)
        {
            ms = int(parts[i]);
            if (ms <= 0 || ms > 604800000 || string(ms) != parts[i]) return false;
            if (i > 0 && ms > int(parts[i-1])) return false;
        }
    }
    changed = BT.RDat.Rec[board].GroupTargets.Length != parts.Length;
    for (i = 0; !changed && i < parts.Length; ++i)
        changed = BT.RDat.Rec[board].GroupTargets[i] != int(parts[i]);
    if (changed)
    {
        BT.RDat.Rec[board].GroupTargets.Length = parts.Length;
        for (i = 0; i < parts.Length; ++i)
            BT.RDat.Rec[board].GroupTargets[i] = int(parts[i]);
        if (parts.Length == 0) BT.RDat.SetMedalsInitialized(board, false);
        ++BT.MedalTarget.Revision;
        BT.RDatManager.MarkDirty();
        bNeedsSave = true;
    }
    return true;
}

static final function string ColoredName(string display, string profile)
{
    local array<string> parts;
    local int i, j, pos, start, dash;
    local string result, rgb;
    Split(profile, ":", parts);
    if (parts.Length < 2 || parts.Length > 33)
        return display;
    for (i = 1; i < parts.Length; ++i)
    {
        dash = InStr(parts[i], "-");
        if (dash < 1 || dash > 2 || !class'BTDiscordAuth'.static.IsDigits(Left(parts[i], dash)))
            return display;
        pos = int(Left(parts[i], dash));
        rgb = Mid(parts[i], dash + 1);
        if (pos < start || pos >= Len(display) || !class'BTDiscordAuth'.static.IsHex(rgb, 6))
            return display;
        result $= Mid(display, start, pos - start) $ Chr(27);
        // A zero channel would terminate an Unreal string.
        for (j = 0; j < 6; j += 2)
            result $= Chr(Max(1, class'HttpUtil'.static.HexToDec(Mid(rgb, j, 2))));
        start = pos;
    }
    return result $ Mid(display, start) $ Chr(27) $ Chr(255) $ Chr(255) $ Chr(255);
}

private final function ApplyProfile(int player, string display, string profile)
{
    local string country, colored;
    local bool changed;

    country = Left(profile, 2);
    if (BT.PDat.Player[player].IpCountry == "" && Len(country) == 2
        && InStr("ABCDEFGHIJKLMNOPQRSTUVWXYZ", Left(country, 1)) >= 0
        && InStr("ABCDEFGHIJKLMNOPQRSTUVWXYZ", Right(country, 1)) >= 0)
    {
        BT.PDat.Player[player].IpCountry = country;
        changed = true;
    }
    // Local logins store a trailing white reset, even for an uncolored name.
    if (InStr(BT.PDat.Player[player].PLNAME, Chr(27)) < 0
        && (BT.PDat.Player[player].PLNAME == display || BT.PDat.Player[player].LastPlayedAt == 0))
    {
        colored = ColoredName(display, profile);
        if (colored != display)
        {
            BT.PDat.Player[player].PLNAME = colored;
            changed = true;
        }
    }
    if (changed)
    {
        BT.PDatManager.MarkDirty();
        bNeedsSave = true;
    }
}

private final function string InstalledName(string boardName)
{
    local int i;
    if (!bHaveMaps)
    {
        BT.GetInstalledMaps(InstalledMaps);
        bHaveMaps = true;
    }
    for (i = 0; i < InstalledMaps.Length; ++i)
        if (InstalledMaps[i] ~= boardName) return InstalledMaps[i];
    return "";
}

private final function RefreshVoting()
{
    local BTServer_VotingHandler voting;
    voting = BTServer_VotingHandler(Level.Game.VotingHandler);
    if (voting != none)
        voting.InvalidateMapVoteCatalog(true);
}

private final function bool ApplyChange(string line)
{
    local array<string> fields;
    local int board, player, slot, ms, stamp, bucket, origin;
    local string boardName, guid, display, history, targets, profile;
    local bool removing, ranked, hasMedals;
    local int mask, retained;
    local BTServer_RecordsData.sSoloRecord run;

    Split(line, ",", fields);
    if (fields.Length >= 9 && Left(fields[fields.Length-1], 1) == "t")
    {
        targets = Mid(fields[fields.Length-1], 1);
        if (targets == "") return false;
        fields.Length = fields.Length - 1;
    }
    if (fields.Length >= 9 && Left(fields[fields.Length-1], 1) == "m")
    {
        mask = int(Mid(fields[fields.Length-1], 1));
        if (mask < 0 || mask > 63 || fields[fields.Length-1] != ("m" $ mask)) return false;
        hasMedals = true;
        fields.Length = fields.Length - 1;
    }
    if (fields.Length >= 9 && Left(fields[fields.Length-1], 1) == "p")
    {
        profile = Mid(fields[fields.Length-1], 1);
        fields.Length = fields.Length - 1;
    }
    if (fields.Length >= 9 && Len(fields[fields.Length - 1]) < 12 && Left(fields[fields.Length - 1], 1) == "f")
    {
        origin = int(Mid(fields[fields.Length - 1], 1));
        if (origin <= 0 || fields[fields.Length - 1] != ("f" $ origin))
            return false;
        fields.Length = fields.Length - 1;
    }
    if (fields.Length >= 9 && Left(fields[fields.Length - 1], 1) == "g")
    {
        history = Mid(fields[fields.Length - 1], 1);
        if (!class'BTDiscordAuth'.static.IsDigits(history) || Len(history) > 10)
            return false;
        fields.Length = fields.Length - 1;
    }
    // A previous best may already be superseded or deleted by the time we fetch it.
    if (fields.Length == 9 && !class'BTDiscordAuth'.static.IsHex(fields[8], 32))
        return false;
    if ((fields.Length == 8 || fields.Length == 9) && fields[0] == "2")
        return true;
    if ((fields.Length != 8 && fields.Length != 9) || (fields[0] != "0" && fields[0] != "1")
        || !class'BTDiscordAuth'.static.IsHex(fields[1], 32)
        || !class'BTDiscordAuth'.static.IsDigits(fields[2])
        || (fields[3] != "0" && fields[3] != "1")
        || !class'BTDiscordAuth'.static.IsDigits(fields[4]))
        return false;
    removing = fields[0] == "1";
    guid = fields[1];
    ms = int(fields[2]);
    stamp = int(fields[4]);
    boardName = DecodeField(fields[5]);
    display = DecodeField(fields[6]);
    if (ms <= 0 || ms > 604800000 || boardName == "" || display == ""
        || !(ModeFor(boardName) ~= DecodeField(fields[7])))
        return false;

    board = BT.RDat.FindRecord(boardName);
    bucket = class'HttpUtil'.static.HexToDec(Left(guid, 2));
    player = PlayerHead[bucket] - 1;
    while (player >= 0 && !(BT.PDat.Player[player].PLID ~= guid))
        player = NextPlayer[player] - 1;
    if (board >= 0 && !ApplyTargets(board, targets)) return false;
    if (removing && (board < 0 || player < 0))
        return true;
    if (player < 0)
    {
        player = BT.PDat.CreatePlayer(guid, stamp) - 1;
        BT.PDat.Player[player].PLNAME = display;
        IndexPlayers();
    }
    if (board < 0)
    {
        board = BT.RDat.CreateRecord(boardName, stamp);
        if (board < 0 || !ApplyTargets(board, targets)) return false;
        BT.RDat.Rec[board].bMapIsActive = InstalledName(boardName) != "";
        SettingsRevision = "";
    }
    if (!removing && profile != "")
        ApplyProfile(player, display, profile);
    slot = BT.RDat.FindRecordByPlayerIndex(board, player);
    if (removing)
    {
        if (slot >= 0 && BT.RDat.Rec[board].PSRL[slot].ForeignServerId == origin
            && (stamp == 0 || BT.RDat.Rec[board].PSRL[slot].RecordedAt == stamp)
            && Round(BT.RDat.Rec[board].PSRL[slot].SRT * 1000.0) == ms)
        {
            BT.RDat.PreserveAwards(board, slot, guid);
            if (BT.RDat.DeferredAwards.Length > 0)
                QueueMedals();
            if (!BT.DeletePlayerRecord(board, player, true))
                return false;
            bNeedsSave = true;
        }
        return true;
    }
    if (slot >= 0 && Round(BT.RDat.Rec[board].PSRL[slot].SRT * 1000.0) <= ms)
    {
        if (hasMedals)
            BT.RDat.Rec[board].PSRL[slot].SyncedMedals = byte(mask);
        if (hasMedals && BT.Medals.MergeEarned(board, slot, mask))
        {
            ++BT.MedalTarget.Revision;
            BT.UpdateLevelReplicationState(board);
            bNeedsSave = true;
        }
        // A replay can become available after we have already applied the PB.
        if (history != "" && BT.GhostSync != none
            && BT.RDat.Rec[board].PSRL[slot].ForeignServerId == origin
            && Round(BT.RDat.Rec[board].PSRL[slot].SRT * 1000.0) == ms
            && BT.RDat.Rec[board].PSRL[slot].RecordedAt == stamp)
            BT.GhostSync.QueueRestore(history, boardName, guid, ms, stamp);
        return true;
    }

    ranked = BT.RDat.IsRankedMap(board);
    if (slot >= 0)
    {
        retained = class'BTServer_RecordsData'.static.GetEarnedMedalMask(BT.RDat.Rec[board].PSRL[slot].Flags);
        BT.DeletePlayerRecord(board, player, true);
    }
    run.ForeignServerId = origin;
    run.PLs = player + 1;
    run.SRT = float(ms) / 1000.0;
    run.RecordedAt = stamp;
    if (fields.Length == 9)
        run.MapVersion = BT.RDat.InternVersion(board, fields[8]);
    run.Flags = int(fields[3]);
    run.SyncedMedals = byte(mask);
    run.CheckpointUses = -1;
    slot = BT.RDat.OpenRecordSlot(BT.RDat.Rec[board].PSRL, run.SRT);
    BT.RDat.Rec[board].PSRL[slot] = run;
    BT.RDat.Rec[board].LastRecordedAt = Max(stamp, BT.RDat.Rec[board].LastRecordedAt);
    BT.PDat.AppendCachedRecord(player, board, slot);
    if (history != "" && BT.GhostSync != none)
        BT.GhostSync.QueueRestore(history, boardName, guid, ms, stamp);
    BT.RDat.RankingsDataStamp = "";
    BT.RDatManager.MarkDirty();
    if (BT.Ranks != none)
        BT.Ranks.RecordChanged(board, slot, -1);
    else
        BT.RDat.SetPendingRankPoints(board, true);
    BT.Medals.MergeEarned(board, slot, retained | mask);
    if (!hasMedals)
        BT.Medals.AwardPersonalBest(board, slot, ranked);
    ++BT.MedalTarget.Revision;
    BT.UpdateLevelReplicationState(board);
    bNeedsSave = true;
    return true;
}

private final function int ActivateBoard(string boardName)
{
    local int board;
    board = BT.RDat.FindRecord(boardName);
    if (board < 0)
    {
        board = BT.RDat.CreateRecord(boardName, int(LastSyncAt));
        bNeedsSave = true;
    }
    if (!BT.RDat.Rec[board].bMapIsActive)
    {
        BT.RDat.Rec[board].bMapIsActive = true;
        if (BT.Ranks != none && BT.RDat.Rec[board].PSRL.Length > 0)
            BT.Ranks.MapRecordsImported(board);
        bNeedsSave = true;
    }
    return board;
}

// The feed is ordered by parent. Hash at most one installed package per tick.
private final function ApplyHub()
{
    local int i, j, board, child, hubStart;
    local string hubName, fileName, digest;

    hubStart = HubCursor;
    hubName = PendingLinks[hubStart].HubName;
    while (HubCursor < PendingLinks.Length && PendingLinks[HubCursor].HubName ~= hubName)
        ++HubCursor;
    if (hubName ~= BT.CurrentMapName || hubName ~= BT.PhysicalMapName)
        return;
    fileName = InstalledName(hubName);
    if (fileName == "") return;
    digest = BT.ReadMapMD5(fileName);
    board = -1;
    for (i = hubStart; i < HubCursor; ++i)
    {
        if (!(PendingLinks[i].Digest ~= digest)) continue;
        if (board < 0)
        {
            board = ActivateBoard(hubName);
            if (!(BT.RDat.VersionHash(board, BT.RDat.Rec[board].LastMapVersion) ~= digest))
            {
                // Missing version metadata can belong to a locally learned legacy hub.
                if (BT.RDat.Rec[board].LastMapVersion != 0)
                    BT.RDat.Rec[board].SubLevels.Length = 0;
                BT.RDat.Rec[board].LastMapVersion = BT.RDat.InternVersion(board, digest);
                bNeedsSave = true;
            }
        }
        child = ActivateBoard(PendingLinks[i].ChildName);
        if (child == board) continue;
        for (j = 0; j < BT.RDat.Rec[board].SubLevels.Length; ++j)
            if (BT.RDat.Rec[board].SubLevels[j] == child) break;
        if (j == BT.RDat.Rec[board].SubLevels.Length)
        {
            BT.RDat.Rec[board].SubLevels[j] = child;
            bNeedsSave = true;
        }
    }
    if (board >= 0 && bNeedsSave)
    {
        BT.RDat.RankingsDataStamp = "";
        BT.RDatManager.MarkDirty();
        ++BT.MedalTarget.Revision;
    }
}

private final function SetRatingSample(int board, string sample)
{
    if (BT.RDat.Rec[board].GroupRatingSample == sample) {
        return;
    }
    BT.RDat.Rec[board].GroupRatingSample = sample;
    BT.RDat.SetPendingRankPoints(board, true);
    BT.RDat.RankingsDataStamp = "";
    if (BT.Ranks != none) {
        BT.Ranks.MapRecordsImported(board);
    }
}

private final function ResetRatings()
{
    local int i;

    for (i = 0; i < BT.RDat.Rec.Length; ++i) {
        BT.RDat.Rec[i].GroupRuns.Length = 0;
        BT.RDat.Rec[i].PendingGroupRuns.Length = 0;
        BT.RDat.Rec[i].bPendingGroupRuns = false;
        SetRatingSample(i, "");
    }
    BT.PDat.GroupActivityRevision = "";
    BT.PDat.GroupActivity.Length = 0;
    BT.PDat.GroupDates.Length = 0;
    BT.PDat.RankingsDataStamp = "";
    BT.PDatManager.MarkDirty();
    BT.RDat.PendingCalibrations.Length = 0;
    BT.RDat.RatingCursor = "";
    BT.RDat.RosterCursor = "";
    BT.RDat.bRosterReady = false;
    BT.RDat.bRosterDirty = false;
    BT.RDatManager.MarkDirty();
}

private final function bool ValidRatingSample(string sample)
{
    local array<string> times;
    local int i, ms, previous;

    if (sample == "0") {
        return true;
    }
    Split(sample, ":", times);
    if (times.Length < 5 || times.Length > 15) {
        return false;
    }
    for (i = 0; i < times.Length; ++i) {
        ms = int(times[i]);
        if (ms < 1 || ms < previous || ms > 604800000 || string(ms) != times[i]) {
            return false;
        }
        previous = ms;
    }
    return true;
}

// Only commit a complete roster. Dates from other servers must never be
// written to LastPlayedAt, which is the source for this server's backfill.
private final function bool ReadGroupActivity(out array<string> fields)
{
    local int i, days, next;
    local BTServer_PlayersData.GroupVisit visit;

    if (!BT.RDat.bUseGroupRankings || fields.Length < 4 || !class'BTDiscordAuth'.static.IsHex(fields[1], 64)
        || !class'BTDiscordAuth'.static.IsDigits(fields[2]) || Len(fields[2]) > 6
        || !class'BTDiscordAuth'.static.IsDigits(fields[3]) || Len(fields[3]) > 9) {
        return false;
    }
    days = int(fields[2]);
    next = int(fields[3]);
    if (fields[1] != ActivityRevision) {
        ActivityRevision = fields[1];
        ActivityOffset = 0;
        PendingActivity.Length = 0;
    }
    if (next != 0 && (next <= ActivityOffset || next != ActivityOffset + fields.Length - 4)) {
        return false;
    }
    for (i = 4; i < fields.Length; ++i) {
        visit.Guid = Left(fields[i], 32);
        visit.Stamp = int(Mid(fields[i], 33));
        if (!class'BTDiscordAuth'.static.IsHex(visit.Guid, 32) || visit.Stamp <= 0
            || fields[i] != (visit.Guid $ ":" $ visit.Stamp)) {
            return false;
        }
        PendingActivity[PendingActivity.Length] = visit;
    }
    ActivityOffset = next;
    if (next != 0) {
        return true;
    }

    BT.PDat.GroupActivity = PendingActivity;
    BT.PDat.IndexGroupActivity();
    BT.PDat.GroupInactivityDays = days;
    BT.PDat.GroupActivityRevision = ActivityRevision;
    BT.PDat.GroupActivityPlayers = BT.PDat.Player.Length;
    BT.PDat.RankingsDataStamp = "";
    BT.PDatManager.MarkDirty();
    if (BT.Ranks != none) {
        BT.Ranks.GroupActivityChanged();
    }
    if (bPulling) {
        bNeedsSave = true;
        return true;
    }
    if (!BT.SavePlayers()) {
        BT.PDat.GroupActivityRevision = "";
        Pause("Could not save group activity.");
    }
    return true;
}

private final function bool ReadRatings(out array<string> fields)
{
    local array<string> row, samples, names;
    local array<int> boards;
    local int i;
    local string boardName, ratingCursor;

    ratingCursor = fields[1];
    if (fields.Length < 3 || Mid(ratingCursor, 64, 1) != ":" || !class'BTDiscordAuth'.static.IsHex(Left(ratingCursor, 64), 64)
        || !class'BTDiscordAuth'.static.IsDigits(Mid(ratingCursor, 65)) || ratingCursor == BT.RDat.RatingCursor) {
        return false;
    }
    for (i = 2; i < fields.Length; ++i) {
        row.Length = 0;
        Split(fields[i], ",", row);
        if (row.Length != 3 || !ValidRatingSample(row[2])) {
            return false;
        }
        boardName = DecodeField(row[0]);
        if (boardName == "" || DecodeField(row[1]) == "") {
            return false;
        }
        boards[i] = -1;
        if (ModeFor(boardName) ~= DecodeField(row[1])) {
            names[i] = boardName;
            boards[i] = BT.RDat.FindRecord(boardName);
        }
        samples[i] = row[2];
    }

    if (Left(ratingCursor, 64) != Left(BT.RDat.RatingCursor, 64)) {
        ResetRatings();
    }
    for (i = 2; i < fields.Length; ++i) {
        if (boards[i] >= 0) {
            SetRatingSample(boards[i], samples[i]);
        } else if (i < names.Length && names[i] != "") {
            BT.RDat.CacheCalibration(names[i], samples[i]);
        }
    }
    BT.RDat.RatingCursor = ratingCursor;
    BT.RDatManager.MarkDirty();
    bNeedsSave = true;
    return true;
}

// The durable cursor only advances after a complete board. Interrupted pages
// can be replayed without publishing a partial leaderboard or modifying PSRL.
private final function bool ReadRoster(out array<string> fields)
{
    local int i, board, start, offset, player, bucket;
    local array<string> parts, pageParts;
    local BTServer_RecordsData.GroupRun run;
    local string nameText;

    Split(fields[1], ":", pageParts);
    if (pageParts.Length != 3 || !class'BTDiscordAuth'.static.IsHex(pageParts[0], 64)
        || pageParts[0] != Left(BT.RDat.RatingCursor, 64)
        || !class'BTDiscordAuth'.static.IsDigits(pageParts[1]) || !class'BTDiscordAuth'.static.IsDigits(pageParts[2])) {
        return false;
    }
    if (fields[0] == "rosterEnd") {
        if (fields.Length != 2 || fields[1] != BT.RDat.RosterCursor) {
            return false;
        }
        bRosterDone = true;
        if (!BT.RDat.bRosterDirty) {
            return true;
        }
        if (BT.Ranks != none && BT.Ranks.IsUpdating()) {
            bRosterDone = false;
            return true;
        }
        for (i = 0; i < BT.RDat.Rec.Length; ++i) {
            if (BT.RDat.Rec[i].bPendingGroupRuns) {
                BT.RDat.Rec[i].GroupRuns = BT.RDat.Rec[i].PendingGroupRuns;
                BT.RDat.Rec[i].PendingGroupRuns.Length = 0;
                BT.RDat.Rec[i].bPendingGroupRuns = false;
            }
        }
        BT.RDat.bRosterReady = true;
        BT.RDat.bRosterDirty = false;
        BT.RDat.RankingsDataStamp = "";
        BT.RDatManager.MarkDirty();
        if (BT.Ranks != none) {
            BT.Ranks.CalcTopLists();
        }
        bNeedsSave = true;
        Log("Group leaderboards reconciled.", 'BTRecordSync');
        return true;
    }
    if (fields.Length < 5 || !class'BTDiscordAuth'.static.IsDigits(fields[4]) || fields[1] == RosterPage) {
        return false;
    }
    nameText = DecodeField(fields[2]);
    start = int(fields[4]);
    offset = int(pageParts[2]);
    if (nameText == "" || (start > 0 && (start != RosterRows.Length
        || RosterPage != (pageParts[0] $ ":" $ pageParts[1] $ ":" $ start)))
        || (offset != 0 && (offset <= start || offset != start + fields.Length - 5))) {
        return false;
    }
    if (start == 0) {
        RosterRows.Length = 0;
    }
    board = BT.RDat.FindRecord(nameText);
    if (board < 0 && fields.Length > 5 && ModeFor(nameText) ~= fields[3]) {
        // Reconcile missing boards without requiring a local installation.
        board = BT.RDat.CreateRecord(nameText, int(LastSyncAt));
        if (board < 0) {
            return false;
        }
        BT.RDat.Rec[board].bMapIsActive = InstalledName(nameText) != "";
        SettingsRevision = "";
    }
    if (board >= 0 && ModeFor(nameText) ~= fields[3]) {
        for (i = 5; i < fields.Length; ++i) {
            parts.Length = 0;
            Split(fields[i], ":", parts);
            if (parts.Length != 5 || !class'BTDiscordAuth'.static.IsHex(parts[0], 32)) {
                return false;
            }
            bucket = class'HttpUtil'.static.HexToDec(Left(parts[0], 2));
            player = PlayerHead[bucket] - 1;
            while (player >= 0 && !(BT.PDat.Player[player].PLID ~= parts[0])) {
                player = NextPlayer[player] - 1;
            }
            if (player < 0) {
                Log("Group player missing on" @ nameText @ "- sync records before retrying.", 'BTRecordSync');
                return false;
            }
            run.PlayerId = player + 1;
            run.Millis = int(parts[1]);
            run.Hundredths = int(parts[2]);
            run.Stamp = int(parts[3]);
            run.ServerPlayerId = int(parts[4]);
            if (run.Millis < 1 || run.Millis > 604800000 || run.Hundredths < -1 || run.ServerPlayerId < 1
                || string(run.Millis) != parts[1] || string(run.Hundredths) != parts[2]
                || string(run.Stamp) != parts[3] || string(run.ServerPlayerId) != parts[4]
                || (RosterRows.Length > 0 && run.Millis < RosterRows[RosterRows.Length - 1].Millis)) {
                return false;
            }
            RosterRows[RosterRows.Length] = run;
        }
        if (offset == 0) {
            BT.RDat.Rec[board].PendingGroupRuns = RosterRows;
            BT.RDat.Rec[board].bPendingGroupRuns = true;
        }
    } else {
        RosterRows.Length = start + fields.Length - 5;
    }
    RosterPage = fields[1];
    if (offset == 0) {
        BT.RDat.RosterCursor = RosterPage;
        BT.RDat.bRosterDirty = true;
        BT.RDatManager.MarkDirty();
    }
    return true;
}

// Stage a whole group snapshot before replacing any effective settings.
private final function bool ReadSettings()
{
    local array<string> fields, row;
    local int i, tier;
    local BoardOverride policy;
    local string boardName;
    local HubLink link;

    Split(PendingPage, "|", fields);
    PendingPage = "";
    if (fields.Length >= 2 && fields[0] == "active") {
        return ReadGroupActivity(fields);
    }
    if (BT.RDat.bUseGroupRankings && fields.Length >= 2 && fields[0] == "ratings") {
        return ReadRatings(fields);
    }
    if (BT.RDat.bUseGroupRankings && !bCalibrating && fields.Length >= 2
        && (fields[0] == "roster" || fields[0] == "rosterEnd")) {
        return ReadRoster(fields);
    }
    if (fields.Length < 2 || Len(fields[1]) != 64)
        return false;
    if (bCalibrating && (fields[0] == "settings" || fields[0] == "ready" || fields[0] == "unchanged"))
    {
        // Fetch the complete settings/hub revision after the pull creates any missing boards.
        bCalibrating = false;
        bReadingSettings = false;
        bStartupCalibrated = true;
        Log("Startup group calibration complete.", 'BTRecordSync');
        QueueMedals();
        return true;
    }
    if (fields[0] == "unchanged" && fields[1] == SettingsRevision && SettingsCursor == "")
    {
        Pause("Pull complete.");
        return true;
    }
    if (fields[0] == "restart")
    {
        Pause("Group settings changed during pull. Retrying.");
        return true;
    }
    if (PendingRevision != "" && PendingRevision != fields[1])
        return false;
    PendingRevision = fields[1];
    if (fields[0] == "settings")
    {
        if (fields.Length < 4 || !class'BTDiscordAuth'.static.IsDigits(fields[2])
            || int(fields[2]) <= int(SettingsCursor))
            return false;
        SettingsCursor = fields[2];
        for (i = 3; i < fields.Length; ++i)
        {
            row.Length = 0;
            Split(fields[i], ",", row);
            if (row.Length == 4 && row[0] == "h")
            {
                link.HubName = DecodeField(row[1]);
                link.Digest = row[2];
                link.ChildName = DecodeField(row[3]);
                if (!class'BTDiscordAuth'.static.IsHex(link.Digest, 32)
                    || ModeFor(link.HubName) != "Solo" || ModeFor(link.ChildName) != "Solo"
                    || link.HubName ~= link.ChildName)
                    return false;
                PendingLinks[PendingLinks.Length] = link;
                continue;
            }
            if (row.Length != 4 || (row[2] != "0" && row[2] != "1")
                || (row[3] != "-1" && !class'BTDiscordAuth'.static.IsDigits(row[3])))
                return false;
            boardName = DecodeField(row[0]);
            tier = int(row[3]);
            if (boardName == "" || !(ModeFor(boardName) ~= DecodeField(row[1])) || tier < -1 || tier > 1200)
                return false;
            // The matching board may only be created when its hub is verified.
            policy.BoardName = boardName;
            policy.Unranked = byte(row[2] == "0");
            policy.TierPlusOne = tier + 1;
            PendingOverrides[PendingOverrides.Length] = policy;
        }
        return true;
    }
    if (fields[0] != "ready" || fields.Length != 2)
        return false;
    bApplyingHubs = true;
    return true;
}

private final function ApplySettings(int board)
{
    local float previousTier;
    local bool wasRanked, changed;
    local BTServer_VotingHandler voting;

    previousTier = BT.RDat.EffectiveTier(board);
    wasRanked = BT.RDat.IsRankedMap(board);
    if (board < PendingTiers.Length)
    {
        changed = BT.RDat.Rec[board].GroupTierPlusOne != PendingTiers[board]
            || BT.RDat.Rec[board].bGroupUnranked != (PendingUnranked[board] != 0);
        BT.RDat.Rec[board].GroupTierPlusOne = PendingTiers[board];
        BT.RDat.Rec[board].bGroupUnranked = PendingUnranked[board] != 0;
    }
    else
    {
        changed = BT.RDat.Rec[board].GroupTierPlusOne != 0 || BT.RDat.Rec[board].bGroupUnranked;
        BT.RDat.Rec[board].GroupTierPlusOne = 0;
        BT.RDat.Rec[board].bGroupUnranked = false;
    }
    if (changed)
    {
        BT.RDatManager.MarkDirty();
        bNeedsSave = true;
    }
    if (previousTier != BT.RDat.EffectiveTier(board))
    {
        voting = BTServer_VotingHandler(Level.Game.VotingHandler);
        if (voting != none)
            voting.NotifyMapVoteTierChanged(board, previousTier);
    }
    if (wasRanked != BT.RDat.IsRankedMap(board) && BT.Ranks != none)
        BT.Ranks.MapRecordsImported(board);
    if (wasRanked != BT.RDat.IsRankedMap(board) || previousTier != BT.RDat.EffectiveTier(board))
    {
        ++BT.MedalTarget.Revision;
        BT.UpdateLevelReplicationState(board);
    }
}

private final function Pull()
{
    local array<string> fields;
    local string key;
    local int limit, first, board, i;
    local bool finishing, flushing, rosterReply;

    if (bApplyingHubs)
    {
        if (HubCursor < PendingLinks.Length)
        {
            ApplyHub();
            return;
        }
        if (class'BTOnlineService'.default.bSyncMapSettings)
        {
            for (i = 0; i < PendingOverrides.Length; ++i)
            {
                board = BT.RDat.FindRecord(PendingOverrides[i].BoardName);
                if (board < 0) continue;
                PendingUnranked[board] = PendingOverrides[i].Unranked;
                PendingTiers[board] = PendingOverrides[i].TierPlusOne;
            }
            for (board = 0; board < BT.RDat.Rec.Length; ++board)
                ApplySettings(board);
        }
        if (bNeedsSave)
        {
            if (!BT.SavePlayers() || !BT.SaveRecords())
            {
                Pause("Could not save pulled group data.");
                return;
            }
            bNeedsSave = false;
            RefreshVoting();
        }
        SettingsRevision = PendingRevision;
        Pause("Pull complete.");
        return;
    }
    if (bReadingSettings && PendingPage != "")
    {
        rosterReply = Left(PendingPage, 7) == "roster|" || Left(PendingPage, 10) == "rosterEnd|";
        if (!ReadSettings()) {
            Pause(Eval(rosterReply, "Group leaderboard incomplete. Keeping previous standings.", "Invalid group map settings."));
        }
        return;
    }
    if (!bReadingSettings && NextPlayer.Length < BT.PDat.Player.Length)
    {
        IndexPlayers();
        return;
    }
    if (PendingPage != "")
    {
        Split(PendingPage, "|", fields);
        if (fields.Length < 3 || !class'BTDiscordAuth'.static.IsDigits(fields[1])
            || !class'BTDiscordAuth'.static.IsDigits(fields[2]))
        {
            Pause("Invalid change feed response.");
            return;
        }
        if (fields[0] == "incremental")
        {
            if (fields.Length != 3 || fields[2] != "0" || ReadAhead != "" || BufferedPages != 0)
            {
                Pause("Invalid snapshot handoff.");
                return;
            }
            Log("Snapshot saved. Pulling changes after" @ fields[1], 'BTRecordSync');
            LastCursor = fields[1];
            bSnapshot = false;
            bStartSnapshot = false;
            Ack = "0";
            PendingPage = "";
            return;
        }
        if (fields[0] == "snapshot")
        {
            if (!bSnapshot)
                Log("Receiving current group personal bests.", 'BTRecordSync');
            bSnapshot = true;
            bStartSnapshot = false;
            // Reuse the durable batch and flush path, including equal-time profile repairs.
            fields[0] = "batch";
            bNeedsSave = true;
            BT.RDatManager.MarkDirty();
            BT.PDatManager.MarkDirty();
        }
        else if (bSnapshot && fields[0] != "flush")
        {
            Pause("Unexpected snapshot response.");
            return;
        }
        else if (bStartSnapshot)
        {
            Pause("Snapshot unavailable. Update the Trials backend first.");
            return;
        }
        finishing = fields[0] == "complete";
        flushing = fields[0] == "flush";
        if (flushing && (fields.Length != 3 || fields[2] != "0" || ReadAhead == "" || fields[1] != ReadAhead))
        {
            Pause("Unexpected pull checkpoint.");
            return;
        }
        if ((fields[0] == "batch" || fields[0] == "changes")
            && (fields[1] == ReadAhead || fields[1] == Ack || fields[1] == "0"))
        {
            Pause("Pull cursor failed to advance at" @ fields[1]);
            return;
        }
        first = 3;
        if (finishing && fields.Length > 3)
        {
            if (!class'BTDiscordAuth'.static.IsDigits(fields[3]) || Len(fields[3]) > 10)
            {
                Pause("Invalid ghost checkpoint.");
                return;
            }
            first = 4;
        }
        else if (!finishing && !flushing && ((fields[0] != "changes" && fields[0] != "batch") || int(fields[2]) != fields.Length - 3 || fields.Length <= 3))
        {
            Pause("Incomplete change page.");
            return;
        }
        limit = Min(PageRow + 4, fields.Length - first);
        while (PageRow < limit)
        {
            if (!ApplyChange(fields[PageRow + first]))
            {
                Pause("Invalid record or mode mismatch at page" @ fields[1] @ "row" @ PageRow);
                return;
            }
            ++PageRow;
        }
        if (PageRow < fields.Length - first)
            return;
        // Keep reading ahead while the backend offers pages. Persist only when
        // the offer is exhausted, before acknowledging its cursor.
        if (fields[0] == "batch" && bNeedsSave)
        {
            ++BufferedPages;
            ReadAhead = fields[1];
            Ack = "0";
        }
        else
        {
            if (bNeedsSave)
            {
                if (!BT.SavePlayers() || !BT.SaveRecords())
                {
                    Pause("Could not save pulled records.");
                    return;
                }
                Log(Eval(bSnapshot, "Saved snapshot through position", "Saved pull through change") @ fields[1] @ "after" @ Max(1, BufferedPages) @ "pages.", 'BTRecordSync');
                bNeedsSave = false;
                RefreshVoting();
            }
            if (BT.GhostSync != none)
                BT.GhostSync.CommitRestores();
            Ack = fields[1];
            ReadAhead = "";
            BufferedPages = 0;
        }
        if (finishing)
        {
            LastCursor = fields[1];
            LastSyncAt = fields[2];
            if (first == 4)
                RepairCursor = fields[3];
            if (BT.RDat.bGroupTargets)
            {
                bReadingSettings = true;
                PendingPage = "";
                return;
            }
            Pause("Pull complete.");
            return;
        }
        PendingPage = "";
    }
    key = class'BTOnlineService'.default.RecordServerKey;
    if (key == "")
        key = ServerName();
    if (Ack == "")
        Ack = "0";
    Request = Spawn(class'BTDiscordRecordNotifier', self);
    if (Request == none)
    {
        Pause("Cannot request changes.");
        return;
    }
    bWaiting = true;
    ConnectionState = "checking";
    Request.OnPullResponse = PullResponse;
    Request.OnChanges = ReceiveChanges;
    if (bReadingSettings)
    {
        key = class'BTOnlineService'.static.EncodeField(key, 128);
        if (SettingsCursor == "")
        {
            key $= "&settings=0";
            if (BT.RDat.bUseGroupRankings) {
                if (ActivityOffset > 0) {
                    key $= "&active=" $ ActivityRevision $ "%3A" $ ActivityOffset;
                } else {
                    if (BT.RDat.RatingCursor == "") {
                        key $= "&ratings=0";
                    } else {
                        key $= "&ratings=" $ class'BTOnlineService'.static.EncodeField(BT.RDat.RatingCursor, 80);
                    }
                    if (BT.PDat.GroupActivityRevision == "" || BT.PDat.GroupActivityPlayers != BT.PDat.Player.Length) {
                        key $= "&active=0";
                    } else {
                        key $= "&active=" $ BT.PDat.GroupActivityRevision;
                    }
                }
            }
            if (BT.RDat.bUseGroupRankings && !bCalibrating && !bRosterDone) {
                if (RosterPage == "") {
                    RosterPage = BT.RDat.RosterCursor;
                }
                if (RosterPage == "") {
                    key $= "&roster=0";
                } else {
                    key $= "&roster=" $ class'BTOnlineService'.static.EncodeField(RosterPage, 90);
                }
            }
            if (SettingsRevision != "")
                key $= "&revision=" $ SettingsRevision;
        }
        else
            key $= "&settings=" $ SettingsCursor $ "&revision=" $ PendingRevision;
        // The loopback transport can append CRLF to the final field. Keep cursors internal.
        Request.Begin("kind=pull&hubs=1&server_key=" $ key $ "&groups=1", -1);
        return;
    }
    if (BT.GhostSync != none && BT.GhostSync.CanRestore())
    {
        key = class'BTOnlineService'.static.EncodeField(key, 128) $ "&ghosts=1";
        if (BT.GhostSync.Restores.Length == 0)
        {
            if (RepairCursor == "")
                RepairCursor = "0";
            key $= "&repair=" $ RepairCursor;
        }
    }
    else
        key = class'BTOnlineService'.static.EncodeField(key, 128);
    if (ReadAhead != "")
        key $= "&after=" $ ReadAhead;
    else
        key $= "&after=0";
    if (CanPublishVersions())
    {
        if (bSnapshot)
            key $= "&snapshot=page";
        else if (bStartSnapshot)
            key $= "&snapshot=start";
        else if (LastCursor == "")
            key $= "&snapshot=bootstrap";
        else
            key $= "&snapshot=auto";
    }
    if (bReplayFeed)
    {
        key $= "&replay_medals=1";
        bReplayFeed = false;
    }
    Request.Begin("kind=pull&groups=1&profiles=1&medals=1&targets=1&versions=1&server_key=" $ key $ "&ack=" $ Ack, -1);
}

event Destroyed()
{
    if (MedalSync != none)
        MedalSync.Destroy();
    if (bRunning && !bScheduled)
        SaveConfig();
    if (Request != none)
        Request.Destroy();
    super.Destroyed();
}

defaultproperties
{
    RemoteRole=ROLE_None
}
