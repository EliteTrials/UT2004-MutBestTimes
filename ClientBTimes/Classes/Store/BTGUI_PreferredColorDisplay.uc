//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_PreferredColorDisplay extends GUIImage;

var() localized string Caption;
var bool bUsePreviewColor;
var Color PreviewColor;

static function string ColorHex(Color value)
{
    local string digits;

    digits = "0123456789ABCDEF";
    return "#" $ Mid(digits, value.R / 16, 1) $ Mid(digits, value.R & 15, 1)
        $ Mid(digits, value.G / 16, 1) $ Mid(digits, value.G & 15, 1)
        $ Mid(digits, value.B / 16, 1) $ Mid(digits, value.B & 15, 1);
}

static function DrawSwatch(Canvas C, float X, float Y, float W, float H, Color value)
{
    local float cellX, cellY;
    local Color oldDrawColor;
    local byte oldStyle;

    if (W < 4 || H < 4) {
        return;
    }

    oldDrawColor = C.DrawColor;
    oldStyle = C.Style;
    C.Style = 1;
    C.SetDrawColor(176, 198, 215, 255);
    C.SetPos(X, Y);
    C.DrawTile(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);

    // A checkerboard keeps transparent colors visible, including zero opacity.
    for (cellY = 0; cellY < H - 4; cellY += 6) {
        for (cellX = 0; cellX < W - 4; cellX += 6) {
            if ((int(cellX / 6) + int(cellY / 6)) % 2 == 0) {
                C.SetDrawColor(65, 77, 90, 255);
            } else {
                C.SetDrawColor(148, 159, 170, 255);
            }
            C.SetPos(X + 2 + cellX, Y + 2 + cellY);
            C.DrawTile(Texture'Engine.WhiteTexture', FMin(6, W - 4 - cellX), FMin(6, H - 4 - cellY), 0, 0, 1, 1);
        }
    }

    C.Style = 5;
    C.DrawColor = value;
    C.SetPos(X + 2, Y + 2);
    C.DrawTile(Texture'Engine.WhiteTexture', W - 4, H - 4, 0, 0, 1, 1);
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
}

function bool InternalOnDraw(Canvas C)
{
    local Color value, oldDrawColor;
    local Font oldFont;
    local byte oldStyle;
    local bool oldCenter;
    local float oldOrgX, oldOrgY, oldClipX, oldClipY, oldCurX, oldCurY;
    local float W, H, swatchSize, textX, textWidth, textHeight;
    local string captionText, valueText, opacityText;

    if (bUsePreviewColor) {
        value = PreviewColor;
    } else {
        value = class'BTClient_Config'.static.FindSavedData().PreferedColor;
    }

    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldDrawColor = C.DrawColor;
    oldStyle = C.Style;
    oldFont = C.Font;
    oldCenter = C.bCenter;

    W = ActualWidth();
    H = ActualHeight();
    C.SetOrigin(ActualLeft(), ActualTop());
    C.SetClip(W, H);
    C.Style = 1;
    C.SetDrawColor(7, 25, 42, 255);
    C.SetPos(0, 0);
    C.DrawTile(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);

    swatchSize = FMax(4, FMin(40, H - 12));
    DrawSwatch(C, 6, (H - swatchSize)*0.5, swatchSize, swatchSize, value);

    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.bCenter = false;
    C.StrLen("T", textWidth, textHeight);
    textX = swatchSize + 14;
    captionText = Caption;
    C.StrLen(captionText, textWidth, textHeight);
    if (textWidth > W - textX - 6) {
        captionText = "Color";
    }
    C.SetDrawColor(238, 244, 250, 255);
    C.SetPos(textX, FMax(0, (H - textHeight*2 - 4)*0.5));
    C.DrawTextClipped(captionText);

    opacityText = string(Round(float(value.A)*100/255)) $ "%";
    valueText = ColorHex(value) @ "|" @ opacityText @ "opacity";
    C.StrLen(valueText, textWidth, textHeight);
    if (textWidth > W - textX - 6) {
        valueText = ColorHex(value) @ "|" @ opacityText;
        C.StrLen(valueText, textWidth, textHeight);
        if (textWidth > W - textX - 6) {
            valueText = ColorHex(value);
        }
    }
    C.SetDrawColor(173, 197, 216, 255);
    C.SetPos(textX, FMax(0, (H - textHeight*2 - 4)*0.5) + textHeight + 4);
    C.DrawTextClipped(valueText);

    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.DrawColor = oldDrawColor;
    C.Style = oldStyle;
    C.Font = oldFont;
    C.bCenter = oldCenter;

    return true;
}

defaultproperties
{
    Caption="Preferred color"
    bBoundToParent=true
    bScaleToParent=true
    bAcceptsInput=false
    bNeverFocus=true
    RenderWeight=0.6
    OnDraw=InternalOnDraw
}
