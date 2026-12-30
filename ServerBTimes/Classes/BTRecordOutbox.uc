// Persist only encoded form bodies. Credentials stay in the online service config.
class BTRecordOutbox extends Info config(BTRecordOutbox);

var config array<string> Pending;
var config string Destination;
var private MutBestTimes BT;
var private BTDiscordRecordNotifier Request;
var private bool bWaiting, bPaused;
var private int WriteFailures, LastHttpStatus;

private final function string Target()
{
    return class'BTOnlineService'.static.GetHost() $ "|" $ class'BTOnlineService'.default.RecordServerKey;
}

final function Initialize(MutBestTimes mutator)
{
    BT = mutator;
    if (Pending.Length > 0)
        SetTimer(1.0, false);
}

final function bool HasPending()
{
    return Pending.Length > 0;
}

final function Report(PlayerController sender, bool retry)
{
    if (retry && !bWaiting && HasPending())
    {
        bPaused = false;
        SetTimer(0.1, false);
    }
    sender.ClientMessage("Online record writes pending=" $ Pending.Length @ "paused=" $ bPaused
        @ "failed attempts=" $ WriteFailures @ "last HTTP=" $ LastHttpStatus);
    if (HasPending() && Destination != Target())
        sender.ClientMessage("Queued writes belong to a different destination. Restore the original configuration or use BTRecordSync retarget for the same server key.");
    else if (HasPending() && !class'BTOnlineService'.default.bSubmitRecords)
        sender.ClientMessage("Record submission is disabled in BTOnlineService.");
    else if (HasPending() && !class'BTOnlineService'.static.IsConfigured())
        sender.ClientMessage("Check the BTOnlineService host, HTTPS setting and API key.");
}

// Moving queued data to another host must be an explicit admin action.
final function Retarget(PlayerController sender)
{
    local int separator;

    if (!HasPending() || bWaiting)
    {
        sender.ClientMessage("No idle pending writes to retarget.");
        return;
    }
    if (!class'BTOnlineService'.default.bSubmitRecords || !class'BTOnlineService'.static.IsConfigured()
        || class'BTOnlineService'.default.RecordServerKey == "")
    {
        sender.ClientMessage("Configure record submission and the server key before retargeting.");
        return;
    }
    separator = InStr(Destination, "|");
    if (separator < 0 || Mid(Destination, separator + 1) != class'BTOnlineService'.default.RecordServerKey)
    {
        sender.ClientMessage("Cannot retarget writes to a different server key.");
        return;
    }
    Destination = Target();
    bPaused = false;
    FlushQueue();
    sender.ClientMessage("Pending writes retargeted to the configured host. Delivery will resume.");
}

final function FlushQueue()
{
    BT.TrackWork('OutboxSave');
    SaveConfig();
    if (!bWaiting && !bPaused && HasPending())
        SetTimer(0.1, false);
}

final function bool Enqueue(string body, optional bool deferSave)
{
    if (!HasPending())
        Destination = Target();
    if (Destination != Target() || Len(body) > 2048)
    {
        Log("Cannot enqueue record. Check destination and request size.", 'BTRecords');
        return false;
    }
    Pending[Pending.Length] = body;
    if (!deferSave)
        FlushQueue();
    return true;
}

final function bool AwaitingRecord(string eventId)
{
    local int i;
    local string marker;
    marker = "&event_id=" $ class'HttpUtil'.static.RawUrlEncode(eventId) $ "&";
    for (i = 0; i < Pending.Length; ++i)
        if (InStr(Pending[i], marker) >= 0)
            return true;
    return false;
}

// Capture the original player and time before admin removal shifts the sorted slots.
final function QueueDeletion(int board, optional int oneBasedSlot)
{
    local int i, limit, player;
    local string prefix, guid, boardName, mode;
    local BTServer_RecordsData.sSoloRecord run;
    if (!class'BTOnlineService'.default.bSubmitRecords || !class'BTOnlineService'.static.IsConfigured())
        return;
    if (class'BTOnlineService'.default.RecordServerKey == "")
    {
        Log("Local deletion only. Set RecordServerKey and server credentials.", 'BTRecords');
        return;
    }
    boardName = BT.RDat.Rec[board].TMN;
    mode = class'BTRecordSync'.static.ModeFor(boardName);
    if (board == BT.UsedSlot && BT.CurMode != none && BT.CurMode.ModeName != "")
        mode = BT.CurMode.ModeName;
    prefix = "kind=delete&server_key=" $ class'BTOnlineService'.static.EncodeField(class'BTOnlineService'.default.RecordServerKey, 128)
        $ "&map=" $ class'BTOnlineService'.static.EncodeField(boardName, 200)
        $ "&mode=" $ class'BTOnlineService'.static.EncodeField(mode, 32);
    limit = BT.RDat.Rec[board].PSRL.Length;
    if (oneBasedSlot > 0)
    {
        limit = oneBasedSlot;
    }
    for (i = Max(0, oneBasedSlot - 1); i < limit; ++i)
    {
        run = BT.RDat.Rec[board].PSRL[i];
        if (run.ForeignServerId != 0)
            continue;
        player = run.PLs - 1;
        if (player < 0 || player >= BT.PDat.Player.Length)
            continue;
        guid = BT.PDat.Player[player].PLID;
        if (class'BTDiscordAuth'.static.IsHex(guid, 32))
            Enqueue(prefix $ "&md5=" $ BT.RDat.VersionHash(board, run.MapVersion) $ "&guid=" $ guid $ "&time=" $ class'BTOnlineService'.static.RecordTimeText(run.SRT) $ "&recorded_at=" $ Max(0, run.RecordedAt), true);
    }
    FlushQueue();
}

private final function Finished(int status, string response)
{
    local bool accepted;
    bWaiting = false;
    if (Left(Pending[0], 12) == "kind=delete&")
        accepted = status == 200 && (response == "deleted" || response == "absent" || response == "stale");
    else
        accepted = (status == 200 || status == 202) && (response == "queued" || response == "stored"
            || response == "duplicate" || response == "skipped");
    LastHttpStatus = status;
    if (!accepted)
    {
        ++WriteFailures;
        bPaused = true;
        Log("Online write rejected. HTTP" @ status @ "Check configuration then mutate BTRecordSync retry.", 'BTRecords');
        SetTimer(0, false);
        return;
    }
    if (response == "stale")
        Log("Backend kept a different version of the deleted record.", 'BTRecords');
    Pending.Remove(0, 1);
    SetTimer(0, false);
    FlushQueue();
}

event Timer()
{
    if (bWaiting)
    {
        if (Request == none || Request.bDeleteMe)
        {
            bWaiting = false;
            LastHttpStatus = 0;
            ++WriteFailures;
            SetTimer(30.0, false);
        }
        return;
    }
    if (!HasPending() || bPaused)
        return;
    if (Destination != Target() || !class'BTOnlineService'.default.bSubmitRecords
        || !class'BTOnlineService'.static.IsConfigured())
    {
        bPaused = true;
        Log("Online writes paused. Check BTOnlineService destination.", 'BTRecords');
        return;
    }
    if (BT.RecordSync != none && BT.RecordSync.HasInFlightBatch())
    {
        SetTimer(0.25, false);
        return;
    }
    Request = Spawn(class'BTDiscordRecordNotifier', self);
    if (Request == none)
    {
        SetTimer(5.0, false);
        return;
    }
    bWaiting = true;
    SetTimer(1.0, true);
    Request.OnWrite = Finished;
    BT.TrackWork('RecordSend');
    Request.Begin(Pending[0], -2);
}

event Destroyed()
{
    if (Request != none)
        Request.Destroy();
    super.Destroyed();
}

defaultproperties
{
    RemoteRole=ROLE_None
}
