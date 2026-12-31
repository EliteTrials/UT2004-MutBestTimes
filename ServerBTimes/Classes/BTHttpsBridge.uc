// Optional interface for the separately installed BTNativeHttps package.
class BTHttpsBridge extends Object;

static final function BTHttpsBridge Create()
{
    local class<BTHttpsBridge> bridgeClass;

    bridgeClass = class<BTHttpsBridge>(DynamicLoadObject(
        "BTNativeHttps.BTNativeHttpsRequest", class'Class', true));
    if (bridgeClass == none)
        return none;
    return new(None) bridgeClass;
}

static final function bool DecodeReply(string reply, out int status, out string body)
{
    local int separator;
    local string rest;

    if (Left(reply, 5) != "http|")
        return false;
    rest = Mid(reply, 5);
    separator = InStr(rest, "|");
    if (separator != 3)
        return false;
    status = int(Left(rest, separator));
    body = Mid(rest, separator + 1);
    return status >= 100 && status <= 599;
}

function int BeginRequest(string Url, string Body, string GameKey)
{
    return 0;
}

function string PollRequest(int Handle)
{
    return "error|Native HTTPS unavailable.";
}

function CancelRequest(int Handle)
{
}
