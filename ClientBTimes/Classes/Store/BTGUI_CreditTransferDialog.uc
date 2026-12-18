// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_CreditTransferDialog extends BTGUI_ScoreboardBase;

var private automated GUIEditBox RecipientField, AmountField;
var private automated GUIButton TransferButton, CancelButton;
var private automated GUILabel RecipientLabel, AmountLabel, StatusLabel;
var private automated BTGUI_SectionPanel WindowBackground, TransferFrame;

function Opened(GUIComponent sender)
{
    local float width, height;

    super.Opened(sender);
    width = FMin(520.0, Controller.ResX - 24.0);
    height = FMin(300.0, Controller.ResY - 24.0);
    SetPosition((Controller.ResX - width)*0.5, (Controller.ResY - height)*0.5, width, height, true);
    bInit = false;
}

private function string TrimRecipient(string value)
{
    while (Left(value, 1) == " ") {
        value = Mid(value, 1);
    }
    while (Right(value, 1) == " ") {
        value = Left(value, Len(value) - 1);
    }
    return value;
}

private function bool IsValidAmount(string value)
{
    local int i, digit;

    if (Len(value) == 0 || Len(value) > 9) {
        return false;
    }
    for (i = 0; i < Len(value); ++i) {
        digit = Asc(Mid(value, i, 1));
        if (digit < 48 || digit > 57) {
            return false;
        }
    }
    return int(value) > 0;
}

private function bool HandleButton(GUIComponent sender)
{
    local string recipient, amount;

    if (sender == CancelButton) {
        Controller.CloseMenu(true);
        return true;
    }
    recipient = TrimRecipient(RecipientField.GetText());
    amount = AmountField.GetText();
    if (recipient == "") {
        StatusLabel.Caption = "Enter the recipient's player name.";
        return false;
    }
    if (!IsValidAmount(amount)) {
        StatusLabel.Caption = "Enter a whole number of credits greater than zero.";
        return false;
    }
    PlayerOwner().ServerMutate("TradeCurrency" @ recipient @ amount);
    Controller.CloseMenu(true);
    return true;
}

defaultproperties
{
    WindowName="Transfer Liandri Credits"
    WinWidth=520
    WinHeight=300
    bAllowedAsLast=true
    bResizeWidthAllowed=false
    bResizeHeightAllowed=false
    bMoveAllowed=false

    Begin Object Class=BTGUI_SectionPanel Name=oBackground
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
    WindowBackground=oBackground

    Begin Object Class=BTGUI_SectionPanel Name=oFrame
        Caption="CREDIT TRANSFER"
        HeaderHeight=26
        bUseGradient=false
        bDrawBody=true
        WinLeft=0.04
        WinTop=0.13
        WinWidth=0.92
        WinHeight=0.65
        RenderWeight=0.10
    End Object
    TransferFrame=oFrame

    Begin Object Class=GUILabel Name=oRecipientLabel
        Caption="Recipient"
        TextColor=(R=218,G=231,B=244,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        WinLeft=0.07
        WinTop=0.26
        WinWidth=0.86
        WinHeight=0.08
    End Object
    RecipientLabel=oRecipientLabel
    Begin Object Class=GUIEditBox Name=oRecipient
        StyleName="BTEditBox"
        Hint="Player name"
        WinLeft=0.07
        WinTop=0.35
        WinWidth=0.86
        WinHeight=0.12
        TabOrder=0
    End Object
    RecipientField=oRecipient
    Begin Object Class=GUILabel Name=oAmountLabel
        Caption="Amount of Liandri Credits"
        TextColor=(R=218,G=231,B=244,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        WinLeft=0.07
        WinTop=0.49
        WinWidth=0.86
        WinHeight=0.08
    End Object
    AmountLabel=oAmountLabel
    Begin Object Class=GUIEditBox Name=oAmount
        StyleName="BTEditBox"
        Hint="Amount to send"
        WinLeft=0.07
        WinTop=0.58
        WinWidth=0.86
        WinHeight=0.12
        TabOrder=1
    End Object
    AmountField=oAmount
    Begin Object Class=GUILabel Name=oStatus
        Caption="A 20% transfer fee applies."
        TextColor=(R=255,G=209,B=104,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        WinLeft=0.07
        WinTop=0.71
        WinWidth=0.86
        WinHeight=0.07
    End Object
    StatusLabel=oStatus
    Begin Object Class=GUIButton Name=oTransfer
        Caption="Transfer Credits"
        StyleName="BTPrimaryButton"
        FontScale=FNS_Small
        WinLeft=0.35
        WinTop=0.82
        WinWidth=0.38
        WinHeight=0.12
        TabOrder=2
        OnClick=HandleButton
    End Object
    TransferButton=oTransfer
    Begin Object Class=GUIButton Name=oCancel
        Caption="Cancel"
        StyleName="BTSecondaryButton"
        FontScale=FNS_Small
        WinLeft=0.75
        WinTop=0.82
        WinWidth=0.21
        WinHeight=0.12
        TabOrder=3
        OnClick=HandleButton
    End Object
    CancelButton=oCancel
}
