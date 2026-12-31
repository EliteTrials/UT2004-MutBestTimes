// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_ItemCard extends Object;

struct ItemCardContent
{
    var Material Icon;
    var string Title, Subtitle, Status;
    var Color SubtitleTint, StatusTint;
    var bool bMarked;
};

static final function Draw(
    Canvas C,
    GUIVertImageList list,
    int item,
    float X,
    float Y,
    float W,
    float H,
    bool bSelected,
    out ItemCardContent card,
    optional bool bHovered,
    optional float hoverAge)
{
    local Color accent, oldColor;
    local Font oldFont;
    local float iconSize, textW, textH;
    local float bracketStretch;
    local float oldOrgX, oldOrgY, oldClipX, oldClipY, oldCurX, oldCurY;
    local int row;
    local byte oldStyle;
    local bool bOldCenter;

    if (list.NoVisibleCols <= 0) {
        return;
    }
    row = item - list.Top;
    X += (row % list.NoVisibleCols)*W + 3.0;
    Y += (row / list.NoVisibleCols)*H + 3.0;
    W -= 6.0;
    H -= 6.0;
    if (W < 20.0 || H < 34.0) {
        return;
    }

    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldColor = C.DrawColor;
    oldStyle = C.Style;
    oldFont = C.Font;
    bOldCenter = C.bCenter;

    C.SetOrigin(X, Y);
    C.SetClip(W, H);
    C.bCenter = false;
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.Style = 1;
    C.DrawColor = #0x102B40FF;
    if (bSelected) {
        C.DrawColor = #0x20465BFF;
    } else if (bHovered) {
        C.DrawColor = #0x173B57FF;
    }
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);
    if (bHovered) {
        class'BTStaticUtils'.static.DrawSelectionHoverFill(C, W, H);
    }

    accent = #0x28576CFF;
    if (card.bMarked) {
        accent = #0x31C795FF;
    }
    C.StrLen("T", textW, textH);
    iconSize = FMin(70.0, FMin(W - 16.0, H - 3.0*textH - 20.0));
    if (card.Icon != none && iconSize > 8.0) {
        C.SetPos((W - iconSize)*0.5, (H - 3.0*textH - iconSize)*0.5);
        C.Style = 5;
        C.DrawColor = #0xFFFFFFFF;
        C.DrawTileClipped(card.Icon, iconSize, iconSize, 0.0, 0.0,
            card.Icon.MaterialUSize(), card.Icon.MaterialVSize());
    }
    C.Style = 1;
    C.SetClip(W - 8.0, H);
    C.SetPos(8.0, H - 3.0*textH - 6.0);
    C.DrawColor = #0xEDF5FCFF;
    C.DrawTextClipped(card.Title);
    C.SetPos(8.0, H - 2.0*textH - 6.0);
    C.DrawColor = #0xAEC6DAFF;
    if (card.SubtitleTint.A != 0) {
        C.DrawColor = card.SubtitleTint;
    }
    C.DrawTextClipped(card.Subtitle);
    C.SetPos(8.0, H - textH - 6.0);
    C.DrawColor = #0xAEC6DAFF;
    if (card.StatusTint.A != 0) {
        C.DrawColor = card.StatusTint;
    }
    C.DrawTextClipped(card.Status);

    C.SetClip(W, H);
    C.Style = 1;
    C.DrawColor = accent;
    C.SetPos(0, 0);
    C.DrawBox(C, W - 1.0, H - 1.0);
    if (bSelected || bHovered) {
        bracketStretch = 0.0;
        if (bHovered) {
            bracketStretch = class'BTStaticUtils'.static.GetSelectionHoverStretch(hoverAge);
        }
        class'BTStaticUtils'.static.DrawSelectionBrackets(C, W, H, bracketStretch);
    }

    C.SetOrigin(oldOrgX, oldOrgY);
    C.SetClip(oldClipX, oldClipY);
    C.SetPos(oldCurX, oldCurY);
    C.DrawColor = oldColor;
    C.Style = oldStyle;
    C.Font = oldFont;
    C.bCenter = bOldCenter;
}

#include classes/BTColorHashUtil.uci
