//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_SectionPanel extends GUIImage;

var() string Caption;
var() float HeaderHeight;
var() bool bUseGradient, bDrawBody, bDrawBorder;
var() Color HeaderTint, BodyTint, GradientTint, BorderTint;

function bool InternalOnDraw(Canvas C)
{
    local float width, height, textWidth, textHeight, oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor;
    local Font oldFont;

    if (!bVisible) {
        return true;
    }

    width = ActualWidth();
    height = ActualHeight();
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;
    oldFont = C.Font;
    oldCenter = C.bCenter;

    C.SetOrigin(ActualLeft(), ActualTop());
    C.SetClip(width, height);
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.bCenter = false;
    C.Style = 1;

    if (bDrawBody) {
        C.DrawColor = BodyTint;
        C.SetPos(0, 0);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);
        if (bUseGradient) {
            C.Style = 5;
            C.DrawColor = GradientTint;
            C.SetPos(0, 0);
            C.DrawTileClipped(Texture'HUDBackgroundGradientTintable', width, height, 0, 0, 512, 256);
            C.Style = 1;
        }
    }

    if (HeaderHeight > 0) {
        C.DrawColor = HeaderTint;
        C.SetPos(0, 0);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', width, HeaderHeight, 0, 0, 1, 1);
    }

    if (bDrawBorder) {
        C.Style = 5;
        C.DrawColor = BorderTint;
        C.SetPos(0, 0);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);
        C.SetPos(0, 0);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, height, 0, 0, 1, 1);
        C.SetPos(width - 1, 0);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, height, 0, 0, 1, 1);
        C.SetPos(0, height - 1);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);
        C.Style = 1;
    }

    if (HeaderHeight > 0) {
        if (bDrawBorder) {
            C.Style = 5;
            C.DrawColor = BorderTint;
            C.SetPos(0, HeaderHeight - 1);
            C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);
            C.Style = 1;
        }

        C.TextSize(Caption, textWidth, textHeight);
        C.DrawColor = #0xEDF5FCFF;
        C.SetPos((width - textWidth) * 0.5, (HeaderHeight - textHeight) * 0.5);
        C.DrawTextClipped(Caption);
    }

    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    C.Font = oldFont;
    C.bCenter = oldCenter;
    return true;
}

#include classes/BTColorHashUtil.uci

defaultproperties
{
    HeaderHeight=30
    bDrawBody=true
    bDrawBorder=true
    HeaderTint=(R=12,G=71,B=112,A=245)
    BodyTint=(R=6,G=24,B=43,A=223)
    GradientTint=(R=16,G=47,B=72,A=255)
    BorderTint=(R=40,G=137,B=185,A=184)
    Image=none
    ImageColor=(R=255,G=255,B=255,A=0)
    ImageRenderStyle=MSTY_Alpha
    ImageStyle=ISTY_Stretched
    RenderWeight=0.1
    OnDraw=InternalOnDraw
}
