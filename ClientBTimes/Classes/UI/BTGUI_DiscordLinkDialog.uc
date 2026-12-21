// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_DiscordLinkDialog extends BTGUI_ScoreboardBase;

var private automated BTGUI_SectionPanel WindowBackground, LinkFrame;
var private automated GUILabel StatusLabel, InstructionArea, DetailLabel, InviteLabel;
var private string InstructionOne, InstructionTwo;
var private automated GUIEditBox CommandField;
var private automated GUIButton PrimaryButton, CancelButton, CloseButton, InviteButton;
var private BTClient_ClientReplication Client;
var private bool bInviteRequested;

function Opened(GUIComponent sender)
{
    local float width, height;

    super.Opened(sender);
    width = FMin(600.0, Controller.ResX - 24.0);
    height = FMin(410.0, Controller.ResY - 24.0);
    SetPosition((Controller.ResX - width)*0.5, (Controller.ResY - height)*0.5, width, height, true);
    bInit = false;
}

final function Setup(BTClient_ClientReplication client)
{
    Client = client;
    bInviteRequested = false;
}

private function SetVisible(GUIComponent component, bool bVisible)
{
    if (component.bVisible != bVisible) {
        component.SetVisibility(bVisible);
    }
}

private function SetPrimary(string caption, bool bEnabled, bool bVisible)
{
    PrimaryButton.Caption = caption;
    SetVisible(PrimaryButton, bVisible);
    if (bEnabled && PrimaryButton.MenuState == MSAT_Disabled) {
        PrimaryButton.EnableMe();
    } else if (!bEnabled && PrimaryButton.MenuState != MSAT_Disabled) {
        PrimaryButton.DisableMe();
    }
}

private function SetErrorDetail(string message)
{
    local int splitAt, i;

    if (Len(message) <= 68) {
        InstructionOne = message;
        InstructionTwo = "";
        return;
    }
    splitAt = 68;
    for (i = splitAt; i > 40; --i) {
        if (Mid(message, i, 1) == " ") {
            splitAt = i;
            break;
        }
    }
    InstructionOne = Left(message, splitAt);
    InstructionTwo = Mid(message, splitAt + 1);
}

private function bool DrawInstructions(Canvas C)
{
    local GUIFont menuFont;
    local Font oldFont;
    local Color oldColor;
    local byte oldStyle;
    local array<string> lines;
    local float x, y, width, bottom, textWidth, lineHeight;
    local int paragraph, i;
    local string message;

    x = InstructionArea.ActualLeft();
    y = InstructionArea.ActualTop();
    width = InstructionArea.ActualWidth();
    bottom = y + InstructionArea.ActualHeight();
    if (width <= 0 || bottom <= y) {
        return true;
    }

    oldFont = C.Font;
    oldColor = C.DrawColor;
    oldStyle = C.Style;
    menuFont = Controller.GetMenuFont("UT2SmallFont");
    if (menuFont != none) {
        // The dialog has a fixed pixel size even on large displays.
        C.Font = menuFont.GetFont(Min(Controller.ResX, 1024));
    }
    C.Style = 1;
    C.DrawColor = class'Canvas'.static.MakeColor(183, 199, 213, 255);
    C.StrLen("Ag", textWidth, lineHeight);
    lineHeight += 2;
    for (paragraph = 0; paragraph < 2; ++paragraph) {
        message = InstructionOne;
        if (paragraph == 1) {
            message = InstructionTwo;
        }
        if (message == "") {
            continue;
        }
        lines.Length = 0;
        C.WrapStringToArray(message, lines, width);
        for (i = 0; i < lines.Length && y + lineHeight <= bottom; ++i) {
            if (y + 2 * lineHeight > bottom && (i + 1 < lines.Length || (paragraph == 0 && InstructionTwo != ""))) {
                lines[i] = class'BTStaticUtils'.static.FitMessageText(C, lines[i], width, true);
            }
            C.SetPos(x, y);
            C.DrawTextClipped(lines[i]);
            y += lineHeight;
        }
    }
    C.Font = oldFont;
    C.DrawColor = oldColor;
    C.Style = oldStyle;
    return true;
}

private function bool UpdateDialog(Canvas C)
{
    local bool bPending, bCode, bInvite;
    local int seconds;
    local string command;

    if (Client == none || Client.bDeleteMe) {
        Client = class'BTClient_ClientReplication'.static.GetRep(PlayerOwner());
        bInviteRequested = false;
    }
    if (Client != none && Client.bDiscordAvailable && Client.DiscordProfile.Username == "" && !bInviteRequested) {
        bInviteRequested = true;
        Client.DiscordInviteCode = "";
        Client.ServerRequestDiscordInvite();
    }
    bPending = Client != none && Client.DiscordLinkState >= 1 && Client.DiscordLinkState <= 3;
    bCode = Client != none && Client.DiscordLinkState == 2 && Client.DiscordLinkCode != "";
    if (bCode) {
        seconds = Max(0, int(Client.DiscordCodeExpiresAt - PlayerOwner().Level.TimeSeconds));
        bCode = seconds > 0;
    }
    SetVisible(CancelButton, bPending && Client != none && Client.DiscordProfile.Username == ""
        && !(Client.DiscordLinkState == 2 && !bCode));
    SetVisible(CommandField, bCode);
    SetVisible(DetailLabel, bCode);
    bInvite = Client != none && Client.bDiscordAvailable && Client.DiscordProfile.Username == ""
        && class'BTClient_DiscordLinkReplication'.static.IsDiscordInviteCode(Client.DiscordInviteCode);
    SetVisible(InviteLabel, bInvite);
    SetVisible(InviteButton, bInvite);
    if (bInvite) {
        InviteLabel.Caption = "https://discord.gg/" $ Client.DiscordInviteCode;
    }
    if (bCode) {
        command = "/link code:" $ Client.DiscordLinkCode;
        if (CommandField.GetText() != command) {
            CommandField.SetText(command);
        }
        DetailLabel.Caption = "Code expires in " $ seconds $ "s. Keep it private.";
    }

    if (Client == none || !Client.bDiscordAvailable) {
        StatusLabel.Caption = "Discord linking unavailable";
        StatusLabel.TextColor = class'Canvas'.static.MakeColor(255, 190, 90, 255);
        InstructionOne = "This server has not enabled Discord linking.";
        InstructionTwo = "Ask the server administrator to configure the Trials relay.";
        SetPrimary("Link Discord", false, false);
    } else if (Client.DiscordProfile.Username != "") {
        StatusLabel.Caption = "Discord linked";
        StatusLabel.TextColor = class'Canvas'.static.MakeColor(99, 205, 181, 255);
        InstructionOne = Client.DiscordProfile.DisplayName $ " (@" $ Client.DiscordProfile.Username $ ")";
        InstructionTwo = "Manage record DMs with /notifications in Discord. Player linking is separate.";
        SetPrimary("View Discord Profile", Client.DiscordProfile.UserId != "", true);
    } else if (Client.DiscordLinkState == 1) {
        StatusLabel.Caption = "Requesting a code";
        StatusLabel.TextColor = class'Canvas'.static.MakeColor(158, 197, 214, 255);
        InstructionOne = "Connecting to the Trials Discord service...";
        InstructionTwo = "";
        SetPrimary("Link Discord", false, true);
    } else if (bCode) {
        StatusLabel.Caption = "Code ready";
        StatusLabel.TextColor = class'Canvas'.static.MakeColor(99, 205, 181, 255);
        InstructionOne = "Paste the command into a channel on the Trials Discord.";
        InstructionTwo = "Return here after Discord approves the code.";
        SetPrimary("Copy command", true, true);
    } else if (Client.DiscordLinkState == 3) {
        StatusLabel.Caption = "Approval received";
        StatusLabel.TextColor = class'Canvas'.static.MakeColor(99, 205, 181, 255);
        SetErrorDetail(Client.DiscordLinkMessage);
        SetPrimary("Confirm link", true, true);
    } else if (Client.DiscordLinkState == 5 || (Client.DiscordLinkState == 2 && !bCode)) {
        StatusLabel.Caption = "Link request ended";
        StatusLabel.TextColor = class'Canvas'.static.MakeColor(255, 190, 90, 255);
        if (Client.DiscordLinkState == 5) {
            SetErrorDetail(Client.DiscordLinkMessage);
            SetPrimary("Link Discord", true, true);
        } else {
            InstructionOne = "The code has expired.";
            InstructionTwo = "Cancel this request to get a new code.";
            SetPrimary("Cancel request", true, true);
        }
    } else {
        StatusLabel.Caption = "Discord not linked";
        StatusLabel.TextColor = class'Canvas'.static.MakeColor(238, 244, 250, 255);
        InstructionOne = "Link Discord to receive private record notifications and restore this link on join.";
        InstructionTwo = "To link your Trials player, use Link player and enter the code in Account on the Trials site.";
        SetPrimary("Link Discord", true, true);
    }
    return true;
}

private function bool HandleButton(GUIComponent sender)
{
    if (sender == CloseButton) {
        Controller.CloseMenu(true);
        return true;
    }
    if (sender == InviteButton && Client != none) {
        return class'BTClient_DiscordLinkReplication'.static.OpenDiscordInvite(PlayerOwner(), Client.DiscordInviteCode);
    }
    if (sender == PrimaryButton && Client != none && Client.DiscordProfile.Username != "") {
        return class'BTClient_DiscordLinkReplication'.static.OpenDiscordProfile(PlayerOwner(), Client.DiscordProfile.UserId);
    }
    if (Client == none || !Client.bDiscordAvailable || Client.DiscordProfile.Username != "") {
        return false;
    }
    if (sender == CancelButton) {
        PlayerOwner().ConsoleCommand("mutate discordcancel");
        return true;
    }
    if (sender != PrimaryButton) {
        return false;
    }
    if (Client.DiscordLinkState == 2 && Client.DiscordLinkCode != "") {
        if (Client.DiscordCodeExpiresAt <= PlayerOwner().Level.TimeSeconds) {
            PlayerOwner().ConsoleCommand("mutate discordcancel");
        } else {
            PlayerOwner().CopyToClipboard("/link code:" $ Client.DiscordLinkCode);
        }
    } else if (Client.DiscordLinkState == 3) {
        PlayerOwner().ConsoleCommand("mutate discordconfirm");
    } else if (Client.DiscordLinkState != 1) {
        Client.DiscordLinkState = 1;
        Client.DiscordLinkMessage = "Requesting a Discord code...";
        Client.DiscordLinkCode = "";
        PlayerOwner().ConsoleCommand("mutate discordlinkui");
    }
    return true;
}

event Free()
{
    Client = none;
    super.Free();
}

defaultproperties
{
    WindowName="Competitor Discord Link"
    WinLeft=0.30
    WinTop=0.35
    WinWidth=600
    WinHeight=410
    bAllowedAsLast=true
    bResizeWidthAllowed=false
    bResizeHeightAllowed=false
    bMoveAllowed=false
    OnPreDraw=UpdateDialog

    Begin Object Class=BTGUI_SectionPanel Name=oWindowBackground
        HeaderHeight=0
        bUseGradient=true
        bDrawBorder=false
        BodyTint=(R=6,G=24,B=43,A=255)
        GradientTint=(R=14,G=43,B=64,A=255)
        WinLeft=0.0
        WinTop=0.0
        WinWidth=1.0
        WinHeight=1.0
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.05
    End Object
    WindowBackground=oWindowBackground

    Begin Object Class=BTGUI_SectionPanel Name=oLinkFrame
        Caption="DISCORD ACCOUNT"
        HeaderHeight=26
        bUseGradient=false
        bDrawBody=true
        WinLeft=0.04
        WinTop=0.13
        WinWidth=0.92
        WinHeight=0.68
        RenderWeight=0.10
    End Object
    LinkFrame=oLinkFrame

    Begin Object Class=GUILabel Name=oStatus
        Caption="Discord not linked"
        TextColor=(R=238,G=244,B=250,A=255)
        FontScale=FNS_Small
        WinLeft=0.07
        WinTop=0.24
        WinWidth=0.86
        WinHeight=0.09
    End Object
    StatusLabel=oStatus

    Begin Object Class=GUILabel Name=oInstructions
        WinLeft=0.07
        WinTop=0.34
        WinWidth=0.86
        WinHeight=0.19
        OnDraw=DrawInstructions
    End Object
    InstructionArea=oInstructions

    Begin Object Class=GUIEditBox Name=oCommand
        WinLeft=0.07
        WinTop=0.53
        WinWidth=0.86
        WinHeight=0.085
        bReadOnly=true
        FontScale=FNS_Small
        StyleName="BTEditBox"
        Hint="Submit this command in the configured Discord server."
    End Object
    CommandField=oCommand

    Begin Object Class=GUILabel Name=oDetail
        TextColor=(R=158,G=197,B=214,A=255)
        FontScale=FNS_Small
        WinLeft=0.07
        WinTop=0.62
        WinWidth=0.86
        WinHeight=0.07
    End Object
    DetailLabel=oDetail

    Begin Object Class=GUILabel Name=oInviteLabel
        TextColor=(R=112,G=211,B=227,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        WinLeft=0.07
        WinTop=0.72
        WinWidth=0.61
        WinHeight=0.075
    End Object
    InviteLabel=oInviteLabel

    Begin Object Class=GUIButton Name=oInvite
        Caption="Open Discord"
        FontScale=FNS_Small
        StyleName="BTSecondaryButton"
        WinLeft=0.69
        WinTop=0.715
        WinWidth=0.27
        WinHeight=0.085
        TabOrder=0
        OnClick=HandleButton
    End Object
    InviteButton=oInvite

    Begin Object Class=GUIButton Name=oPrimary
        Caption="Link Discord"
        FontScale=FNS_Small
        StyleName="BTPrimaryButton"
        WinLeft=0.04
        WinTop=0.85
        WinWidth=0.42
        WinHeight=0.11
        TabOrder=1
        OnClick=HandleButton
    End Object
    PrimaryButton=oPrimary

    Begin Object Class=GUIButton Name=oCancel
        Caption="Cancel request"
        FontScale=FNS_Small
        StyleName="BTSecondaryButton"
        WinLeft=0.48
        WinTop=0.85
        WinWidth=0.23
        WinHeight=0.11
        TabOrder=2
        OnClick=HandleButton
    End Object
    CancelButton=oCancel

    Begin Object Class=GUIButton Name=oClose
        Caption="Close"
        FontScale=FNS_Small
        StyleName="BTSecondaryButton"
        WinLeft=0.73
        WinTop=0.85
        WinWidth=0.23
        WinHeight=0.11
        TabOrder=3
        OnClick=HandleButton
    End Object
    CloseButton=oClose
}
