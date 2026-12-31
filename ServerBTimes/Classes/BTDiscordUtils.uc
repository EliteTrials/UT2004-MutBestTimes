// Discord state is owned by the Trials backend. Only active profiles are replicated.
class BTDiscordUtils extends Object;

static final function SendMessage(MutBestTimes mutator, PlayerController player, string message)
{
    local BTClient_ClientReplication rep;

    rep = mutator.GetRep(player);
    if (rep != none)
        rep.ClientSendMessage(class'BTClient_LocalMessage', message);
    else
        player.ClientMessage(message, 'CriticalEvent');
}

static final function OnLogin(MutBestTimes mutator, PlayerController player, string ticket)
{
    local BTDiscordAuth auth;

    if (!class'BTDiscordAuth'.static.IsConfigured())
        return;
    if ((ticket != "" && !class'BTDiscordAuth'.static.IsHex(ticket, 48)) || FindAuth(mutator, player) != none)
        return;
    auth = mutator.Spawn(class'BTDiscordAuth', mutator);
    if (auth != none)
        auth.Begin(player, ticket, ticket == "");
}

static final function SetProfile(MutBestTimes mutator, PlayerController player, BTClient_ClientReplication.sDiscordProfile profile)
{
    local BTClient_ClientReplication rep;

    rep = mutator.GetRep(player);
    if (rep != none)
    {
        rep.DiscordProfile = profile;
        rep.NetUpdateTime = mutator.Level.TimeSeconds - 1;
    }
}

static final function ClearProfile(MutBestTimes mutator, PlayerController player)
{
    local BTClient_ClientReplication rep;
    local BTClient_ClientReplication.sDiscordProfile emptyProfile;

    rep = mutator.GetRep(player);
    if (rep != none)
    {
        rep.DiscordProfile = emptyProfile;
        rep.NetUpdateTime = mutator.Level.TimeSeconds - 1;
    }
}

static final function BTDiscordAuth FindAuth(MutBestTimes mutator, PlayerController player)
{
    local BTDiscordAuth auth;

    foreach mutator.DynamicActors(class'BTDiscordAuth', auth)
        if (auth.Owner == mutator && auth.Requester == player && !auth.bDeleteMe && !auth.IsEnding())
            return auth;
    return none;
}

static final function bool IsAuthenticated(MutBestTimes mutator, PlayerController player)
{
    local BTDiscordAuth auth;
    auth = FindAuth(mutator, player);
    return auth != none && auth.IsAuthenticated();
}

static final function string GetUserId(MutBestTimes mutator, PlayerController player)
{
    local BTDiscordAuth auth;
    auth = FindAuth(mutator, player);
    if (auth != none && auth.IsAuthenticated())
        return auth.DiscordId;
    return "";
}

static final function bool HandleMutate(MutBestTimes mutator, string cmd, PlayerController sender)
{
    local BTDiscordAuth auth;

    if (!(cmd ~= "discordlink" || cmd ~= "discordlinkui" || cmd ~= "discordconfirm"
        || cmd ~= "discordcancel" || cmd ~= "discordstatus"))
        return false;
    if (!class'BTDiscordAuth'.static.IsConfigured())
    {
        SendMessage(mutator, sender, "Discord authentication is not configured on this server.");
        return true;
    }
    auth = FindAuth(mutator, sender);
    if (cmd ~= "discordlink" || cmd ~= "discordlinkui")
    {
        if (auth != none)
        {
            auth.ShowStatus();
            SendMessage(mutator, sender, "Run mutate discordcancel before requesting another code.");
        }
        else
        {
            auth = mutator.Spawn(class'BTDiscordAuth', mutator);
            if (auth != none)
                auth.Begin(sender, "", false, cmd ~= "discordlinkui");
        }
    }
    else if (auth == none)
        SendMessage(mutator, sender, "No Discord authentication session. Run mutate discordlink first.");
    else if (cmd ~= "discordconfirm")
        auth.Confirm();
    else if (cmd ~= "discordcancel")
    {
        auth.Cancel();
        SendMessage(mutator, sender, "Discord authentication cancelled for this connection.");
    }
    else auth.ShowStatus();
    return true;
}

static final function NotifyLogout(MutBestTimes mutator, PlayerController player)
{
    local BTDiscordAuth auth;
    auth = FindAuth(mutator, player);
    if (auth != none)
        auth.Cancel(true);
}

static final function InitReplication(MutBestTimes mutator, PlayerController player, BTClient_ClientReplication rep)
{
    if (rep == none)
        return;
    rep.bDiscordAvailable = class'BTDiscordAuth'.static.IsConfigured();
    if (rep.bDiscordAvailable) {
        rep.ClientReadDiscordLogin();
    }
}

// A lost record targets the previous holder. Player IDs in record rows are one-based.
static final function string NotifyRecord(MutBestTimes mutator, int mapIndex, int recordIndex,
    int playerIndex, float newTime, float previousTime, optional int lostPlayerId, optional float lostTime)
{
    local string body, guid, target, eventId, mode, serverName;
    local bool notify;
    notify = class'BTDiscordAuth'.default.bEnabled && class'BTDiscordAuth'.default.bNotifyRecords;
    if (!class'BTOnlineService'.default.bSubmitRecords || !class'BTOnlineService'.static.IsConfigured()
        || (lostPlayerId > 0 && !notify) || mutator.RecordOutbox == none
        || mapIndex < 0 || mapIndex >= mutator.RDat.Rec.Length
        || recordIndex < 0 || recordIndex >= mutator.RDat.Rec[mapIndex].PSRL.Length
        || playerIndex < 0 || playerIndex >= mutator.PDat.Player.Length)
        return "";
    guid = mutator.PDat.Player[playerIndex].PLID;
    if (!class'BTDiscordAuth'.static.IsHex(guid, 32))
        return "";
    target = guid;
    eventId = guid $ ":" $ mutator.Level.Year $ "-" $ mutator.Level.Month $ "-" $ mutator.Level.Day
        $ ":" $ mutator.Level.TimeSeconds $ ":" $ mapIndex $ ":" $ class'BTOnlineService'.static.RecordTimeText(newTime)
        $ ":" $ mutator.RDat.Rec[mapIndex].PSRL[recordIndex].RecordedAt;
    if (lostPlayerId > 0)
    {
        if (lostPlayerId > mutator.PDat.Player.Length)
            return "";
        target = mutator.PDat.Player[lostPlayerId - 1].PLID;
        if (!class'BTDiscordAuth'.static.IsHex(target, 32) || target ~= guid)
            return "";
        eventId $= ":lost:" $ target;
        previousTime = lostTime;
    }
    mode = "Trials";
    if (mutator.CurMode != none && mutator.CurMode.ModeName != "")
        mode = mutator.CurMode.ModeName;
    serverName = "UT2004";
    if (mutator.Level.Game.GameReplicationInfo != none && mutator.Level.Game.GameReplicationInfo.ServerName != "")
        serverName = mutator.Level.Game.StripColor(mutator.Level.Game.GameReplicationInfo.ServerName);
    body = "guid=" $ target $ "&event_id=" $ class'HttpUtil'.static.RawUrlEncode(eventId)
        $ "&previous_time=" $ class'BTOnlineService'.static.RecordTimeText(previousTime)
        $ "&map=" $ class'BTOnlineService'.static.EncodeField(mutator.RDat.Rec[mapIndex].TMN, 200)
        $ "&player=" $ class'BTOnlineService'.static.EncodeField(Left(mutator.Level.Game.StripColor(mutator.PDat.Player[playerIndex].PLNAME), 64), 64)
        $ "&server=" $ class'BTOnlineService'.static.EncodeField(Left(serverName, 128), 128)
        $ "&mode=" $ class'HttpUtil'.static.RawUrlEncode(Left(mode, 32))
        $ "&time=" $ class'BTOnlineService'.static.RecordTimeText(newTime) $ "&rank=" $ (recordIndex + 1)
        $ "&total=" $ mutator.RDat.Rec[mapIndex].PSRL.Length
        $ "&checkpoint=" $ int((mutator.RDat.Rec[mapIndex].PSRL[recordIndex].Flags & 0x01) != 0);
    if (lostPlayerId > 0)
        body $= "&kind=lost&setter_guid=" $ guid;
    if (class'BTOnlineService'.default.RecordServerKey != "")
        body $= "&server_key=" $ class'BTOnlineService'.static.EncodeField(class'BTOnlineService'.default.RecordServerKey, 128);
    if (!notify)
        body $= "&notify=0";
    body $= "&md5=" $ mutator.RDat.VersionHash(mapIndex, mutator.RDat.Rec[mapIndex].PSRL[recordIndex].MapVersion);
    body $= "&recorded_at=" $ Max(0, mutator.RDat.Rec[mapIndex].PSRL[recordIndex].RecordedAt);
    if (lostPlayerId == 0 && mutator.RDat.Rec[mapIndex].PSRL[recordIndex].PLs > 0)
    {
        serverName = "&details=" $ class'BTOnlineService'.static.RecordDetails(mutator, mapIndex, recordIndex);
        if (Len(body) + Len(serverName) <= 2048)
            body $= serverName;
    }
    if (mutator.RecordOutbox.Enqueue(body))
        return eventId;
    return "";
}
