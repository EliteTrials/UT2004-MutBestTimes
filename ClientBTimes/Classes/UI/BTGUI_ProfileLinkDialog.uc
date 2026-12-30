// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_ProfileLinkDialog extends BTGUI_ScoreboardBase;

var private automated BTGUI_SectionPanel WindowBackground, PlayerFrame, LinkFrame;
var private automated BTGUI_WrappedScrollTextBox PlayerInstructions, InstructionArea;
var private automated GUILabel StatusLabel, DetailLabel, InviteLabel;
var private string InstructionOne, InstructionTwo, DisplayedInstructions;
var private automated GUIEditBox CommandField;
var private automated GUIButton PlayerButton, PrimaryButton, CancelButton, CloseButton, InviteButton;
var private BTClient_ClientReplication Client;
var private bool bInviteRequested;

function Opened(GUIComponent sender)
{
    local float width, height;

    super.Opened(sender);
    width = FMin(600.0, Controller.ResX - 24.0);
    height = FMin(540.0, Controller.ResY - 24.0);
    SetPosition((Controller.ResX - width)*0.5, (Controller.ResY - height)*0.5, width, height, true);
    bInit = false;
}

final function Setup(BTClient_ClientReplication client)
{
    Client = client;
    bInviteRequested = false;
    PlayerInstructions.SetContent("Enter the copied code in Account on the Trials site.");
}

private function SetVisible(GUIComponent component, bool bVisible)
{
    if (component.bVisible != bVisible) {
        component.SetVisibility(bVisible);
    }
}

private function SetPrimary(string caption, bool bEnabled, bool bVisible)
{
    if (PrimaryButton.Caption != caption) {
        PrimaryButton.Caption = caption;
    }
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

private function SetPositionIfChanged(GUIComponent component, float x, float y, float width, float height)
{
    if (Abs(component.ActualLeft() - x) > 0.5 || Abs(component.ActualTop() - y) > 0.5
        || Abs(component.ActualWidth() - width) > 0.5 || Abs(component.ActualHeight() - height) > 0.5) {
        component.SetPosition(x, y, width, height, true);
    }
}

private function LayoutDialogSections(Canvas C)
{
    local float x, y, width, height, inviteLabelWidth, inviteButtonLeft, inviteButtonWidth;
    local float buttonTop, buttonHeight, primaryWidth, cancelWidth, closeWidth;

    WindowBackground.ContentBounds(x, y, width, height);
    SetPositionIfChanged(PlayerFrame, x, PlayerFrame.ActualTop(), width, PlayerFrame.ActualHeight());
    SetPositionIfChanged(LinkFrame, x, LinkFrame.ActualTop(), width, LinkFrame.ActualHeight());

    PlayerFrame.ContentBounds(x, y, width, height);
    if (Abs(PlayerInstructions.ActualLeft() - x) > 0.5 || Abs(PlayerInstructions.ActualWidth() - width) > 0.5) {
        PlayerInstructions.SetPosition(x, PlayerInstructions.ActualTop(), width, PlayerInstructions.ActualHeight(), true);
    }
    if (Abs(PlayerButton.ActualLeft() - (x + width - PlayerButton.ActualWidth())) > 0.5) {
        PlayerButton.SetPosition(x + width - PlayerButton.ActualWidth(), PlayerButton.ActualTop(),
            PlayerButton.ActualWidth(), PlayerButton.ActualHeight(), true);
    }

    LinkFrame.ContentBounds(x, y, width, height);
    if (Abs(StatusLabel.ActualLeft() - x) > 0.5 || Abs(StatusLabel.ActualWidth() - width) > 0.5) {
        StatusLabel.SetPosition(x, StatusLabel.ActualTop(), width, StatusLabel.ActualHeight(), true);
    }
    if (Abs(InstructionArea.ActualLeft() - x) > 0.5 || Abs(InstructionArea.ActualWidth() - width) > 0.5) {
        InstructionArea.SetPosition(x, InstructionArea.ActualTop(), width, InstructionArea.ActualHeight(), true);
    }
    if (Abs(CommandField.ActualLeft() - x) > 0.5 || Abs(CommandField.ActualWidth() - width) > 0.5) {
        CommandField.SetPosition(x, CommandField.ActualTop(), width, CommandField.ActualHeight(), true);
    }
    if (Abs(DetailLabel.ActualLeft() - x) > 0.5 || Abs(DetailLabel.ActualWidth() - width) > 0.5) {
        DetailLabel.SetPosition(x, DetailLabel.ActualTop(), width, DetailLabel.ActualHeight(), true);
    }
    inviteLabelWidth = width * 0.61 / 0.86;
    inviteButtonLeft = x + width * (0.69 - 0.07) / 0.86;
    inviteButtonWidth = width * 0.27 / 0.86;
    if (Abs(InviteLabel.ActualLeft() - x) > 0.5 || Abs(InviteLabel.ActualWidth() - inviteLabelWidth) > 0.5) {
        InviteLabel.SetPosition(x, InviteLabel.ActualTop(), inviteLabelWidth, InviteLabel.ActualHeight(), true);
    }
    if (Abs(InviteButton.ActualLeft() - inviteButtonLeft) > 0.5
        || Abs(InviteButton.ActualWidth() - inviteButtonWidth) > 0.5) {
        InviteButton.SetPosition(inviteButtonLeft, InviteButton.ActualTop(), inviteButtonWidth, InviteButton.ActualHeight(), true);
    }

    WindowBackground.ContentBounds(x, y, width, height);
    buttonHeight = PrimaryButton.ActualHeight();
    buttonTop = y + height - buttonHeight;
    primaryWidth = PrimaryButton.ActualWidth();
    cancelWidth = CancelButton.ActualWidth();
    closeWidth = CloseButton.ActualWidth();
    SetPositionIfChanged(PrimaryButton, x, buttonTop, primaryWidth, buttonHeight);
    SetPositionIfChanged(CancelButton, x + primaryWidth + 6.0, buttonTop, cancelWidth, buttonHeight);
    SetPositionIfChanged(CloseButton, x + width - closeWidth, buttonTop, closeWidth, buttonHeight);
}

private function bool UpdateDialog(Canvas C)
{
    local bool bPending, bCode, bInvite;
    local int seconds;
    local string command, instructions;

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
        InstructionTwo = "Manage record DMs with /notifications in Discord.";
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
        InstructionTwo = "";
        SetPrimary("Link Discord", true, true);
    }
    instructions = InstructionOne;
    if (InstructionTwo != "") {
        instructions $= "|" $ InstructionTwo;
    }
    if (instructions != DisplayedInstructions) {
        DisplayedInstructions = instructions;
        InstructionArea.SetContent(instructions);
    }
    LayoutDialogSections(C);
    return true;
}

private function bool HandleButton(GUIComponent sender)
{
    if (sender == CloseButton) {
        Controller.CloseMenu(true);
        return true;
    }
    if (sender == PlayerButton) {
        PlayerOwner().ConsoleCommand("mutate trialslinkcopy");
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
    WindowName="Link Profile"
    WinLeft=0.30
    WinTop=0.35
    WinWidth=600
    WinHeight=540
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

    Begin Object Class=BTGUI_SectionPanel Name=oPlayerFrame
        Caption="TRIALS PLAYER"
        HeaderHeight=26
        bUseGradient=false
        bDrawBody=true
        WinLeft=0.04
        WinTop=0.10
        WinWidth=0.92
        WinHeight=0.22
        RenderWeight=0.10
    End Object
    PlayerFrame=oPlayerFrame

    Begin Object Class=BTGUI_WrappedScrollTextBox Name=oPlayerInstructions
        StyleName="NoBackground"
        FontScale=FNS_Small
        bNoTeletype=true
        WinLeft=0.07
        WinTop=0.16
        WinHeight=0.08
        WinWidth=0.86
        bBoundToParent=true
        bScaleToParent=true
    End Object
    PlayerInstructions=oPlayerInstructions

    Begin Object Class=GUIButton Name=oPlayerButton
        Caption="Copy player code"
        FontScale=FNS_Small
        StyleName="BTPrimaryButton"
        WinLeft=0.49
        WinTop=0.24
        WinWidth=0.44
        WinHeight=0.07
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.40
        TabOrder=0
        OnClick=HandleButton
    End Object
    PlayerButton=oPlayerButton

    Begin Object Class=BTGUI_SectionPanel Name=oLinkFrame
        Caption="DISCORD ACCOUNT"
        HeaderHeight=26
        bUseGradient=false
        bDrawBody=true
        WinLeft=0.04
        WinTop=0.34
        WinWidth=0.92
        WinHeight=0.50
        RenderWeight=0.10
    End Object
    LinkFrame=oLinkFrame

    Begin Object Class=GUILabel Name=oStatus
        Caption="Discord not linked"
        TextColor=(R=238,G=244,B=250,A=255)
        FontScale=FNS_Small
        WinLeft=0.07
        WinTop=0.40
        WinWidth=0.86
        WinHeight=0.065
    End Object
    StatusLabel=oStatus

    Begin Object Class=BTGUI_WrappedScrollTextBox Name=oInstructions
        StyleName="NoBackground"
        FontScale=FNS_Small
        bNoTeletype=true
        WinLeft=0.07
        WinTop=0.48
        WinWidth=0.86
        WinHeight=0.14
        bBoundToParent=true
        bScaleToParent=true
    End Object
    InstructionArea=oInstructions

    Begin Object Class=GUIEditBox Name=oCommand
        WinLeft=0.07
        WinTop=0.62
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
        WinTop=0.70
        WinWidth=0.86
        WinHeight=0.07
    End Object
    DetailLabel=oDetail

    Begin Object Class=GUILabel Name=oInviteLabel
        TextColor=(R=245,G=222,B=179,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        WinLeft=0.07
        WinTop=0.76
        WinWidth=0.61
        WinHeight=0.075
    End Object
    InviteLabel=oInviteLabel

    Begin Object Class=GUIButton Name=oInvite
        Caption="Open Discord"
        FontScale=FNS_Small
        StyleName="BTSecondaryButton"
        WinLeft=0.69
        WinTop=0.755
        WinWidth=0.27
        WinHeight=0.085
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.40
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
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.40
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
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.40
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
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.40
        TabOrder=3
        OnClick=HandleButton
    End Object
    CloseButton=oClose
}
