// Independent HTTP request: record notifications never interrupt auth polling.
class BTDiscordRecordNotifier extends Info;

var private HttpSock Sock;
var private BTHttpsBridge HttpsBridge;
var private int HttpsHandle;
var private string Body, Reply;
var private bool bBusy, bHasReply, bIdentity;
var private float StartedAt;
var private byte Attempts;

var private int BatchSize;
delegate OnBatchAccepted();
delegate OnPullResponse(int status);
delegate OnChanges(string response);
delegate OnWrite(int status, string response);

final function Begin(string recordBody, optional int rows)
{
    BatchSize = rows;
    Body = recordBody;
    SetTimer(0.25, true);
    Send();
}

final function BeginIdentity(string identityBody)
{
    bIdentity = true;
    Begin(identityBody, -2);
}

// Pass each map pattern to the local native client only. Never persist paths in
// the record outbox or include them in the POST. Older bridges reject local URLs.
private final function SetMapPaths()
{
    local array<string> paths;
    local string encoded;
    local int i;

    HttpsBridge.BeginRequest("local:map-path", "", "");
    Split(Level.ConsoleCommand("get Core.System Paths"), "\"", paths);
    for (i = 0; i < paths.Length; ++i)
    {
        if (!(Right(paths[i], 5) ~= "*.ut2"))
            continue;
        encoded = class'BTOnlineService'.static.EncodeField(paths[i], 2048);
        if (Len(encoded) <= 2048)
            HttpsBridge.BeginRequest("local:map-path", encoded, "");
    }
}

private final function Send()
{
    local string endpoint;

    if (!class'BTOnlineService'.static.IsConfigured())
    {
        Destroy();
        return;
    }

    endpoint = "/record";
    if (bIdentity)
        endpoint = "/identity";

    if (class'BTOnlineService'.static.UseNativeHttps())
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
        if (!bIdentity && InStr(Body, "kind=map_version&") == 0)
            SetMapPaths();
        HttpsHandle = HttpsBridge.BeginRequest(class'BTOnlineService'.static.GetHost() $ endpoint,
            Body, class'BTOnlineService'.static.GetApiKey());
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
    Sock.AddHeader("Authorization", "Bearer " $ class'BTOnlineService'.static.GetApiKey());

    bBusy = true;
    bHasReply = false;
    Reply = "";
    StartedAt = Level.TimeSeconds;
    ++Attempts;

    if (!Sock.Post(class'BTOnlineService'.static.GetHost() $ endpoint, Body))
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
    local string result;

    if (!bBusy || sender != Sock)
        return;

    if (bHasReply)
        result = Reply;
    else
        result = class'BTActivateKey'.static.FixReturnData(sender);
    CompleteRequest(sender.LastStatus, result);
}

private final function CompleteRequest(int status, string response)
{
    bBusy = false;
    if (BatchSize == -1)
        OnPullResponse(status);
    if (status == 408 || status == 429)
    {
        Retry();
        return;
    }
    if (BatchSize == -2 && status > 0 && status < 500)
        OnWrite(status, response);
    else if (BatchSize == -1 && status == 200)
        OnChanges(response);
    else if (BatchSize > 0 && status == 200 && response == ("synced|" $ BatchSize))
        OnBatchAccepted();
    else if (status >= 500 || status == 0)
    {
        Retry();
        return;
    }
    else if (BatchSize > 0 || (status != 200 && status != 202)
        || (response != "stored" && response != "queued" && response != "duplicate" && response != "skipped"))
        Log("Record request rejected or unexpected acknowledgement. HTTP " $ status, 'BTRecords');
    Destroy();
}

private final function Retry()
{
    bBusy = false;
    bHasReply = false;
    StartedAt = Level.TimeSeconds;
    if (Attempts >= 3)
    {
        Log("Trials record request failed after three attempts.", 'DiscordRecords');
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
    local string responseReply, responseBody;
    local int status;

    if (HttpsHandle != 0 && HttpsBridge != none)
    {
        responseReply = HttpsBridge.PollRequest(HttpsHandle);
        if (responseReply != "pending")
        {
            HttpsHandle = 0;
            bBusy = false;
            if (!class'BTHttpsBridge'.static.DecodeReply(responseReply, status, responseBody))
                Retry();
            else
                CompleteRequest(status, responseBody);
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
