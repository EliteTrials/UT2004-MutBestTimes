//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_PreviewCanvas extends GUIImage;

var() string Caption;

function bool InternalOnDraw(Canvas C)
{
    local float width, height, textWidth, textHeight, oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor;
    local Font oldFont;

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

    C.DrawColor = #0x06182BDF;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);

    C.DrawColor = #0x0C4770F5;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 30, 0, 0, 1, 1);

    C.DrawColor = #0x46A7D7B8;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);
    C.SetPos(0, 29);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, height, 0, 0, 1, 1);
    C.SetPos(width - 1, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, height, 0, 0, 1, 1);
    C.SetPos(0, height - 1);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);

    C.TextSize(Caption, textWidth, textHeight);
    C.DrawColor = #0xEDF5FCFF;
    C.SetPos((width - textWidth) * 0.5, (30 - textHeight) * 0.5);
    C.DrawTextClipped(Caption);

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

defaultproperties
{
    Image=none
    ImageColor=(R=255,G=255,B=255,A=0)
    ImageRenderStyle=MSTY_Alpha
    ImageStyle=ISTY_Stretched
    RenderWeight=0.1
    OnDraw=InternalOnDraw
}

#include classes/BTColorHashUtil.uci
