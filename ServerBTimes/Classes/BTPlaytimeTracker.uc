// Independent cumulative checkpoints for each player and board on this map load.
class BTPlaytimeTracker extends Info;

struct Visit
{
    var int Slot, Board, Seconds, Remainder, Sent;
    var PlayerController Active;
};
var private array<Visit> Visits;
var private MutBestTimes BT;
var BTPlaytimeOutbox Queue;
var private int LastClock, Elapsed;
var private string Prefix;

private function int CalendarMs()
{
    return ((Level.Hour * 60 + Level.Minute) * 60 + Level.Second) * 1000 + Level.Millisecond;
}

final function Initialize(MutBestTimes mutator)
{
    local int i;
    local string session, title;
    BT = mutator;
    Queue = Spawn(class'BTPlaytimeOutbox', self);
    if (Queue == none)
        return;
    Queue.Initialize(BT);
    for (i = 0; i < 4; ++i)
        session $= Right("00000000" $ class'HttpUtil'.static.DecToHex(Rand(2147483647), 1), 8);
    if (Level.Game.GameReplicationInfo != none)
        title = Level.Game.StripColor(Level.Game.GameReplicationInfo.ServerName);
    if (title == "")
        title = "UT2004";
    Prefix = "kind=playtime&server_key=" $ class'BTOnlineService'.static.EncodeField(class'BTOnlineService'.default.RecordServerKey, 128)
        $ "&server=" $ class'BTOnlineService'.static.EncodeField(title, 128)
        $ "&session=" $ Locs(session) $ "&md5=" $ BT.CurrentMapMD5;
    LastClock = CalendarMs();
    SetTimer(0.5, true);
}

private function Accrue()
{
    local int now, delta, i;
    now = CalendarMs();
    delta = now - LastClock;
    LastClock = now;
    if (delta < -86340000)
        delta += 86400000;
    if (delta <= 0 || delta > 60000)
        return;
    Elapsed += delta;
    for (i = 0; i < Visits.Length; ++i)
        if (Visits[i].Active != none)
        {
            Visits[i].Remainder += delta;
            Visits[i].Seconds += Visits[i].Remainder / 1000;
            Visits[i].Remainder -= (Visits[i].Remainder / 1000) * 1000;
        }
}

private function Track(PlayerController pc)
{
    local BTClient_ClientReplication cr;
    local int i, board, slot, found;
    local bool playing;

    cr = class'MutBestTimes'.static.GetRep(pc);
    slot = -1;
    board = BT.UsedSlot;
    if (cr != none && pc.Player != none && !pc.PlayerReplicationInfo.bOnlySpectator
        && !cr.bBriefingSpawnPending && cr.PlayerIndex >= 0 && cr.PlayerIndex < BT.PDat.Player.Length)
    {
        slot = cr.PlayerIndex;
        playing = pc.Pawn != none && !pc.PlayerReplicationInfo.bIsSpectator;
        if (cr.PlayingLevel != none && cr.PlayingLevel.MapIndex >= 0 && cr.PlayingLevel.MapIndex < BT.RDat.Rec.Length)
            board = cr.PlayingLevel.MapIndex;
    }
    found = Visits.Length;
    for (i = 0; i < Visits.Length; ++i)
    {
        if (Visits[i].Active == pc)
        {
            // Keep participation through death and practice respawns.
            playing = playing || Visits[i].Slot == slot;
            Visits[i].Active = none;
        }
        if (Visits[i].Slot == slot && Visits[i].Board == board)
            found = i;
    }
    if (!playing || slot < 0 || board < 0 || !class'BTDiscordAuth'.static.IsHex(BT.PDat.Player[slot].PLID, 32))
        return;
    // UE2 cannot grow a dynamic array by assigning a field of a missing struct.
    if (found == Visits.Length)
        Visits.Length = found + 1;
    Visits[found].Slot = slot;
    Visits[found].Board = board;
    Visits[found].Active = pc;
}

private function Checkpoint()
{
    local int i, j, slot;
    local string board, body, entries;
    local array<int> batch;
    local bool changed;

    Elapsed = 0;
    for (i = 0; i < Visits.Length && Queue.Pending.Length < 512; ++i)
    {
        if (Visits[i].Seconds <= Visits[i].Sent)
            continue;
        board = BT.RDat.Rec[Visits[i].Board].TMN;
        body = Prefix $ "&map=" $ class'BTOnlineService'.static.EncodeField(board, 200)
            $ "&mode=" $ class'BTRecordSync'.static.ModeFor(board) $ "&entries=";
        entries = "";
        batch.Length = 0;
        for (j = i; j < Visits.Length && batch.Length < 30; ++j)
        {
            if (Visits[j].Board != Visits[i].Board || Visits[j].Seconds <= Visits[j].Sent)
                continue;
            if (Len(body) + Len(entries) > 1940)
                break;
            slot = Visits[j].Slot;
            if (entries != "")
                entries $= ",";
            entries $= (slot + 1) $ ":" $ BT.PDat.Player[slot].PLID $ ":" $ Visits[j].Seconds;
            batch[batch.Length] = j;
        }
        if (!Queue.Enqueue(body $ entries, true))
            break;
        changed = true;
        for (j = 0; j < batch.Length; ++j)
            Visits[batch[j]].Sent = Visits[batch[j]].Seconds;
    }
    if (changed)
        Queue.FlushQueue();
}

event Timer()
{
    local Controller c;
    local PlayerController pc;
    Accrue();
    for (c = Level.ControllerList; c != none; c = c.NextController)
    {
        pc = PlayerController(c);
        if (pc != none && pc.PlayerReplicationInfo != none && !pc.PlayerReplicationInfo.bBot)
            Track(pc);
    }
    if (Elapsed / 1000 >= Max(10, class'BTOnlineService'.default.PlaytimeIntervalSeconds))
        Checkpoint();
}

final function Leave(Controller exiting)
{
    local int i;
    if (Queue == none)
        return;
    Accrue();
    for (i = 0; i < Visits.Length; ++i)
        if (Visits[i].Active == exiting)
            Visits[i].Active = none;
    Checkpoint();
}

final function Freeze()
{
    SetTimer(0, false);
    if (Queue != none)
    {
        Accrue();
        Checkpoint();
        Queue.Destroy();
    }
    Destroy();
}

defaultproperties
{
    RemoteRole=ROLE_None
}
