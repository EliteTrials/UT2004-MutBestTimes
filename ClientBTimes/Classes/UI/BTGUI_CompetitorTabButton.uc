//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_CompetitorTabButton extends GUIButton;

var Texture Icon;
var bool bSelected;
var private float GradientStrength, LastGradientUpdate;

final static preoperator Color #(int rgbInt)
{
    local Color colorValue;

    colorValue.R = rgbInt >> 24;
    colorValue.G = rgbInt >> 16;
    colorValue.B = rgbInt >> 8;
    colorValue.A = rgbInt & 255;
    return colorValue;
}

function InternalOnRendered(Canvas C)
{
    local float width, height, iconSize, oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local float now, deltaTime, targetStrength;
    local byte oldStyle;
    local bool bHovered;
    local Color oldDrawColor, iconTint;

    width = ActualWidth();
    height = ActualHeight();
    bHovered = Controller.MouseX >= ActualLeft() && Controller.MouseX <= ActualLeft() + width
        && Controller.MouseY >= ActualTop() && Controller.MouseY <= ActualTop() + height;
    now = Controller.ViewportOwner.Actor.Level.TimeSeconds;
    if (LastGradientUpdate == 0.0) {
        LastGradientUpdate = now;
    }
    deltaTime = FClamp(now - LastGradientUpdate, 0.0, 0.1);
    LastGradientUpdate = now;
    if (bSelected || MenuState == MSAT_Pressed) {
        targetStrength = 1.0;
    } else if (bHovered) {
        targetStrength = 0.45;
    }
    if (GradientStrength < targetStrength) {
        GradientStrength = FMin(targetStrength, GradientStrength + deltaTime/0.22);
    } else {
        GradientStrength = FMax(targetStrength, GradientStrength - deltaTime/0.18);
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
    C.SetClip(width, height);
    C.Style = 5;
    C.DrawColor = #0x14384BFF;
    if (bSelected)
        C.DrawColor = #0x124B63FF;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);
    // Match the site's vertical tab mask, with a stronger fade for selection.
    if (GradientStrength > 0.0) {
        C.DrawColor = #0x1E5E94FF;
        C.DrawColor.A = byte(255.0*GradientStrength);
        C.SetPos(0, 0);
        C.DrawTileClipped(Texture'VerticalTabGradient', width, height, 0, 0, 512, 64);
    }
    C.DrawColor = #0x1C465AFF;
    if (bSelected)
        C.DrawColor = #0x71C9E8FF;
    else if (bHovered)
        C.DrawColor = #0x287C9BFF;
    C.SetPos(width - 2, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 2, height, 0, 0, 1, 1);

    if (Icon != none) {
        iconSize = FMin(width, height) * 0.68;
        if (bSelected) {
            iconTint = #0xFFFFFFFF;
        } else if (bHovered || MenuState == MSAT_Watched) {
            iconTint = #0xE5F5FFFF;
        } else {
            iconTint = #0xC9C9C9FF;
        }
        C.Style = 5;
        C.DrawColor = iconTint;
        C.SetPos((width - iconSize) * 0.5, (height - iconSize) * 0.5);
        C.DrawTileClipped(Icon, iconSize, iconSize, 0, 0, Icon.USize, Icon.VSize);
    }

    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
}

defaultproperties
{
    StyleName="NoBackground"
    FontScale=FNS_Small
    bAutoShrink=false
    bUseCaptionHeight=false
    bAcceptsInput=true
    bCaptureMouse=true
    bNeverFocus=true
    OnRendered=InternalOnRendered
}
