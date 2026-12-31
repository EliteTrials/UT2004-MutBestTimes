//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_ColorSlider extends GUISlider;

var() Color SliderTint;

static function DrawRect(Canvas C, float X, float Y, float W, float H, Color Tint)
{
    if (W <= 0 || H <= 0) {
        return;
    }

    C.DrawColor = Tint;
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);
}

static function DrawOutline(Canvas C, float X, float Y, float W, float H, float BorderWidth, Color Tint)
{
    DrawRect(C, X, Y, W, BorderWidth, Tint);
    DrawRect(C, X, Y + H - BorderWidth, W, BorderWidth, Tint);
    DrawRect(C, X, Y + BorderWidth, BorderWidth, H - BorderWidth*2, Tint);
    DrawRect(C, X + W - BorderWidth, Y + BorderWidth, BorderWidth, H - BorderWidth*2, Tint);
}

function bool InternalOnDraw(Canvas C)
{
    local float W, H, normalizedValue, markerPosition, trackX, trackY, trackWidth, thumbWidth, markerHeight;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local Color oldDrawColor, fillColor, borderColor, bodyColor;
    local ColorModifier fillModifier;

    W = ActualWidth();
    H = ActualHeight();
    if (W <= MarkerWidth + 4 || H < 12) {
        return true;
    }

    normalizedValue = 0;
    if (MaxValue > MinValue) {
        normalizedValue = FClamp((Value - MinValue) / (MaxValue - MinValue), 0.0, 1.0);
    }
    thumbWidth = FMin(MarkerWidth - 2, 24.0);
    markerHeight = H - 4;
    trackX = MarkerWidth*0.5;
    trackWidth = W - MarkerWidth;
    trackY = (H - 10)*0.5;
    markerPosition = trackX + trackWidth*normalizedValue;

    fillColor = SliderTint;
    fillModifier = ColorModifier(FillImage);
    if (fillModifier != none) {
        fillColor = fillModifier.Color;
    }
    fillColor.A = 255;
    borderColor = #0x46A7D7FF;
    if (MenuState == eMenuState.MSAT_Watched || MenuState == eMenuState.MSAT_Focused) {
        borderColor = #0xFFD21FFF;
    }
    bodyColor = #0x06182BFF;
    if (MenuState == eMenuState.MSAT_Disabled) {
        fillColor.A = 112;
        borderColor.A = 112;
    }

    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;
    C.SetOrigin(ActualLeft(), ActualTop());
    C.SetClip(W, H);
    C.Style = 1;

    DrawRect(C, trackX, trackY, trackWidth, 10, bodyColor);
    DrawOutline(C, trackX, trackY, trackWidth, 10, 1, #0x28617AFF);
    DrawRect(C, trackX + 2, trackY + 3, trackWidth - 4, 4, #0x102F48FF);
    DrawRect(C, trackX + 2, trackY + 3, (trackWidth - 4)*normalizedValue, 4, fillColor);

    DrawRect(C, markerPosition - thumbWidth*0.5, (H - markerHeight)*0.5, thumbWidth, markerHeight, bodyColor);
    DrawOutline(C, markerPosition - thumbWidth*0.5, (H - markerHeight)*0.5, thumbWidth, markerHeight, 2, borderColor);
    DrawRect(C, markerPosition - 1, (H - markerHeight)*0.5 + 5, 2, markerHeight - 10, fillColor);

    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    return true;
}

function bool InternalCapturedMouseMove(float deltaX, float deltaY)
{
    local bool bHandled;

    bHandled = super.InternalCapturedMouseMove(deltaX, deltaY);
    OnChange(self);

    return bHandled;
}

function bool InternalOnKeyEvent(out byte Key, out byte State, float delta)
{
    if (bReadOnly || State != 1) {
        return false;
    }

    switch (Key) {
        case 0x25:
            SetValue(Value - 1);
            break;

        case 0x27:
            SetValue(Value + 1);
            break;

        case 0x24:
            SetValue(MinValue);
            break;

        case 0x23:
            SetValue(MaxValue);
            break;

        default:
            return super.InternalOnKeyEvent(Key, State, delta);
    }

    OnChange(self);

    return true;
}

defaultproperties
{
    MinValue=0
    MaxValue=255
    bIntSlider=true
    bShowCaption=false
    bShowMarker=false
    MarkerWidth=24
    StyleName="NoBackground"
    BarStyleName="NoBackground"
    FillImage=none
    SliderTint=(R=125,G=222,B=233,A=255)
    OnCapturedMouseMove=InternalCapturedMouseMove
    OnKeyEvent=InternalOnKeyEvent
    OnDraw=InternalOnDraw
}

#include classes/BTColorHashUtil.uci
