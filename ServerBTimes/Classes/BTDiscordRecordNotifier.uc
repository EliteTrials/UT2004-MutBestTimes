// Independent HTTP request: record notifications never interrupt auth polling.
class BTDiscordRecordNotifier extends Info;

var private HttpSock Sock;
var private BTHttpsBridge HttpsBridge;
var private int HttpsHandle;
var private string Body, Reply;
var private bool bBusy, bHasReply;
var private float StartedAt;
var private byte Attempts;

final function Begin(string recordBody)
{
    Body = recordBody;
    SetTimer(1.0, true);
    Send();
}

private final function Send()
{
    if (!class'BTDiscordAuth'.static.IsConfigured())
    {
        Destroy();
        return;
    }

    if (class'BTDiscordAuth'.default.bUseNativeHttps)
    {
        if (HttpsBridge == none)
            HttpsBridge = class'BTHttpsBridge'.static.Create();
        if (HttpsBridge == none)
        {
            Log("Native HTTPS package is unavailable.", 'DiscordRecords');
            Destroy();
            return;
        }
        if (HttpsHandle != 0)
            HttpsBridge.CancelRequest(HttpsHandle);
        bBusy = true;
        bHasReply = false;
        StartedAt = Level.TimeSeconds;
        ++Attempts;
        HttpsHandle = HttpsBridge.BeginRequest(class'BTDiscordAuth'.default.Host $ "/record",
            Body, class'BTDiscordAuth'.default.ApiKey);
        if (HttpsHandle == 0)
            Retry();
        return;
    }

    if (Sock != none)
        Sock.Destroy();

    Sock = Spawn(class'HttpSock', self);
    if (Sock == none)
    {
        Destroy();
        return;
    }

    Sock.iVerbose = 0;
    Sock.bUseProxy = false;
    Sock.bFollowRedirect = false;
    Sock.bSendCookies = false;
    Sock.bProcCookies = false;
    Sock.fConnectTimout = 5.0;
    Sock.OnComplete = OnComplete;
    Sock.OnError = OnError;
    Sock.OnConnectError = OnConnectError;
    Sock.OnConnectionTimeout = OnConnectError;
    Sock.OnResolveFailed = OnResolveFailed;
    Sock.OnResponseBody = OnResponseBody;
    Sock.AddHeader("Authorization", "Bearer " $ class'BTDiscordAuth'.default.ApiKey);

    bBusy = true;
    bHasReply = false;
    Reply = "";
    StartedAt = Level.TimeSeconds;
    ++Attempts;

    if (!Sock.Post(class'BTDiscordAuth'.default.Host $ "/record", Body))
        Retry();
}

function bool OnResponseBody(HttpSock sender, string line)
{
    if (bBusy && sender == Sock && !bHasReply && line != "")
    {
        Reply = line;
        bHasReply = true;
    }

    return false;
}

function OnComplete(HttpSock sender)
{
    if (!bBusy || sender != Sock)
        return;

    bBusy = false;
    if ((sender.LastStatus == 200 || sender.LastStatus == 202)
        && (Reply == "queued" || Reply == "duplicate" || Reply == "skipped"))
    {
        Destroy();
        return;
    }

    if (sender.LastStatus >= 500 || sender.LastStatus == 0)
        Retry();
    else
    {
        Log("Discord record notification rejected: HTTP " $ sender.LastStatus, 'DiscordRecords');

        Destroy();
    }
}

private final function Retry()
{
    bBusy = false;
    bHasReply = false;
    StartedAt = Level.TimeSeconds;
    if (Attempts >= 3)
    {
        Log("Could not queue a Discord record notification. Check the Trials relay.", 'DiscordRecords');
        Destroy();
    }
}

function OnError(HttpSock sender, string errorMessage, optional string param1, optional string param2)
{
    if (bBusy && sender == Sock)
        Retry();
}

function OnConnectError(HttpSock sender)
{
    if (bBusy && sender == Sock)
        Retry();
}

function OnResolveFailed(HttpSock sender, string hostname)
{
    OnConnectError(sender);
}

event Timer()
{
    local string reply, body;
    local int status;

    if (HttpsHandle != 0 && HttpsBridge != none)
    {
        reply = HttpsBridge.PollRequest(HttpsHandle);
        if (reply != "pending")
        {
            HttpsHandle = 0;
            bBusy = false;
            if (!class'BTHttpsBridge'.static.DecodeReply(reply, status, body))
                Retry();
            else if ((status == 200 || status == 202)
                && (body == "queued" || body == "duplicate" || body == "skipped"))
                Destroy();
            else if (status >= 500)
                Retry();
            else
            {
                Log("Discord record notification rejected: HTTP " $ status, 'DiscordRecords');
                Destroy();
            }
            return;
        }
    }
    if (bBusy)
    {
        if (bHasReply)
            OnComplete(Sock);
        else if (Level.TimeSeconds - StartedAt > 10.0)
            Retry();
    }
    else if (Level.TimeSeconds - StartedAt >= 2.0)
        Send();
}

event Destroyed()
{
    if (Sock != none)
        Sock.Destroy();
    if (HttpsBridge != none && HttpsHandle != 0)
        HttpsBridge.CancelRequest(HttpsHandle);

    super.Destroyed();
}

defaultproperties
{
    RemoteRole=ROLE_None
}
