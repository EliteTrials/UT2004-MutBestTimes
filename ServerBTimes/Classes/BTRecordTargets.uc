// A short-lived lookup owned by the requesting player's record panel.
class BTRecordTargets extends Info;

var BTHttpsBridge Bridge;
var int Handle;
var BTRecordReplicationInfo Result;

function BeginLookup(BTRecordReplicationInfo panel, string digest)
{
    Result = panel;
    Bridge = class'BTHttpsBridge'.static.Create();
    if (Bridge != none)
        Handle = Bridge.BeginRequest(class'BTOnlineService'.static.GetHost() $ "/record",
            "kind=medal_ghost&medal=profile&server_key=" $ class'BTOnlineService'.static.EncodeField(class'BTOnlineService'.default.RecordServerKey, 128)
            $ "&map=" $ class'BTOnlineService'.static.EncodeField(panel.MapName, 200)
            $ "&md5=" $ digest, class'BTOnlineService'.static.GetApiKey());
    if (Handle == 0) {
        Destroy();
        return;
    }
    Result.bTargetsPending = true;
    SetTimer(0.15, true);
}

event Timer()
{
    local string reply, body;
    local array<string> fields;
    local int status;
    if (Result == none || Result.bDeleteMe) {
        Destroy();
        return;
    }
    reply = Bridge.PollRequest(Handle);
    if (reply == "pending") return;
    Handle = 0;
    if (class'BTHttpsBridge'.static.DecodeReply(reply, status, body) && status == 200) {
        Split(body, "|", fields);
        if (fields.Length == 3 && fields[0] == "profile") {
            Result.ArchitectMillis = int(fields[1]);
            Result.TasMillis = int(fields[2]);
        }
    }
    Destroy();
}

event Destroyed()
{
    if (Handle != 0) Bridge.CancelRequest(Handle);
    if (Result != none) Result.bTargetsPending = false;
    Super.Destroyed();
}

defaultproperties
{
    RemoteRole=ROLE_None
    LifeSpan=8
}
