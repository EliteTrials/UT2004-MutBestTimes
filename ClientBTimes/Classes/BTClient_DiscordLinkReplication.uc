class BTClient_DiscordLinkReplication extends LinkedReplicationInfo;

// Recorded on the server from the owning client's actual connection address.
var string DiscordServerAddress;
var private bool bDiscordURLChecked;
var private bool bDiscordLoginReceived;

struct sDiscordProfile
{
    var string UserId, Username, DisplayName, AvatarHash;
    var int LinkedAt; // UTC Unix timestamp of the original link.
};
var sDiscordProfile DiscordProfile;
var bool bDiscordAvailable;
var string DiscordInviteCode;

// Private account UI state, delivered only through the owning connection.
// 0=unlinked, 1=requesting, 2=code ready, 3=approved, 4=authenticated, 5=error.
var byte DiscordLinkState;
var string DiscordLinkMessage, DiscordLinkCode;
var float DiscordCodeExpiresAt;

delegate OnDiscordLogin(PlayerController requester, string ticket);
delegate string OnDiscordInviteRequest();

static function bool IsDiscordInviteCode(string code)
{
    local int i;

    if (Len(code) < 2 || Len(code) > 32) {
        return false;
    }
    for (i = 0; i < Len(code); ++i) {
        if (InStr("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_", Mid(code, i, 1)) < 0) {
            return false;
        }
    }
    return true;
}

static function bool OpenDiscordInvite(PlayerController player, string code)
{
    if (player == none || !IsDiscordInviteCode(code)) {
        return false;
    }
    player.ConsoleCommand("open discord://-/invite/" $ code);
    return true;
}

// Discord IDs are decimal snowflakes. Only pass validated IDs to the console.
static function bool OpenDiscordProfile(PlayerController player, string userId)
{
    local int i;

    if (player == none || Len(userId) < 15 || Len(userId) > 22) {
        return false;
    }
    for (i = 0; i < Len(userId); ++i) {
        if (InStr("0123456789", Mid(userId, i, 1)) < 0) {
            return false;
        }
    }
    player.ConsoleCommand("open discord://-/users/" $ userId);
    return true;
}

replication
{
    reliable if (Role == ROLE_Authority)
        DiscordProfile;

    reliable if (bNetOwner && bNetInitial)
        bDiscordAvailable;

    // unreliable
    reliable if (Role == ROLE_Authority)
        ClientCopyDiscordCommand,
        ClientReadDiscordLogin,
        ClientReceiveDiscordInvite,
        ClientDiscordLinkState;

    reliable if (Role < ROLE_Authority)
        ServerDiscordLogin,
        ServerRequestDiscordInvite;
}

simulated function ClientReceiveDiscordInvite(string code)
{
    DiscordInviteCode = "";
    if (IsDiscordInviteCode(code)) {
        DiscordInviteCode = code;
    }
}

function ServerRequestDiscordInvite()
{
    ClientReceiveDiscordInvite(OnDiscordInviteRequest());
}

simulated function ClientCopyDiscordCommand(string cmd)
{
    local PlayerController player;

    player = PlayerController(Owner);
    if (player != none && player == Level.GetLocalPlayerController())
        player.CopyToClipboard(cmd);
}

simulated function ClientDiscordLinkState(byte state, string message, optional string code, optional int seconds)
{
    DiscordLinkState = state;
    DiscordLinkMessage = message;
    DiscordLinkCode = code;
    DiscordCodeExpiresAt = Level.TimeSeconds + seconds;
}

simulated function ClientReadDiscordLogin()
{
    local PlayerController player;
    local string ticket, address;

    player = PlayerController(Owner);
    if (player == none || player != Level.GetLocalPlayerController() || bDiscordURLChecked)
        return;

    bDiscordURLChecked = true;
    ticket = player.GetUrlOption("BTDiscord=");

    address = player.GetServerNetworkAddress();
    if (address == "")
        address = Level.GetAddressURL();

    // Do not save or carry a consumed login token through subsequent travel.
    player.UpdateURL("BTDiscord", "", false);
    ServerDiscordLogin(ticket, address);
}

function ServerDiscordLogin(string ticket, string address)
{
    // RPC ownership supplies the requester; the client never chooses another PC.
    if (bDiscordLoginReceived)
        return;

    bDiscordLoginReceived = true;
    DiscordServerAddress = address;
    OnDiscordLogin(PlayerController(Owner), ticket);
}
