// Authenticated, version-specific practice replays. Never enter the PB cache.
class BTMedalGhostRequest extends Info;

var BTServer_SoloMode BT;
var BTHttpsBridge Bridge;
var PlayerController Viewer;
var string Medal, BoardName, SaveName;
var int Board, Handle, Millis;
var bool bWatch;

static function bool IsMedal(string token)
{
    return token ~= "medals" || token ~= "tas" || token ~= "architect" || token ~= "gold" || token ~= "silver"
        || token ~= "bronze" || token ~= "copper" || token ~= "iron" || token ~= "sapphire";
}

static function Start(BTServer_SoloMode gameMode, PlayerController pc, string tier, int index, bool watch)
{
    local BTMedalGhostRequest job;
    if (gameMode.GhostSync == none || !gameMode.GhostSync.CanRestore() || Len(gameMode.CurrentMapMD5) != 32) {
        gameMode.SendErrorMessage(pc, "Medal downloads require ghost sync and a known map version.");
        return;
    }
    foreach gameMode.DynamicActors(class'BTMedalGhostRequest', job) {
        gameMode.SendErrorMessage(pc, "A medal download is in progress. Try again shortly.");
        return;
    }
    job = gameMode.Spawn(class'BTMedalGhostRequest', gameMode.Outer);
    if (job == none) return;
    job.BT = gameMode;
    job.Viewer = pc;
    job.Board = index;
    job.BoardName = gameMode.RDat.Rec[index].TMN;
    job.Medal = tier;
    job.bWatch = watch;
    job.BeginLookup();
}

function BeginLookup()
{
    Bridge = class'BTHttpsBridge'.static.Create();
    if (Bridge != none)
        Handle = Bridge.BeginRequest(class'BTOnlineService'.static.GetHost() $ "/record",
            "kind=medal_ghost&server_key=" $ class'BTOnlineService'.static.EncodeField(class'BTOnlineService'.default.RecordServerKey, 128)
            $ "&map=" $ class'BTOnlineService'.static.EncodeField(BoardName, 200)
            $ "&md5=" $ BT.CurrentMapMD5 $ "&medal=" $ Medal, class'BTOnlineService'.static.GetApiKey());
    if (Handle == 0) {
        Fail();
        return;
    }
    SetTimer(0.2, true);
}

function Fail(optional string reason)
{
    if (Viewer != none)
        BT.SendErrorMessage(Viewer, Eval(reason == "", "Could not load the medal ghost.", reason));
    Destroy();
}

event Timer()
{
    local string reply, body;
    local array<string> parts;
    local int status, i;
    local BTGhostData data;

    if (Viewer == none || Viewer.bDeleteMe || Viewer.PlayerReplicationInfo == none) {
        Destroy();
        return;
    }
    reply = Bridge.PollRequest(Handle);
    if (reply == "pending" || Left(reply, 9) == "progress|") return;
    Handle = 0;
    if (SaveName == "") {
        if (!class'BTHttpsBridge'.static.DecodeReply(reply, status, body) || status != 200) {
            Fail();
            return;
        }
        body = Repl(Repl(body, Chr(13), ""), Chr(10), "");
        if (body == "absent") {
            Fail("No" @ Eval(Medal == "MEDALS", "medal", Medal) @ "ghost for this version of" @ BoardName $ ".");
            return;
        }
        Split(body, "|", parts);
        if (Medal == "MEDALS" && parts[0] == "targets") {
            for (i = 1; i < parts.Length; ++i)
                BT.SendSucceedMessage(Viewer, BoardName @ "-" @ parts[i]);
            BT.SendSucceedMessage(Viewer, "Use !ghost <medal> to race or !ghost <medal> watch to spectate.");
            Destroy();
            return;
        }
        if (parts.Length != 4 || parts[0] != "medal" || int(parts[1]) <= 0 || Len(parts[3]) != 20) {
            Fail();
            return;
        }
        for (i = 0; i < 20; ++i) {
            if (InStr("0123456789abcdef", Mid(parts[3], i, 1)) < 0) {
                Fail();
                return;
            }
        }
        Millis = int(parts[2]);
        SaveName = "BT_Medal_" $ parts[3];
        Handle = Bridge.BeginRequest(class'BTOnlineService'.static.GetHost() $ "/ghost",
            "restore|0" $ int(parts[1]) $ "|" $ SaveName $ ".uvx", class'BTOnlineService'.static.GetApiKey());
        if (Handle == 0) Fail();
        return;
    }
    if (reply == "present" || reply == "restored") {
        data = Level.Game.LoadDataObject(BT.GhostManager.GhostDataClass, "BTGhost", SaveName);
        if (data == none)
            data = BTGhostData(DynamicLoadObject(SaveName $ ".BTGhost", BT.GhostManager.GhostDataClass, true));
    }
    if (data == none || !(data.MapName ~= BoardName) || data.DataVersion != 9 || data.GetMoveCount() <= 0
        || data.UsedGhostFPS <= 0 || Millis <= 0 || Abs(data.PlayerRecordTime * 1000 - Millis) > 1) {
        Fail();
        return;
    }
    BT.MedalReady(Viewer, Medal, bWatch, data, Board);
    Destroy();
}

event Destroyed()
{
    if (Handle != 0 && Bridge != none) Bridge.CancelRequest(Handle);
    Super.Destroyed();
}

defaultproperties
{
    LifeSpan=60
    RemoteRole=ROLE_None
}
