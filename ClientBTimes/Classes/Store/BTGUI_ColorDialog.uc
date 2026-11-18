// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_ColorDialog extends FloatingWindow;

var automated BTGUI_PreferredColorDisplay ColorPreview;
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
    W = FMin(440, Controller.ResX - 24);
    H = FMin(300, Controller.ResY - 24);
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
    v_Alpha.Caption = string(Round(float(value.A)*100/255)) $ "%";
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
    WinWidth=440
    WinHeight=300
    WindowName="Preferred Color"
    bAllowedAsLast=true
    bResizeWidthAllowed=false
    bResizeHeightAllowed=false
    bMoveAllowed=false

    Begin Object Class=BTGUI_PreferredColorDisplay Name=oColorPreview
        Caption="Preview"
        bUsePreviewColor=true
        WinLeft=0.04
        WinTop=0.12
        WinWidth=0.92
        WinHeight=0.16
    End Object
    ColorPreview=oColorPreview

    Begin Object Class=GUILabel Name=oRedLabel
        Caption="Red"
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        WinLeft=0.04
        WinTop=0.31
        WinWidth=0.20
        WinHeight=0.08
    End Object
    l_Red=oRedLabel

    Begin Object Class=BTGUI_ColorSlider Name=oRedSlider
        WinLeft=0.26
        WinTop=0.31
        WinWidth=0.49
        WinHeight=0.08
        TabOrder=0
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
        WinTop=0.31
        WinWidth=0.16
        WinHeight=0.08
    End Object
    v_Red=oRedValue

    Begin Object Class=GUILabel Name=oGreenLabel
        Caption="Green"
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        WinLeft=0.04
        WinTop=0.435
        WinWidth=0.20
        WinHeight=0.08
    End Object
    l_Green=oGreenLabel

    Begin Object Class=BTGUI_ColorSlider Name=oGreenSlider
        WinLeft=0.26
        WinTop=0.435
        WinWidth=0.49
        WinHeight=0.08
        TabOrder=1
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
        WinTop=0.435
        WinWidth=0.16
        WinHeight=0.08
    End Object
    v_Green=oGreenValue

    Begin Object Class=GUILabel Name=oBlueLabel
        Caption="Blue"
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        WinLeft=0.04
        WinTop=0.56
        WinWidth=0.20
        WinHeight=0.08
    End Object
    l_Blue=oBlueLabel

    Begin Object Class=BTGUI_ColorSlider Name=oBlueSlider
        WinLeft=0.26
        WinTop=0.56
        WinWidth=0.49
        WinHeight=0.08
        TabOrder=2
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
        WinTop=0.56
        WinWidth=0.16
        WinHeight=0.08
    End Object
    v_Blue=oBlueValue

    Begin Object Class=GUILabel Name=oAlphaLabel
        Caption="Opacity"
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
        WinLeft=0.04
        WinTop=0.685
        WinWidth=0.20
        WinHeight=0.08
    End Object
    l_Alpha=oAlphaLabel

    Begin Object Class=BTGUI_ColorSlider Name=oAlphaSlider
        WinLeft=0.26
        WinTop=0.685
        WinWidth=0.49
        WinHeight=0.08
        TabOrder=3
        Hint="Opacity: transparent to solid. The checkerboard shows transparency."
        OnChange=InternalOnColorChanged
    End Object
    s_Alpha=oAlphaSlider

    Begin Object Class=GUILabel Name=oAlphaValue
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Right
        FontScale=FNS_Small
        WinLeft=0.80
        WinTop=0.685
        WinWidth=0.16
        WinHeight=0.08
    End Object
    v_Alpha=oAlphaValue

    Begin Object Class=GUIButton Name=oApply
        Caption="Apply"
        FontScale=FNS_Small
        StyleName="BTButton"
        WinLeft=0.48
        WinTop=0.85
        WinWidth=0.22
        WinHeight=0.095
        TabOrder=4
        OnClick=InternalOnClick
    End Object
    b_Apply=oApply

    Begin Object Class=GUIButton Name=oCancel
        Caption="Cancel"
        FontScale=FNS_Small
        StyleName="BTButton"
        WinLeft=0.74
        WinTop=0.85
        WinWidth=0.22
        WinHeight=0.095
        TabOrder=5
        OnClick=InternalOnClick
    End Object
    b_Cancel=oCancel
}
