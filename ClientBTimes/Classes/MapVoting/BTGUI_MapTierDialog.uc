class BTGUI_MapTierDialog extends BTGUI_ScoreboardBase;

var private automated BTGUI_SectionPanel WindowBackground, TierFrame;
var private automated GUILabel TierLabel;
var private automated GUILabel MapLabel, StatusLabel;
var private automated GUIEditBox TierField;
var private automated GUIButton SaveButton, CancelButton;
var private BTClient_VRI VoteRI;
var private BTClient_VRI.MapVoteItem MapItem;
var private int PendingRequest;

function Opened(GUIComponent sender)
{
    super.Opened(sender);
    SetDefaultPosition();
}

function SetDefaultPosition()
{
    local float width, height;

    width = FMin(600.0, Controller.ResX - 24.0);
    height = FMin(286.0, Controller.ResY - 24.0);
    SetPosition((Controller.ResX - width)*0.5, (Controller.ResY - height)*0.5, width, height, true);
    bInit = false;
}

final function Setup(BTClient_VRI source, BTClient_VRI.MapVoteItem item)
{
    local string tierText;
    local int decimalAt;

    VoteRI = source;
    MapItem = item;
    VoteRI.OnMapVoteTierResult = ReceiveTierResult;
    MapLabel.Caption = item.MapName;
    tierText = string(item.Tier);
    decimalAt = InStr(tierText, ".");
    if (decimalAt != -1) {
        tierText = Left(tierText, decimalAt + 3);
    }
    TierField.SetText(tierText);
}

event Free()
{
    if (VoteRI != none) {
        if (!VoteRI.bDeleteMe) {
            VoteRI.OnMapVoteTierResult = none;
        }
    }
    VoteRI = none;
    super.Free();
}

private function bool ParseTier(string value, out float tier)
{
    local int i, decimalAt, digits;
    local string character;

    value = Repl(value, ",", ".");
    decimalAt = -1;
    for (i = 0; i < Len(value); ++i) {
        character = Mid(value, i, 1);
        if (InStr("0123456789", character) != -1) {
            ++digits;
        } else if (character == "." && decimalAt == -1) {
            decimalAt = i;
        } else {
            return false;
        }
    }
    if (digits == 0 || (decimalAt >= 0 && Len(value) - decimalAt > 3)) {
        return false;
    }
    tier = float(value);
    return tier >= 0.0 && tier <= 12.0;
}

private function bool SaveTier(GUIComponent sender)
{
    local float tier;

    if (VoteRI == none || PendingRequest != 0) {
        return false;
    }
    if (!ParseTier(TierField.GetText(), tier)) {
        StatusLabel.Caption = "Use 0 to 12 with up to two decimal places.";
        return true;
    }

    PendingRequest = ++VoteRI.MapVoteTierRequestSerial;
    SaveButton.DisableMe();
    StatusLabel.Caption = "Saving tier...";
    VoteRI.ServerSetMapVoteTier(PendingRequest, MapItem.VoteIndex, MapItem.MapName, MapItem.Tier, tier);
    return true;
}

private function ReceiveTierResult(int requestId, string errorText)
{
    if (requestId != PendingRequest) {
        return;
    }
    PendingRequest = 0;
    if (errorText == "") {
        Controller.CloseMenu(false);
        return;
    }
    StatusLabel.Caption = errorText;
    SaveButton.EnableMe();
}

private function bool CancelEdit(GUIComponent sender)
{
    Controller.CloseMenu(true);
    return true;
}

defaultproperties
{
    WindowName="BestTimes Edit Map Tier"
    WinLeft=0.30
    WinTop=0.35
    WinWidth=600
    WinHeight=286
    bAllowedAsLast=true
    bResizeWidthAllowed=false
    bResizeHeightAllowed=false
    bMoveAllowed=false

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

    Begin Object Class=BTGUI_SectionPanel Name=oTierFrame
        Caption="DIFFICULTY"
        HeaderHeight=26
        bUseGradient=false
        bDrawBody=true
        WinLeft=0.01
        WinTop=0.17
        WinWidth=0.98
        WinHeight=0.68
        RenderWeight=0.10
    End Object
    TierFrame=oTierFrame

    Begin Object Class=GUILabel Name=oMapLabel
        WinLeft=0.021667
        WinTop=0.30
        WinWidth=0.956666
        WinHeight=0.12
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
    End Object
    MapLabel=oMapLabel

    Begin Object Class=GUILabel Name=oTierLabel
        Caption="Tier"
        WinLeft=0.021667
        WinTop=0.45
        WinWidth=0.14
        WinHeight=0.12
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
    End Object
    TierLabel=oTierLabel

    Begin Object Class=GUIEditBox Name=oTierField
        WinLeft=0.171667
        WinTop=0.45
        WinWidth=0.22
        WinHeight=0.12
        TabOrder=0
        FontScale=FNS_Small
        MaxWidth=5
        bFloatOnly=true
        Hint="Map tier from 0 to 12"
        StyleName="BTEditBox"
    End Object
    TierField=oTierField

    Begin Object Class=GUILabel Name=oStatusLabel
        WinLeft=0.021667
        WinTop=0.60
        WinWidth=0.956666
        WinHeight=0.10
        Caption="Use 0 to mark the map as Unrated."
        TextColor=(R=183,G=199,B=213,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
    End Object
    StatusLabel=oStatusLabel

    Begin Object Class=GUIButton Name=oSaveButton
        Caption="Apply"
        FontScale=FNS_Small
        WinLeft=0.58
        WinTop=0.87
        WinWidth=0.20
        WinHeight=0.11
        TabOrder=1
        StyleName="BTButton"
        OnClick=SaveTier
    End Object
    SaveButton=oSaveButton

    Begin Object Class=GUIButton Name=oCancelButton
        Caption="Cancel"
        FontScale=FNS_Small
        WinLeft=0.79
        WinTop=0.87
        WinWidth=0.20
        WinHeight=0.11
        TabOrder=2
        StyleName="BTButton"
        OnClick=CancelEdit
    End Object
    CancelButton=oCancelButton
}
