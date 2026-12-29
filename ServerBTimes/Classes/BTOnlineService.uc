// Shared server-side Trials connection. Keep credentials out of client replication.
class BTOnlineService extends Object
    config(MutBestTimes);

var() globalconfig string RecordServerKey;
var() globalconfig bool bSubmitRecords;
// Zero disables scheduled pulls, including the initial pull after travel.
var() globalconfig int SyncIntervalSeconds;
// Apply group moderation after a successful pull. Local votes and settings remain the fallback.
var() globalconfig bool bSyncMapSettings;
// Use the group course pool and activity policy independently of local map voting.
var() globalconfig bool bUseGroupRankings;
var() globalconfig int PlaytimeIntervalSeconds;
var() globalconfig bool bUploadGhosts, bDownloadGhosts;
var() globalconfig bool bUseNativeHttps;
var() globalconfig string Host;
var() globalconfig string ApiKey;

// Keep the plain name usable for Discord. Color offsets count UTF-16 code units.
static final function string RecordDetails(MutBestTimes bt, int board, int slot)
{
    local int i, pos, changes, hundredths;
    local string value, colors, country;
    local BTServer_RecordsData.sSoloRecord run;
    run = bt.RDat.Rec[board].PSRL[slot];
    value = bt.PDat.Player[run.PLs - 1].PLNAME;
    for (i = 0; i < Len(value) && pos < 64 && changes < 32; ++i)
    {
        if (Asc(Mid(value, i, 1)) == 27 && i + 3 < Len(value))
        {
            if (i + 4 < Len(value))
            {
                colors $= ":" $ pos $ "-" $ Right("00" $ class'HttpUtil'.static.DecToHex(Asc(Mid(value, i+1, 1)), 1), 2)
                    $ Right("00" $ class'HttpUtil'.static.DecToHex(Asc(Mid(value, i+2, 1)), 1), 2)
                    $ Right("00" $ class'HttpUtil'.static.DecToHex(Asc(Mid(value, i+3, 1)), 1), 2);
                ++changes;
            }
            i += 3;
        }
        else
            ++pos;
    }
    // Send only the cached two-letter country, never the address used for lookup.
    country = Caps(bt.PDat.Player[run.PLs - 1].IpCountry);
    if (Len(country) == 2 && InStr("ABCDEFGHIJKLMNOPQRSTUVWXYZ", Left(country, 1)) >= 0
        && InStr("ABCDEFGHIJKLMNOPQRSTUVWXYZ", Right(country, 1)) >= 0)
        colors $= ":" $ country;
    hundredths = Round(run.Points * 100.0);
    // Transport-only bit: eligible even when this origin has fewer than five PBs.
    if (bt.RDat.Rec[board].bMapIsActive && !bt.RDat.IgnoreStats(board))
        run.Flags = run.Flags | 2048;
    return string(run.Flags) $ ":" $ hundredths $ ":" $ run.CheckpointUses
        $ ":" $ run.ObjectivesCount $ ":" $ run.ExtraPoints $ ":" $ int(bt.RDat.IsRankedMap(board)) $ colors;
}

static final function string RecordTimeText(float seconds)
{
    local int ms, whole;
    // UT2004 formats floats (including the result of %) to hundredths.
    ms = Round(seconds * 1000.0);
    whole = ms / 1000;
    return string(whole) $ "." $ Right("000" $ string(ms - whole * 1000), 3);
}

// Select a complete configuration so a legacy key never goes to a new host.
static final function bool UseLegacy()
{
    return default.Host == "" && default.ApiKey == "";
}

static final function string GetHost()
{
    if (UseLegacy())
        return class'BTDiscordAuth'.default.Host;
    return default.Host;
}

static final function string GetApiKey()
{
    if (UseLegacy())
        return class'BTDiscordAuth'.default.ApiKey;
    return default.ApiKey;
}

static final function bool UseNativeHttps()
{
    if (UseLegacy())
        return class'BTDiscordAuth'.default.bUseNativeHttps;
    return default.bUseNativeHttps;
}

static final function int GamePathLength(string host)
{
    if (Right(host, Len("/besttimes/api/v1/game")) == "/besttimes/api/v1/game")
        return Len("/besttimes/api/v1/game");
    if (Right(host, Len("/trials/api/v1/game")) == "/trials/api/v1/game")
        return Len("/trials/api/v1/game");
    if (Right(host, Len("/trials/discord/game")) == "/trials/discord/game")
        return Len("/trials/discord/game");
    if (Right(host, Len("/besttimes/discord/game")) == "/besttimes/discord/game")
        return Len("/besttimes/discord/game");
    return 0;
}

static final function bool IsConfigured()
{
    local string port;
    local int pathLength;

    if (UseNativeHttps())
        return class'BTDiscordAuth'.static.IsHex(GetApiKey(), 64)
            && Left(GetHost(), 8) == "https://" && Right(GetHost(), 1) != "/";

    port = Mid(GetHost(), 17);
    // Direct CakePHP access is allowed only on loopback. The legacy relay
    // continues to use the bare loopback address and port.
    pathLength = GamePathLength(port);
    if (pathLength > 0)
        port = Left(port, Len(port) - pathLength);

    return class'BTDiscordAuth'.static.IsHex(GetApiKey(), 64)
        && Left(GetHost(), 17) == "http://127.0.0.1:"
        && class'BTDiscordAuth'.static.IsDigits(port)
        && int(port) >= 1 && int(port) <= 65535;
}

// Ghost transfers use the native bridge even for a local CakePHP instance.
// A legacy relay address has no ghost endpoint.
static final function bool CanTransferGhosts()
{
    return IsConfigured() && (UseNativeHttps() || GamePathLength(GetHost()) > 0);
}

// The bridge accepts ASCII form data only. Escape UTF-8 bytes before sending.
static private final function string EscapeByte(int value)
{
    return "%" $ class'HttpUtil'.static.DecToHex(value, 1);
}

static final function string EncodeField(string value, int maxBytes)
{
    local int i, c, low, size;
    local string result;
    for (i = 0; i < Len(value); ++i)
    {
        c = Asc(Mid(value, i, 1));
        if (c >= 55296 && c <= 56319 && i + 1 < Len(value))
        {
            low = Asc(Mid(value, i + 1, 1));
            if (low >= 56320 && low <= 57343)
            {
                c = 65536 + (c - 55296) * 1024 + low - 56320;
                ++i;
            }
        }
        if (c >= 55296 && c <= 57343)
            c = 65533;
        if (c < 32)
            c = 32;
        size = 1 + int(c >= 128) + int(c >= 2048) + int(c >= 65536);
        if (maxBytes < size)
            break;
        maxBytes -= size;
        if (size == 1)
        {
            if ((c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122)
                || c == 45 || c == 46 || c == 95)
                result $= Chr(c);
            else
                result $= EscapeByte(c);
        }
        else
        {
            if (size == 4)
                result $= EscapeByte(240 + (c >>> 18)) $ EscapeByte(128 + ((c >>> 12) & 63));
            else if (size == 3)
                result $= EscapeByte(224 + (c >>> 12));
            if (size >= 3)
                result $= EscapeByte(128 + ((c >>> 6) & 63));
            else
                result $= EscapeByte(192 + (c >>> 6));
            result $= EscapeByte(128 + (c & 63));
        }
    }
    return result;
}

defaultproperties
{
    SyncIntervalSeconds=120
    PlaytimeIntervalSeconds=60
    bSubmitRecords=true
    bUseGroupRankings=true
    bUploadGhosts=true
    bDownloadGhosts=true
}
