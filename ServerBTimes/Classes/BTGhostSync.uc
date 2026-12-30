// Live submissions and manual archive/restore share one native transfer worker.
class BTGhostSync extends Info config(BTGhostSync);

struct RestoreItem
{
    var string History, BoardName, Guid;
    var int Millis, Stamp;
};

var config array<RestoreItem> Restores;
// Keep the recovery intent until the record package contains the new ghost link.
var config array<RestoreItem> AwaitingSave;
var config string RestoreDestination;
var private bool bRestoring, bNewRestores;
var config array<string> Pending;
var config string Destination;
var private bool bSending, bPaused;
var private int RetryDelay, TransferFailures;

var private BTHttpsBridge Bridge;
var private int Handle;
var private string LastStatus;
var private PlayerController Requester;

event PostBeginPlay()
{
    local int i;
    for (i = 0; i < AwaitingSave.Length; ++i)
        Restores[Restores.Length] = AwaitingSave[i];
    AwaitingSave.Length = 0;
    if (Pending.Length > 0 || Restores.Length > 0)
        SetTimer(3.0, false);
}

final function RecordsSaved()
{
    if (AwaitingSave.Length == 0)
        return;
    AwaitingSave.Length = 0;
    SaveConfig();
}

private final function string Target()
{
    return class'BTOnlineService'.static.GetHost() $ "|" $ class'BTOnlineService'.default.RecordServerKey;
}

private final function bool CanSubmit()
{
    return class'BTOnlineService'.default.bSubmitRecords && class'BTOnlineService'.default.bUploadGhosts
        && class'BTOnlineService'.static.CanTransferGhosts()
        && class'BTOnlineService'.default.RecordServerKey != "";
}

final function bool CanRestore()
{
    return class'BTOnlineService'.default.bDownloadGhosts && class'BTOnlineService'.static.CanTransferGhosts()
        && class'BTOnlineService'.default.RecordServerKey != ""
        && (Restores.Length == 0 || RestoreDestination == Target());
}

final function QueueRestore(string history, string boardName, string guid, int ms, int stamp)
{
    local int i;
    local RestoreItem item;
    if (!CanRestore())
        return;
    if (Restores.Length == 0)
        RestoreDestination = Target();
    for (i = Restores.Length - 1; i >= 0; --i)
        if (Restores[i].History == history)
            return;
    item.History = history;
    item.BoardName = boardName;
    item.Guid = guid;
    item.Millis = ms;
    item.Stamp = stamp;
    Restores[Restores.Length] = item;
    bNewRestores = true;
}

// Checkpoint the page before the record feed advances its acknowledgement.
final function CommitRestores()
{
    if (!bNewRestores)
        return;
    bNewRestores = false;
    SaveConfig();
    if (Handle == 0 && !bPaused)
        SetTimer(0.1, false);
}

private final function bool CurrentRun(out int board, out int slot, out string fileName)
{
    local MutBestTimes bt;
    local int player;
    local RestoreItem item;
    bt = MutBestTimes(Owner);
    item = Restores[0];
    board = bt.RDat.FindRecord(item.BoardName);
    player = bt.FindPlayerIndex(item.Guid);
    if (board < 0 || player < 0)
        return false;
    slot = bt.RDat.FindRecordByPlayerIndex(board, player);
    if (slot < 0 || Round(bt.RDat.Rec[board].PSRL[slot].SRT * 1000.0) != item.Millis
        || bt.RDat.Rec[board].PSRL[slot].RecordedAt != item.Stamp)
        return false;
    fileName = class'BTGhostManager'.static.DownloadPackage(item.History, item.Guid) $ ".uvx";
    return true;
}

private final function CompleteRestore(string reply)
{
    local MutBestTimes bt;
    local int board, slot;
    local string fileName;
    bt = MutBestTimes(Owner);
    if ((reply == "restored" || reply == "present") && CurrentRun(board, slot, fileName))
    {
        if ((bt.RDat.Rec[board].PSRL[slot].Flags & 8) == 0
            || bt.RDat.Rec[board].PSRL[slot].GhostHistory != Restores[0].History)
        {
            AwaitingSave[AwaitingSave.Length] = Restores[0];
            bt.RDat.Rec[board].PSRL[slot].GhostHistory = Restores[0].History;
            bt.RDat.Rec[board].PSRL[slot].Flags = bt.RDat.Rec[board].PSRL[slot].Flags | 8;
            bt.RDatManager.MarkDirty();
            bt.RefreshRecentRecordGhost(board, slot);
            bt.UpdateLevelReplicationState(board);
        }
        if (bt.GhostManager != none)
            bt.GhostManager.OnGhostRestored(board, slot);
    }
    LastStatus = "Ghost" @ reply @ "for" @ Restores[0].BoardName @ "history" @ Restores[0].History;
    Restores.Remove(0, 1);
    RetryDelay = 0;
    SaveConfig();
    Finish(LastStatus);
}

private final function StartRestore()
{
    local int board, slot;
    local string fileName;
    if (Restores.Length == 0 || !CanRestore())
        return;
    if (!CurrentRun(board, slot, fileName))
    {
        CompleteRestore("superseded");
        return;
    }
    bRestoring = true;
    Handle = StartRequest("restore|" $ Restores[0].History $ "|" $ fileName $ Eval(CanSubmit(), "|archive", ""));
    if (Handle == 0)
    {
        Retry("Cannot start ghost restore.");
        return;
    }
    LastStatus = "Checking ghost for" @ Restores[0].BoardName;
    SetTimer(0.25, true);
}

private final function int StartRequest(string action)
{
    if (Bridge == none)
        Bridge = class'BTHttpsBridge'.static.Create();
    if (Bridge == none)
        return 0;
    return Bridge.BeginRequest(class'BTOnlineService'.static.GetHost() $ "/ghost", action,
        class'BTOnlineService'.static.GetApiKey());
}

final function QueueSaved(string recordEvent, string fileName)
{
    local int staging;
    local string item;

    if (!CanSubmit())
        return;
    if (Pending.Length == 0)
        Destination = Target();
    if (Destination != Target())
    {
        Log("Ghost destination changed. Check BTGhostSync.ini before resuming.", 'BTGhostSync');
        return;
    }
    item = recordEvent $ "|" $ fileName;
    MutBestTimes(Owner).TrackWork('StageGhost');
    staging = StartRequest("stage|" $ item);
    if (staging == 0 || Bridge.PollRequest(staging) != "staged")
    {
        Log("Could not stage" @ fileName @ "Check bridge version and Saves permissions.", 'BTGhostSync');
        return;
    }
    Pending[Pending.Length] = item;
    SaveConfig();
    if (!bPaused && Handle == 0 && Pending.Length == 1)
        SetTimer(0.25, false);
}

private final function Retry(string reason)
{
    Handle = 0;
    bSending = false;
    // A single unreachable or incompatible package must not starve later PBs.
    if (bRestoring)
    {
        bRestoring = false;
        if (Restores.Length > 1)
        {
            Restores[Restores.Length] = Restores[0];
            Restores.Remove(0, 1);
            SaveConfig();
        }
    }
    else if (Pending.Length > 1)
    {
        Pending[Pending.Length] = Pending[0];
        Pending.Remove(0, 1);
        SaveConfig();
    }
    ++TransferFailures;
    RetryDelay = Clamp(RetryDelay * 2, 5, 300);
    LastStatus = reason @ "Retry in" @ RetryDelay @ "seconds.";
    Log(LastStatus, 'BTGhostSync');
    SetTimer(RetryDelay, false);
}

private final function StartNext()
{
    local MutBestTimes bt;
    local string recordEvent;
    if (bPaused)
        return;
    if (Pending.Length == 0 || !CanSubmit() || Destination != Target())
    {
        StartRestore();
        return;
    }
    bt = MutBestTimes(Owner);
    recordEvent = Left(Pending[0], InStr(Pending[0], "|"));
    if (bt.RecordOutbox == none || bt.RecordOutbox.AwaitingRecord(recordEvent))
    {
        LastStatus = "Waiting for record acknowledgement.";
        SetTimer(1.0, false);
        return;
    }
    Handle = StartRequest("send|" $ Pending[0]);
    if (Handle == 0)
    {
        Retry("Cannot start automatic upload.");
        return;
    }
    bSending = true;
    LastStatus = "Uploading saved ghost.";
    SetTimer(0.5, true);
}

final function Command(PlayerController sender, string action)
{
    if (action ~= "stop")
    {
        bPaused = bSending || bRestoring || Handle == 0;
        if (Handle != 0)
            Bridge.CancelRequest(Handle);
        Finish("Stopped.");
        if (bPaused)
            sender.ClientMessage("Automatic transfers paused until map travel or mutate BTGhostSync retry.");
        return;
    }
    if (action ~= "retry" && Handle == 0)
    {
        bPaused = false;
        RetryDelay = 0;
        StartNext();
        sender.ClientMessage("Automatic transfers resumed. Queued=" $ Pending.Length);
        return;
    }
    if (Handle != 0 || action ~= "status" || action == "")
    {
        sender.ClientMessage("Ghost sync:" @ LastStatus @ "uploads=" $ Pending.Length @ "downloads=" $ Restores.Length @ "paused=" $ bPaused @ "retries=" $ TransferFailures);
        return;
    }
    if (!(action ~= "upload") && !(action ~= "download"))
    {
        sender.ClientMessage("Usage: mutate BTGhostSync upload, download, status, stop or retry");
        return;
    }
    if (!class'BTOnlineService'.static.CanTransferGhosts()
        || class'BTOnlineService'.default.RecordServerKey == "")
    {
        sender.ClientMessage("Configure the Trials endpoint and server-specific credentials in BTOnlineService.");
        return;
    }
    Handle = StartRequest(Locs(action));
    if (Handle == 0)
    {
        sender.ClientMessage("Ghost sync unavailable. Check the native bridge version or retry after cancellation.");
        return;
    }
    Requester = sender;
    LastStatus = "Started" @ action;
    sender.ClientMessage(LastStatus);
    SetTimer(0.5, true);
}

private function Finish(string message)
{
    Handle = 0;
    SetTimer(0, false);
    LastStatus = message;
    Log(message, 'BTGhostSync');
    if (Requester != none)
        Requester.ClientMessage("Ghost sync:" @ message);
    Requester = none;
    bSending = false;
    bRestoring = false;
    if (!bPaused && (Pending.Length > 0 || Restores.Length > 0))
        SetTimer(0.1, false);
}

event Timer()
{
    local string reply;
    local array<string> fields;
    if (Handle == 0)
    {
        StartNext();
        return;
    }
    reply = Bridge.PollRequest(Handle);
    if (reply == "pending")
        return;
    if (bRestoring)
    {
        if (Left(reply, 9) == "progress|")
            return;
        if (reply == "restored" || reply == "present" || reply == "conflict" || reply == "absent")
            CompleteRestore(reply);
        else
            Retry(reply);
        return;
    }
    if (bSending)
    {
        if (Left(reply, 9) == "progress|")
            return;
        if (reply != "stored" && reply != "missing" && reply != "rejected")
        {
            Retry(reply);
            return;
        }
        RetryDelay = 0;
        LastStatus = "Automatic ghost upload:" @ reply @ Mid(Pending[0], InStr(Pending[0], "|") + 1);
        Pending.Remove(0, 1);
        SaveConfig();
        Finish(LastStatus);
        return;
    }
    Split(reply, "|", fields);
    if (fields.Length == 3 && (fields[0] == "progress" || fields[0] == "complete"))
    {
        LastStatus = fields[0] @ "processed=" $ fields[1] @ "skipped=" $ fields[2];
        if (fields[0] == "complete")
            Finish(LastStatus);
    }
    else
        Finish(reply);
}

event Destroyed()
{
    if (Handle != 0 && Bridge != none)
        Bridge.CancelRequest(Handle);
    super.Destroyed();
}

defaultproperties
{
    RemoteRole=ROLE_None
    LastStatus="Idle. Use mutate BTGhostSync upload or download."
}
