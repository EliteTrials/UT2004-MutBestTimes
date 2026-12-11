// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_ColorDialog extends BTGUI_ScoreboardBase;

var automated BTGUI_PreferredColorDisplay ColorPreview;
var automated BTGUI_SectionPanel WindowBackground, PreviewFrame, ChannelsFrame;
var automated GUILabel l_Red, l_Green, l_Blue, l_Alpha;
var automated GUILabel v_Red, v_Green, v_Blue, v_Alpha;
var automated BTGUI_ColorSlider s_Red, s_Green, s_Blue, s_Alpha;
var automated GUIButton b_Apply, b_Cancel;

final static function Color GetPreferedColor(PlayerController PC)
{
    local BTClient_ClientReplication CRI;

    if (PC != none && PC.PlayerReplicationInfo != none) {
        CRI = class'BTClient_ClientReplication'.static.GetRep(PC);
        if (CRI != none) {
            return CRI.PreferedColor;
        }
    }

    return class'HUD'.default.WhiteColor;
}

function Opened(GUIComponent sender)
{
    super.Opened(sender);
    SetDefaultPosition();
    UpdateSliderValues(class'BTClient_Config'.static.FindSavedData().PreferedColor);
}

function SetDefaultPosition()
{
    local float W, H;

    // FloatingWindow otherwise restores its saved size on the first draw.
    W = FMin(600, Controller.ResX - 24);
    H = FMin(420, Controller.ResY - 24);
    SetPosition((Controller.ResX - W)*0.5, (Controller.ResY - H)*0.5, W, H, true);
    bInit = false;
}

function UpdateSliderValues(Color newValue)
{
    s_Red.SetValue(newValue.R);
    s_Green.SetValue(newValue.G);
    s_Blue.SetValue(newValue.B);
    s_Alpha.SetValue(newValue.A);
    InternalOnColorChanged(none);
}

function InternalOnColorChanged(GUIComponent sender)
{
    local Color value;

    value.R = byte(s_Red.Value);
    value.G = byte(s_Green.Value);
    value.B = byte(s_Blue.Value);
    value.A = byte(s_Alpha.Value);
    ColorPreview.PreviewColor = value;
    v_Red.Caption = string(value.R);
    v_Green.Caption = string(value.G);
    v_Blue.Caption = string(value.B);
    v_Alpha.Caption = string(value.A);
}

function bool InternalOnClick(GUIComponent sender)
{
    if (sender == b_Apply) {
        class'BTClient_Config'.static.FindSavedData().PreferedColor = ColorPreview.PreviewColor;
        PlayerOwner().ConsoleCommand("UpdatePreferedColor");
        Controller.CloseMenu(false);

        return true;
    }

    if (sender == b_Cancel) {
        Controller.CloseMenu(true);

        return true;
    }

    return false;
}

defaultproperties
{
    WinLeft=0.3
    WinTop=0.3
    WinWidth=600
    WinHeight=420
    WindowName="BestTimes Change Color"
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
        WinLeft=0.01
        WinTop=0.06
        WinWidth=0.98
        WinHeight=0.93
        RenderWeight=0.05
    End Object
    WindowBackground=oWindowBackground

    Begin Object Class=BTGUI_SectionPanel Name=oPreviewFrame
        Caption="COLOR PREVIEW"
        HeaderHeight=26
        bUseGradient=true
        BodyTint=(R=6,G=24,B=43,A=255)
        GradientTint=(R=14,G=43,B=64,A=255)
        WinLeft=0.04
        WinTop=0.12
        WinWidth=0.92
        WinHeight=0.22
        RenderWeight=0.10
    End Object
    PreviewFrame=oPreviewFrame

    Begin Object Class=BTGUI_PreferredColorDisplay Name=oColorPreview
        Caption="Selected color"
        bUsePreviewColor=true
        WinLeft=0.055
        WinTop=0.195
        WinWidth=0.89
        WinHeight=0.12
        RenderWeight=0.20
    End Object
    ColorPreview=oColorPreview

    Begin Object Class=BTGUI_SectionPanel Name=oChannelsFrame
        Caption="COLOR CHANNELS"
        HeaderHeight=26
        bUseGradient=true
        BodyTint=(R=6,G=24,B=43,A=255)
        GradientTint=(R=14,G=43,B=64,A=255)
        WinLeft=0.04
        WinTop=0.37
        WinWidth=0.92
        WinHeight=0.45
        RenderWeight=0.10
    End Object
    ChannelsFrame=oChannelsFrame

    Begin Object Class=GUILabel Name=oRedLabel
        Caption="Red"
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        WinLeft=0.07
        WinTop=0.46
        WinWidth=0.15
        WinHeight=0.08
    End Object
    l_Red=oRedLabel

    Begin Object Class=BTGUI_ColorSlider Name=oRedSlider
        WinLeft=0.23
        WinTop=0.46
        WinWidth=0.54
        WinHeight=0.07
        TabOrder=0
        SliderTint=(R=255,G=83,B=92,A=255)
        Hint="Red: 0 to 255. Use Left/Right for precise adjustments."
        OnChange=InternalOnColorChanged
    End Object
    s_Red=oRedSlider

    Begin Object Class=GUILabel Name=oRedValue
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Right
        FontScale=FNS_Small
        WinLeft=0.80
        WinTop=0.46
        WinWidth=0.13
        WinHeight=0.08
    End Object
    v_Red=oRedValue

    Begin Object Class=GUILabel Name=oGreenLabel
        Caption="Green"
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        WinLeft=0.07
        WinTop=0.55
        WinWidth=0.15
        WinHeight=0.08
    End Object
    l_Green=oGreenLabel

    Begin Object Class=BTGUI_ColorSlider Name=oGreenSlider
        WinLeft=0.23
        WinTop=0.55
        WinWidth=0.54
        WinHeight=0.07
        TabOrder=1
        SliderTint=(R=79,G=221,B=148,A=255)
        Hint="Green: 0 to 255. Use Left/Right for precise adjustments."
        OnChange=InternalOnColorChanged
    End Object
    s_Green=oGreenSlider

    Begin Object Class=GUILabel Name=oGreenValue
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Right
        FontScale=FNS_Small
        WinLeft=0.80
        WinTop=0.55
        WinWidth=0.13
        WinHeight=0.08
    End Object
    v_Green=oGreenValue

    Begin Object Class=GUILabel Name=oBlueLabel
        Caption="Blue"
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        WinLeft=0.07
        WinTop=0.64
        WinWidth=0.15
        WinHeight=0.08
    End Object
    l_Blue=oBlueLabel

    Begin Object Class=BTGUI_ColorSlider Name=oBlueSlider
        WinLeft=0.23
        WinTop=0.64
        WinWidth=0.54
        WinHeight=0.07
        TabOrder=2
        SliderTint=(R=77,G=161,B=255,A=255)
        Hint="Blue: 0 to 255. Use Left/Right for precise adjustments."
        OnChange=InternalOnColorChanged
    End Object
    s_Blue=oBlueSlider

    Begin Object Class=GUILabel Name=oBlueValue
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Right
        FontScale=FNS_Small
        WinLeft=0.80
        WinTop=0.64
        WinWidth=0.13
        WinHeight=0.08
    End Object
    v_Blue=oBlueValue

    Begin Object Class=GUILabel Name=oAlphaLabel
        Caption="Alpha"
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        WinLeft=0.07
        WinTop=0.73
        WinWidth=0.15
        WinHeight=0.08
    End Object
    l_Alpha=oAlphaLabel

    Begin Object Class=BTGUI_ColorSlider Name=oAlphaSlider
        WinLeft=0.23
        WinTop=0.73
        WinWidth=0.54
        WinHeight=0.07
        TabOrder=3
        SliderTint=(R=125,G=222,B=233,A=255)
        Hint="Alpha: 0 is transparent; 255 is opaque. The checkerboard shows transparency."
        OnChange=InternalOnColorChanged
    End Object
    s_Alpha=oAlphaSlider

    Begin Object Class=GUILabel Name=oAlphaValue
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Right
        FontScale=FNS_Small
        WinLeft=0.80
        WinTop=0.73
        WinWidth=0.13
        WinHeight=0.08
    End Object
    v_Alpha=oAlphaValue

    Begin Object Class=GUIButton Name=oApply
        Caption="Apply"
        FontScale=FNS_Small
        StyleName="BTButton"
        WinLeft=0.50
        WinTop=0.86
        WinWidth=0.20
        WinHeight=0.08
        TabOrder=4
        OnClick=InternalOnClick
    End Object
    b_Apply=oApply

    Begin Object Class=GUIButton Name=oCancel
        Caption="Cancel"
        FontScale=FNS_Small
        StyleName="BTButton"
        WinLeft=0.72
        WinTop=0.86
        WinWidth=0.20
        WinHeight=0.08
        TabOrder=5
        OnClick=InternalOnClick
    End Object
    b_Cancel=oCancel
}
