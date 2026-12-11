//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_CompetitorTabButton extends GUIButton;

var Texture Icon;
var bool bSelected;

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
    local byte oldStyle;
    local bool bHovered;
    local Color oldDrawColor, iconTint;

    width = ActualWidth();
    height = ActualHeight();
    bHovered = Controller.MouseX >= ActualLeft() && Controller.MouseX <= ActualLeft() + width
        && Controller.MouseY >= ActualTop() && Controller.MouseY <= ActualTop() + height;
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
    if (bSelected) {
        C.Style = 5;
        C.DrawColor = #0x1B568AC8;
        C.SetPos(0, 0);
        C.DrawTileClipped(Texture'TabButtonFade', width, height, 0, 0, 512, 64);
    }
    if (bHovered) {
        C.Style = 5;
        C.DrawColor = #0x2F8FC058;
        C.SetPos(0, 0);
        C.DrawTileClipped(Texture'TabButtonFade', width, height, 0, 0, 512, 64);
    }

    if (bSelected) {
        C.Style = 5;
        C.DrawColor = #0xE8B548FF;
        C.SetPos(width - 3.0, 0.0);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', 3.0, height, 0.0, 0.0, 1.0, 1.0);
    } else if (bHovered) {
        C.Style = 5;
        C.DrawColor = #0x2889B9D0;
        C.SetPos(width - 2.0, 0.0);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', 2.0, height, 0.0, 0.0, 1.0, 1.0);
    }

    if (Icon != none) {
        iconSize = FMin(width, height) * 0.88;
        if (bSelected) {
            iconTint = #0xFFD166FF;
        } else if (MenuState == MSAT_Watched) {
            iconTint = #0xE5F5FFFF;
        } else {
            iconTint = #0xAFCBD6FF;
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
    StyleName="BTTabButton"
    FontScale=FNS_Small
    bAutoShrink=false
    bUseCaptionHeight=false
    bAcceptsInput=true
    bCaptureMouse=true
    bNeverFocus=true
    OnRendered=InternalOnRendered
}
