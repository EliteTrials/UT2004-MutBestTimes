//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_SectionPanel extends GUIImage;

var() string Caption;
var() float HeaderHeight;
var() bool bUseGradient, bDrawBody, bDrawBorder, bFitBody;
var() Color HeaderTint, BodyTint, GradientTint, BorderTint;

struct BodySlot
{
    var GUIComponent Widget;
    var float X, Y, W, H;
};
var private array<BodySlot> Slots;

// Keep mixed-case names and identifiers supplied by the server.
static function string Heading(string title)
{
    if (title != Caps(title)) {
        return title;
    }
    title = Left(title, 1) $ Locs(Mid(title, 1));
    title = Repl(title, "Hud", "HUD");
    title = Repl(title, " hud ", " HUD ");
    return Repl(title, "Besttimes", "BestTimes");
}

private function CaptureBody(GUIMultiComponent ownerPanel)
{
    local int i;
    local GUIComponent widget;
    local BodySlot slot;
    local float x0, y0, maxRight, maxBottom;

    x0 = 1;
    y0 = 1;
    for (i = 0; i < ownerPanel.Controls.Length; ++i) {
        widget = ownerPanel.Controls[i];
        if (widget == none || BTGUI_SectionPanel(widget) != none || widget.WinWidth <= 0 || widget.WinHeight <= 0 ||
            widget.WinLeft < WinLeft - 0.0001 || widget.WinTop < WinTop - 0.0001 ||
            widget.WinLeft + widget.WinWidth > WinLeft + WinWidth + 0.0001 ||
            widget.WinTop + widget.WinHeight > WinTop + WinHeight + 0.0001)
            continue;
        slot.Widget = widget;
        slot.X = widget.WinLeft;
        slot.Y = widget.WinTop;
        slot.W = widget.WinWidth;
        slot.H = widget.WinHeight;
        Slots[Slots.Length] = slot;
        x0 = FMin(x0, slot.X);
        y0 = FMin(y0, slot.Y);
        maxRight = FMax(maxRight, slot.X + slot.W);
        maxBottom = FMax(maxBottom, slot.Y + slot.H);
    }
    for (i = 0; i < Slots.Length; ++i) {
        Slots[i].X = (Slots[i].X - x0)/(maxRight - x0);
        Slots[i].Y = (Slots[i].Y - y0)/(maxBottom - y0);
        Slots[i].W /= (maxRight - x0);
        Slots[i].H /= (maxBottom - y0);
    }
}

private function bool FitBody(Canvas C)
{
    local float x, y, w, h;
    local int i;
    local BodySlot slot;

    if (!bFitBody || GUIMultiComponent(MenuOwner) == none)
        return false;
    ContentBounds(x, y, w, h);
    if (w <= 0 || h <= 0)
        return false;
    if (Slots.Length == 0)
        CaptureBody(GUIMultiComponent(MenuOwner));
    for (i = 0; i < Slots.Length; ++i) {
        slot = Slots[i];
        slot.Widget.SetPosition(x + slot.X*w, y + slot.Y*h, slot.W*w, slot.H*h, true);
    }
    return false;
}

event Free()
{
    Slots.Length = 0;
    super.Free();
}

function ContentBounds(out float x, out float y, out float w, out float h)
{
    local float borderInset;

    if (bDrawBorder) {
        borderInset = 1;
    }
    x = ActualLeft() + 6 + borderInset;
    y = ActualTop() + HeaderHeight + 6;
    w = FMax(0, ActualWidth() - 12 - 2*borderInset);
    h = FMax(0, ActualHeight() - HeaderHeight - 12 - borderInset);
}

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
    C.Style = 5;

    if (bDrawBody) {
        C.DrawColor = BodyTint;
        C.SetPos(0, 0);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);
        if (bUseGradient) {
            C.DrawColor = GradientTint;
            C.SetPos(0, 0);
            C.DrawTileClipped(Texture'HUDBackgroundGradientTintable', width, height, 0, 0, 512, 256);
        }
    }

    if (HeaderHeight > 0) {
        C.DrawColor = HeaderTint;
        C.SetPos(0, 0);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', width, HeaderHeight, 0, 0, 1, 1);
    }

    if (bDrawBorder) {
        C.DrawColor = BorderTint;
        C.SetPos(0, 0);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);
        C.SetPos(0, 0);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, height, 0, 0, 1, 1);
        C.SetPos(width - 1, 0);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, height, 0, 0, 1, 1);
        C.SetPos(0, height - 1);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);
    }

    if (HeaderHeight > 0) {
        if (bDrawBorder) {
            C.DrawColor = BorderTint;
            C.SetPos(0, HeaderHeight - 1);
            C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);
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
    HeaderTint=(R=12,G=12,B=24,A=168)
    BodyTint=(R=6,G=24,B=43,A=180)
    GradientTint=(R=16,G=47,B=72,A=145)
    BorderTint=(R=40,G=137,B=185,A=45)
    Image=none
    ImageColor=(R=255,G=255,B=255,A=0)
    ImageRenderStyle=MSTY_Alpha
    ImageStyle=ISTY_Stretched
    RenderWeight=0.1
    OnPreDraw=FitBody
    OnDraw=InternalOnDraw
}
