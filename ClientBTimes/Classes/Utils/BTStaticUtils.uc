//==============================================================================
// Copyright (C) 2005-2026 Eliot van Uytfanghe. All Rights Reserved.
//==============================================================================
class BTStaticUtils extends Object;

const TITLE_EFFECT_FADE = 1;
const TITLE_EFFECT_PULSE = 2;
const TITLE_EFFECT_BLINK = 3;
const TITLE_EFFECT_SHINE = 4;
const TITLE_EFFECT_SCROLL = 5;

var const Color PersonalBestColor, RacingBestTimeColor;
var const Color RecordDeltaFasterColor, RecordDeltaSlowerColor;
var const Color RecordMedalColors[8];
var const Color StatCardBackgroundColor, StatCardBorderColor, StatCardIconBackgroundColor;
var const Color FeaturedCardBorderColor, FeaturedCardIconBackgroundColor;
var const Color LabelColor, ValueColor, StatCardNoteColor;
var const Color LabelAccentColor, RatingLabelColor, MutedIconColor;
var localized string PersonalBestLabel, CompactPersonalBestLabel;

static final function string TrophyCardTitle(string title)
{
    local int prefixEnd;

    prefixEnd = InStr(title, "-");
    if (prefixEnd > 0) {
        return Mid(title, prefixEnd + 1);
    }
    return title;
}

static final function string GetRecordTimeSortKey(float time)
{
    local int wholeSeconds, fraction;

    wholeSeconds = int(time);
    fraction = int((time - wholeSeconds)*1000000000.0);

    // Keep fractional ordering without multiplying the entire duration into an int.
    return Right("0000000000" $ string(wholeSeconds), 10)
        $ Right("0000000000" $ string(fraction), 10);
}

static final function string FormatRatingHundredths(int value, optional bool bShowSign)
{
    local string sign;
    local int absoluteValue, wholePart, fraction;

    if (value < 0) {
        sign = "-";
    } else if (bShowSign && value > 0) {
        sign = "+";
    }
    absoluteValue = Abs(value);
    wholePart = absoluteValue/100;
    fraction = absoluteValue - wholePart*100;
    return sign $ wholePart $ "." $ Right("0" $ fraction, 2);
}

// Three horizontal bands keep the corners clear without a new texture.
static final function DrawCardFill(Canvas C, float X, float Y, float W, float H, Color tint, optional bool rightOnly)
{
    local float inset;

    if (W < 6 || H < 4) {
        return;
    }
    inset = float(!rightOnly);
    C.DrawColor = tint;
    C.SetPos(X + 2*inset, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W - 2 - 2*inset, H, 0, 0, 1, 1);
    C.SetPos(X + inset, Y + 1);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W - 1 - inset, H - 2, 0, 0, 1, 1);
    C.SetPos(X, Y + 2);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H - 4, 0, 0, 1, 1);
}

static final function DrawMetricCardSurface(Canvas C, float X, float Y, float W, float H, bool bFeatured, optional bool bHovered)
{
    local byte oldStyle;
    local Color oldColor;

    if (W < 8 || H < 6) {
        return;
    }
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    C.Style = 1;
    if (bFeatured || bHovered) {
        DrawCardFill(C, X, Y, W, H, default.FeaturedCardBorderColor);
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.SetPos(X + 1, Y + 1);
        if (bHovered) {
            C.DrawTileClipped(Texture'BentoFeaturedGradientHover', W - 2, H - 2, 0, 0, 256, 64);
        } else {
            C.DrawTileClipped(Texture'BentoFeaturedGradient', W - 2, H - 2, 0, 0, 256, 64);
        }
    } else {
        DrawCardFill(C, X, Y, W, H, default.StatCardBorderColor);
        DrawCardFill(C, X + 1, Y + 1, W - 2, H - 2, default.StatCardBackgroundColor);
    }
    C.Style = oldStyle;
    C.DrawColor = oldColor;
}

static final function float DrawMetricCardBase(
    Canvas C,
    float X,
    float Y,
    float Width,
    float Height,
    optional Material Icon,
    optional bool bFeatured,
    optional bool bHovered)
{
    local float iconSize, iconWidth, drawWidth, drawHeight, contentRight;
    local byte oldStyle;

    oldStyle = C.Style;
    C.Style = 1;
    DrawMetricCardSurface(C, X, Y, Width, Height, bFeatured, bHovered);
    contentRight = X + Width - 12.0;
    if (Icon != none) {
        iconSize = FMin(32.0, FMin(Height - 8.0, Width*0.24));
        if (iconSize > 0.0) {
            iconWidth = FMin(58.0, Width*0.36);
            contentRight = X + Width - iconWidth - 10.0;
            if (bFeatured) {
                DrawCardFill(C, X + Width - iconWidth, Y + 1, iconWidth - 1, Height - 2,
                    default.FeaturedCardIconBackgroundColor, true);
            } else {
                DrawCardFill(C, X + Width - iconWidth, Y + 1, iconWidth - 1, Height - 2,
                    default.StatCardIconBackgroundColor, true);
            }
            C.DrawColor = class'HUD'.default.WhiteColor;
            drawWidth = iconSize;
            drawHeight = iconSize;
            if (Icon == Texture'TopRecordIcon') {
                drawHeight = FMin(drawHeight, iconWidth*75.0/116.0);
                drawWidth = drawHeight*116.0/75.0;
                C.SetPos(X + Width - drawWidth - 7.0, Y + (Height - drawHeight)*0.5);
                C.DrawTileClipped(Icon, drawWidth, drawHeight, 6, 27, 116, 75);
            } else {
                C.SetPos(X + Width - drawWidth - 7.0, Y + (Height - drawHeight)*0.5);
                C.DrawTileClipped(Icon, drawWidth, drawHeight, 0, 0, Icon.MaterialUSize(), Icon.MaterialVSize());
            }
        }
    }

    C.Style = oldStyle;
    return contentRight;
}

static final function string FormatMapRating(float rating)
{
    local string ratingText;
    local int decimalPoint;

    if (rating <= 0.0) {
        return "-";
    }

    ratingText = string(rating);
    decimalPoint = InStr(ratingText, ".");
    if (decimalPoint >= 0) {
        ratingText = Left(ratingText, decimalPoint + 3);
    }

    return ratingText;
}

static final function Color GetHUDRecordTimeColor(int rank, bool bCheckpointTime, bool bPersonalBest)
{
    if (bPersonalBest) {
        return default.PersonalBestColor;
    }
    if (bCheckpointTime) {
        return class'BTClient_Resources'.default.CheckpointDiscColor;
    }
    if (rank == 1) {
        return default.RacingBestTimeColor;
    }
    return class'Canvas'.static.MakeColor(204, 204, 170, 255);
}

static final function Color ApplyTitleEffectColor(
    Color effectColor,
    byte effectType,
    float effectTime)
{
    local float amount, phase;

    switch (int(effectType)) {
    case TITLE_EFFECT_FADE:
        amount = 0.5 + 0.5*Sin(effectTime*1.6);
        effectColor.A = byte(90.0 + 165.0*amount);
        break;
    case TITLE_EFFECT_PULSE:
        amount = 0.62 + 0.38*(0.5 + 0.5*Sin(effectTime*3.0));
        effectColor.R = byte(effectColor.R*amount);
        effectColor.G = byte(effectColor.G*amount);
        effectColor.B = byte(effectColor.B*amount);
        break;
    case TITLE_EFFECT_BLINK:
        if ((int(effectTime*2.0) % 2) != 0) {
            effectColor.A = 90;
        }
        break;
    case TITLE_EFFECT_SHINE:
        phase = effectTime - float(int(effectTime/3.5))*3.5;
        if (phase < 0.5) {
            amount = 0.3 + 0.7*Sin(phase/0.5*3.14159265);
            effectColor.R = byte(effectColor.R + (255 - effectColor.R)*amount);
            effectColor.G = byte(effectColor.G + (255 - effectColor.G)*amount);
            effectColor.B = byte(effectColor.B + (255 - effectColor.B)*amount);
        }
        break;
    }

    return effectColor;
}

final static function ApplyCompactScrollBars(GUIComponent component, GUIController controller)
{
    local GUIMultiComponent multiComponent;
    local int i;

    if (component == none) {
        return;
    }

    ApplyCompactScrollBar(GUIScrollBarBase(component), controller);

    multiComponent = GUIMultiComponent(component);
    if (multiComponent != none) {
        for (i = 0; i < multiComponent.Controls.Length; ++i) {
            ApplyCompactScrollBars(multiComponent.Controls[i], controller);
        }
    }
}

final static function ApplyCompactScrollBar(GUIScrollBarBase scrollBar, GUIController controller)
{
    local GUIVertScrollButton upButton, downButton;
    local GUIGripButtonBase gripButton;
    local GUIScrollZoneBase scrollZone;
    local float widthReduction;

    if (scrollBar == none || scrollBar.Orientation != ORIENT_Vertical) {
        return;
    }

    if (scrollBar.WinWidth > 0.014) {
        widthReduction = scrollBar.WinWidth - 0.014;
        scrollBar.WinLeft += widthReduction;
        scrollBar.WinWidth = 0.014;
    }

    if (controller == none) {
        return;
    }

    // The shared scroll styles are registered once by BTClient_Interaction.
    // They are temporary controller styles and are purged during level changes.
    gripButton = scrollBar.MyGripButton;
    if (gripButton != none) {
        gripButton.StyleName = "BTVertGrip";
        gripButton.Style = controller.GetStyle(gripButton.StyleName, gripButton.FontScale);
    }

    scrollZone = scrollBar.MyScrollZone;
    if (scrollZone != none) {
        scrollZone.StyleName = "BTScrollZone";
        scrollZone.Style = controller.GetStyle(scrollZone.StyleName, scrollZone.FontScale);
    }

    upButton = GUIVertScrollButton(scrollBar.MyDecreaseButton);
    if (upButton != none) {
        upButton.StyleName = "BTVertUpButton";
        upButton.Style = controller.GetStyle(upButton.StyleName, upButton.FontScale);
        upButton.Graphic = none;
        upButton.ImageIndex = -1;
    }

    downButton = GUIVertScrollButton(scrollBar.MyIncreaseButton);
    if (downButton != none) {
        downButton.StyleName = "BTVertDownButton";
        downButton.Style = controller.GetStyle(downButton.StyleName, downButton.FontScale);
        downButton.Graphic = none;
        downButton.ImageIndex = -1;
    }
}

final static function DrawEditBoxPlaceholder(Canvas C, GUIEditBox editBox, string caption)
{
    local float oldX, oldY, oldYL, width;
    local byte oldStyle;
    local Color oldTextColor, oldDrawColor, placeholderColor;
    local Font oldFont;
    local GUIStyles style;

    // The native OnRendered callback can run for a hidden edit box.
    if (editBox == none || !editBox.bVisible) {
        return;
    }

    style = editBox.Style;
    width = editBox.ActualWidth();
    if (style == none || editBox.GetText() != "" || width <= 20.0) {
        return;
    }

    oldX = C.CurX;
    oldY = C.CurY;
    oldYL = C.CurYL;
    oldStyle = C.Style;
    oldFont = C.Font;
    oldDrawColor = C.DrawColor;
    oldTextColor = style.FontColors[0];
    placeholderColor.R = 145;
    placeholderColor.G = 169;
    placeholderColor.B = 188;
    placeholderColor.A = 255;
    style.FontColors[0] = placeholderColor;
    C.Style = 1;
    style.DrawText(C, MSAT_Blurry, editBox.ActualLeft() + 8, editBox.ActualTop(),
        width - 16, editBox.ActualHeight(), TXTA_Left, caption, FNS_Small);
    style.FontColors[0] = oldTextColor;
    C.CurX = oldX;
    C.CurY = oldY;
    C.CurYL = oldYL;
    C.Style = oldStyle;
    C.Font = oldFont;
    C.DrawColor = oldDrawColor;
}

final static function string FormatTrialLevelTitle(string title)
{
    local int i, code;

    if (Len(title) <= 5 || !(Left(title, 5) ~= "Level")) {
        return title;
    }
    for (i = 5; i < Len(title); ++i) {
        code = Asc(Mid(title, i, 1));
        if (code < 48 || code > 57) {
            return title;
        }
    }

    return "Level" @ Mid(title, 5);
}

final static function DrawDetailsRow(
    Canvas C,
    int row,
    float X,
    float Y,
    float W,
    float H,
    bool bSelected,
    optional bool bHideAccent,
    optional bool bHideSelectionAccent)
{
    local Color rowColor, accentColor, separatorColor;

    if (bSelected) {
        rowColor.R = 32;
        rowColor.G = 74;
        rowColor.B = 103;
        rowColor.A = 245;
    } else if (row % 2 == 0) {
        rowColor.R = 11;
        rowColor.G = 36;
        rowColor.B = 56;
        rowColor.A = 240;
    } else {
        rowColor.R = 16;
        rowColor.G = 43;
        rowColor.B = 64;
        rowColor.A = 240;
    }
    C.SetPos(X, Y);
    C.DrawColor = rowColor;
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);

    if (!bHideAccent) {
        accentColor.R = 28;
        accentColor.G = 114;
        accentColor.B = 144;
        accentColor.A = 255;
        C.DrawColor = accentColor;
        C.SetPos(X, Y + 3);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', 2, H - 6, 0, 0, 1, 1);
    }
    if (bSelected && !bHideSelectionAccent) {
        class'BTStaticUtils'.static.DrawSelectionAccent(C, X, Y, H);
    }
    separatorColor.R = 23;
    separatorColor.G = 56;
    separatorColor.B = 78;
    separatorColor.A = 255;
    C.DrawColor = separatorColor;
    C.SetPos(X, Y + H - 1);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, 1, 0, 0, 1, 1);
}

final static function DrawSelectionAccent(Canvas C, float X, float Y, float H)
{
    local Color previousColor;
    local byte previousStyle;
    local float previousX, previousY;

    previousColor = C.DrawColor;
    previousStyle = C.Style;
    previousX = C.CurX;
    previousY = C.CurY;
    C.Style = 1;
    C.SetDrawColor(44, 207, 154, 255);
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 2, H, 0, 0, 1, 1);
    C.SetPos(previousX, previousY);
    C.DrawColor = previousColor;
    C.Style = previousStyle;
}

static final function DrawSelectionHoverFill(Canvas C, float W, float H)
{
    local Color oldColor;
    local byte oldStyle;
    local float oldX, oldY;

    oldColor = C.DrawColor;
    oldStyle = C.Style;
    oldX = C.CurX;
    oldY = C.CurY;
    C.Style = 5;
    C.DrawColor = #0x205B9788;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);
    C.DrawColor = oldColor;
    C.Style = oldStyle;
    C.CurX = oldX;
    C.CurY = oldY;
}

static final function DrawSelectionHoverFillAt(Canvas C, float X, float Y, float W, float H)
{
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldX, oldY;

    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldX = C.CurX;
    oldY = C.CurY;
    C.SetOrigin(X, Y);
    C.SetClip(W, H);
    DrawSelectionHoverFill(C, W, H);
    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldX;
    C.CurY = oldY;
}

static final function DrawSelectionHoverFillAtAlpha(
    Canvas C,
    float X,
    float Y,
    float W,
    float H,
    byte alpha)
{
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldX, oldY;
    local byte oldStyle;
    local Color oldColor;

    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldX = C.CurX;
    oldY = C.CurY;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    C.SetOrigin(X, Y);
    C.SetClip(W, H);
    C.Style = 5;
    C.DrawColor = #0x205B97FF;
    C.DrawColor.A = alpha;
    C.SetPos(0.0, 0.0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);
    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldX;
    C.CurY = oldY;
    C.Style = oldStyle;
    C.DrawColor = oldColor;
}

static final function float GetSelectionHoverStretch(float hoverAge)
{
    local float phase;

    phase = FClamp(hoverAge/0.18, 0.0, 1.0);
    return Sin(phase*3.14159265);
}

static final function float GetSelectionHoverFade(float hoverAge)
{
    local float phase;

    phase = FClamp(hoverAge/0.18, 0.0, 1.0);
    return phase*phase*(3.0 - 2.0*phase);
}

static final function DrawSelectionBrackets(Canvas C, float W, float H, float stretch)
{
    local float thickness, baseLength, maxLength, outerWidth, outerHeight, outset;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY;
    local Color oldColor;
    local byte oldStyle;
    local float oldX, oldY;

    if (W < 12.0 || H < 12.0) {
        return;
    }

    oldColor = C.DrawColor;
    oldStyle = C.Style;
    oldX = C.CurX;
    oldY = C.CurY;
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    thickness = FClamp(FMin(W, H)*0.015, 1.0, 2.0);
    baseLength = FClamp(FMin(W, H)*0.18, 10.0, 20.0);
    maxLength = FMax(6.0, FMin(W, H)*0.28);
    outset = thickness;
    outerWidth = W + 2.0*outset;
    outerHeight = H + 2.0*outset;
    baseLength = FMin(baseLength + FClamp(stretch, 0.0, 1.0)*4.0, maxLength);
    C.SetOrigin(oldOrgX - outset, oldOrgY - outset);
    C.SetClip(outerWidth, outerHeight);
    C.Style = 1;
    C.DrawColor = #0xE8B548FF;

    DrawSelectionBracketCorner(C, 0.0, 0.0, baseLength, thickness, false, false);
    DrawSelectionBracketCorner(C, outerWidth, 0.0, baseLength, thickness, true, false);
    DrawSelectionBracketCorner(C, 0.0, outerHeight, baseLength, thickness, false, true);
    DrawSelectionBracketCorner(C, outerWidth, outerHeight, baseLength, thickness, true, true);

    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.DrawColor = oldColor;
    C.Style = oldStyle;
    C.CurX = oldX;
    C.CurY = oldY;
}

static final function DrawSelectionBracketsAt(Canvas C, float X, float Y, float W, float H, float stretch)
{
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldX, oldY;

    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldX = C.CurX;
    oldY = C.CurY;
    C.SetOrigin(X, Y);
    C.SetClip(W, H);
    DrawSelectionBrackets(C, W, H, stretch);
    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldX;
    C.CurY = oldY;
}

static final function DrawSelectionSideBracketsAt(Canvas C, float X, float Y, float W, float H, float stretch)
{
    local float thickness, outset, outerWidth, outerHeight, verticalLength, verticalStart, capLength;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldX, oldY;
    local byte oldStyle;
    local Color oldColor;

    if (W < 24.0 || H < 16.0) {
        return;
    }

    thickness = FClamp(FMin(W, H)*0.035, 1.0, 2.0);
    outset = thickness;
    outerWidth = W + 2.0*outset;
    outerHeight = H + 2.0*outset;
    verticalLength = H;
    verticalStart = outset;
    capLength = FClamp(H*(0.34 + 0.06*FClamp(stretch, 0.0, 1.0)), 4.0, 10.0);

    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldX = C.CurX;
    oldY = C.CurY;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    C.SetOrigin(X - outset, Y - outset);
    C.SetClip(outerWidth, outerHeight);
    C.Style = 1;
    C.DrawColor = #0xE8B548FF;

    C.SetPos(0.0, verticalStart);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', thickness, verticalLength, 0, 0, 1, 1);
    C.SetPos(outerWidth - thickness, verticalStart);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', thickness, verticalLength, 0, 0, 1, 1);

    C.SetPos(0.0, verticalStart);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', capLength, thickness, 0, 0, 1, 1);
    C.SetPos(outerWidth - capLength, verticalStart);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', capLength, thickness, 0, 0, 1, 1);
    C.SetPos(0.0, verticalStart + verticalLength - thickness);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', capLength, thickness, 0, 0, 1, 1);
    C.SetPos(outerWidth - capLength, verticalStart + verticalLength - thickness);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', capLength, thickness, 0, 0, 1, 1);

    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.CurX = oldX;
    C.CurY = oldY;
    C.Style = oldStyle;
    C.DrawColor = oldColor;
}

private static final function DrawSelectionBracketCorner(
    Canvas C,
    float X,
    float Y,
    float segmentLength,
    float thickness,
    bool bRight,
    bool bBottom)
{
    local float lineX, lineY;

    lineX = X;
    lineY = Y;
    if (bRight) {
        lineX -= segmentLength;
    }
    if (bBottom) {
        lineY -= thickness;
    }
    C.SetPos(lineX, lineY);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', segmentLength, thickness, 0, 0, 1, 1);

    lineX = X;
    lineY = Y;
    if (bRight) {
        lineX -= thickness;
    }
    if (bBottom) {
        lineY -= segmentLength;
    }
    C.SetPos(lineX, lineY);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', thickness, segmentLength, 0, 0, 1, 1);
}

final static function Color MakeColor( optional byte r, optional byte g, optional byte b, optional byte a )
{
    local Color c;

    c.r = r;
    c.g = g;
    c.b = b;
    c.a = a;
    return c;
}

final static function Color Lighten( Color c, float pct )
{
    pct = 1.0 + pct/100.0f;
    return MakeColor( c.R*pct, c.G*pct, c.B*pct, c.A );
}

final static function Color Darken( Color c, float pct )
{
    pct = 1.0 - pct/100.0f;
    return MakeColor( c.R*pct, c.G*pct, c.B*pct, c.A );
}

final static function string FitMessageText(
    Canvas C,
    string text,
    float width,
    optional bool bAppendEllipsis,
    optional bool bShortenPersonalBest)
{
    local float textWidth, textHeight;
    local string candidate;

    if (C == none || width <= 0 || text == "") {
        return "";
    }

    C.StrLen(Class'GameInfo'.static.StripColor(text), textWidth, textHeight);
    if (textWidth <= width && !bAppendEllipsis) {
        return text;
    }

    if (bShortenPersonalBest && textWidth > width && InStr(text, default.PersonalBestLabel) >= 0) {
        text = Repl(text, default.PersonalBestLabel, default.CompactPersonalBestLabel, true);
        C.StrLen(class'GameInfo'.static.StripColor(text), textWidth, textHeight);
        if (textWidth <= width) {
            return text;
        }
    }

    candidate = text;
    while (Len(candidate) > 0) {
        if (bAppendEllipsis || textWidth > width) {
            C.StrLen(candidate $ "...", textWidth, textHeight);
            if (textWidth <= width) {
                return candidate $ "...";
            }
        } else {
            return candidate;
        }

        candidate = Left(candidate, Len(candidate) - 1);
    }

    if (bAppendEllipsis) {
        C.StrLen("...", textWidth, textHeight);
        if (textWidth <= width) {
            return "...";
        }
    }

    return "";
}

final static function DrawTrophyCard(
    Canvas C,
    Texture trophyIcon,
    string title,
    float X,
    float Y,
    float W,
    float H,
    bool bEarned,
    bool bSelected,
    optional bool bTile,
    optional string earnedLabel,
    optional string availableLabel,
    optional string summary,
    optional Font summaryFont,
    optional bool bHovered,
    optional float hoverAge)
{
    local float iconSize, iconX, iconY, contentX, contentWidth, titleY, statusY, summaryY, textWidth, textHeight, bracketStretch;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor, borderColor;
    local Font oldFont, cardFont;
    if (W < 36.0 || H <= 0.0) {
        return;
    }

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

    C.SetOrigin(int(X), int(Y));
    C.SetClip(W, H);
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    cardFont = C.Font;
    C.bCenter = false;
    C.Style = 1;
    C.SetPos(0, 0);
    C.DrawColor = #0x091E31FF;
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);
    if (bHovered) {
        DrawSelectionHoverFill(C, W, H);
    }

    if (bEarned) {
        borderColor = #0x2C8F72FF;
    } else {
        borderColor = #0x285573FF;
    }

    iconSize = FMin(54, H*0.58);
    iconX = 12.0;
    iconY = (H - iconSize)*0.5;
    contentX = iconSize + 28;
    contentWidth = W - contentX - 14;
    titleY = FMin(10.0, H*0.15);
    statusY = H - FMin(26.0, H*0.43);
    if (bTile) {
        iconSize = FMin(54.0, FMin(W*0.42, H*0.44));
        iconX = (W - iconSize)*0.5;
        iconY = H*0.12;
        contentX = 6.0;
        contentWidth = W - 2.0*contentX;
        titleY = H*0.61;
        statusY = H*0.78;
        if (summary != "") {
            iconSize = FMin(42.0, FMin(W*0.38, H*0.40));
            iconX = (W - iconSize)*0.5;
            iconY = H*0.07;
            titleY = H*0.48;
            statusY = H*0.81;
        }
    }

    C.Style = 5;
    C.DrawColor = class'HUD'.default.WhiteColor;
    C.SetPos(iconX, iconY);
    C.DrawTileClipped(TrophyIcon, iconSize, iconSize, 0, 0, TrophyIcon.USize, TrophyIcon.VSize);

    C.Style = 1;
    C.DrawColor = #0xF2F6FCFF;
    title = FitMessageText(C, title, contentWidth);
    if (bTile) {
        C.StrLen(title, textWidth, textHeight);
        C.SetPos((W - textWidth)*0.5, titleY);
    } else {
        C.SetPos(contentX, titleY);
    }
    C.DrawTextClipped(title);

    if (summary != "") {
        C.StrLen("T", textWidth, textHeight);
        summaryY = titleY + 18.0;
        if (bTile) {
            summaryY = titleY + textHeight + 3.0;
        }
        if (summaryFont != none) {
            C.Font = summaryFont;
            C.StrLen("T", textWidth, textHeight);
        }
        if (statusY - summaryY >= textHeight) {
            C.DrawColor = #0x9FB5C8FF;
            summary = FitMessageText(C, summary, contentWidth, true);
            C.StrLen(summary, textWidth, textHeight);
            if (bTile) {
                C.SetPos((W - textWidth)*0.5, summaryY);
            } else {
                C.SetPos(contentX, summaryY);
            }
            C.DrawTextClipped(summary);
        }
        C.Font = cardFont;
    }

    C.DrawColor = #0xACC5D6FF;
    if (bEarned) {
        C.DrawColor = #0x7CE9BCFF;
    }
    if (statusY - titleY >= 13.0) {
        if (bEarned) {
            title = FitMessageText(C, Eval(earnedLabel != "", earnedLabel, "EARNED"), contentWidth);
        } else {
            title = FitMessageText(C, Eval(availableLabel != "", availableLabel, "AVAILABLE"), contentWidth);
        }
        if (bTile) {
            C.StrLen(title, textWidth, textHeight);
            C.SetPos((W - textWidth)*0.5, statusY);
        } else {
            C.SetPos(contentX, statusY);
        }
        C.DrawTextClipped(title);
    }
    C.DrawColor = borderColor;
    C.SetPos(contentX, H - 5);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', contentWidth, 1, 0, 0, 1, 1);

    C.DrawColor = borderColor;
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, 1, 0, 0, 1, 1);
    C.SetPos(0, H - 1);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, 1, 0, 0, 1, 1);
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, H, 0, 0, 1, 1);
    C.SetPos(W - 1, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, H, 0, 0, 1, 1);
    if (bSelected || bHovered) {
        bracketStretch = 0.0;
        if (bHovered) {
            bracketStretch = GetSelectionHoverStretch(hoverAge);
        }
        DrawSelectionBrackets(C, W, H, bracketStretch);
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
}

static final function string GetRecordMedalName(int tier)
{
    switch (tier) {
        case 1: return "Sapphire";
        case 2: return "Iron";
        case 3: return "Copper";
        case 4: return "Bronze";
        case 5: return "Silver";
        case 6: return "Gold";
        case 7: return "Architect";
    }
    return "";
}

static final function string GetRecordMedalHint(int mask, optional bool bPersonal)
{
    local int tier;
    local string awards;

    for (tier = 1; tier <= 8; ++tier) {
        if ((mask & (1 << (tier - 1))) == 0) {
            continue;
        }
        if (awards != "") {
            awards $= ", ";
        }
        if (tier == 8) {
            awards $= "Fastest record on this map";
        } else {
            awards $= GetRecordMedalName(tier) @ "medal";
        }
    }

    if (awards != "") {
        return Eval(bPersonal, "Your record awards: ", "Record awards: ") $ awards;
    }

    return "";
}

private static function Texture GetRecordMedalIcon(int index)
{
    if (index == 8) {
        return Texture'TopRecordIcon';
    }
    return class'BTClient_Resources'.default.MedalIcons[index];
}

static final function int CountEarnedRecordMedals(int mask)
{
    local int count;

    // The #1 star is held while leading and is separate from earned medal totals.
    mask = mask & 0x7F;
    while (mask != 0) {
        mask = mask & (mask - 1);
        ++count;
    }
    return count;
}

static final function float GetCompactMedalWidth(int mask, float height)
{
    local int count;

    while (mask != 0) {
        mask = mask & (mask - 1);
        ++count;
    }
    return height*(2.0 + 0.25*(count - 1)) + 2.0;
}

static final function DrawRecordMedals(
    Canvas C,
    int mask,
    float x,
    float y,
    float width,
    float height,
    Color tint,
    optional int newMask,
    optional bool bOverlap)
{
    local int i, count;
    local float gap, step, iconAspect, maxAspect, totalAspect, iconHeight, iconWidth, availableWidth, drawX, drawY;
    local float iconU, iconV, iconUL, iconVL;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor;
    local Font oldFont;
    local Texture medal;

    if (mask == 0 || width <= 0.0 || height <= 0.0) {
        return;
    }

    if (bOverlap) {
        step = 0.25;
    }
    for (i = 1; i <= 8; ++i) {
        if ((mask & (1 << (i - 1))) != 0) {
            medal = GetRecordMedalIcon(i);
            if (medal != none && medal.MaterialVSize() > 0) {
                iconUL = medal.MaterialUSize();
                iconVL = medal.MaterialVSize();
                if (i == 8) {
                    iconUL = 116;
                    iconVL = 75;
                } else {
                    // Record medal textures include transparent side padding.
                    iconUL = 112;
                    iconVL = 61;
                }
                iconAspect = iconUL/iconVL;
                if (bOverlap) {
                    maxAspect = FMax(maxAspect, iconAspect);
                } else {
                    totalAspect += iconAspect;
                }
                ++count;
            }
        }
    }
    if (bOverlap) {
        totalAspect = maxAspect + step*(count - 1);
    }
    if (count == 0 || totalAspect <= 0.0) {
        return;
    }

    if (!bOverlap) {
        gap = FMin(4.0, height*0.12);
    }
    availableWidth = width - gap*(count - 1);
    iconHeight = FMin(height, availableWidth/totalAspect);
    if (iconHeight <= 0.0) {
        return;
    }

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

    C.SetOrigin(oldOrgX + x, oldOrgY + y);
    C.SetClip(width, height);
    C.Style = 5;
    C.DrawColor = tint;
    drawX = (width - iconHeight*totalAspect - gap*(count - 1))*0.5;
    if (bOverlap) {
        drawX = width - iconHeight*totalAspect;
    }
    drawY = (height - iconHeight)*0.5;
    for (i = 1; i <= 8; ++i) {
        if ((mask & (1 << (i - 1))) != 0) {
            medal = GetRecordMedalIcon(i);
            if (medal != none && medal.MaterialVSize() > 0) {
                iconU = 0;
                iconV = 0;
                iconVL = medal.MaterialVSize();
                iconUL = medal.MaterialUSize();
                if (i == 8) {
                    // Trim the star texture's transparent padding.
                    iconU = 6;
                    iconV = 27;
                    iconUL = 116;
                    iconVL = 75;
                } else {
                    // Trim the transparent side padding shared by record medals.
                    iconU = 8;
                    iconV = 1;
                    iconUL = 112;
                    iconVL = 61;
                }
                iconWidth = iconHeight*iconUL/iconVL;
                C.DrawColor.A = tint.A;
                if (newMask != 0 && (newMask & (1 << (i - 1))) == 0) {
                    C.DrawColor.A = byte(tint.A*0.5);
                }
                C.SetPos(drawX + (maxAspect*iconHeight - iconWidth)*int(bOverlap), drawY);
                C.DrawTileClipped(medal, iconWidth, iconHeight, iconU, iconV, iconUL, iconVL);
                if (bOverlap) {
                    drawX += iconHeight*step;
                } else {
                    drawX += iconWidth + gap;
                }
            }
        }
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
}

static final function int DrawAnimatedRecordMedalStack(
    Canvas C,
    int mask,
    int newMask,
    float x,
    float y,
    float width,
    float height,
    Color tint,
    float elapsed,
    float revealInterval,
    float fallDuration)
{
    local int i, visibleMask, visibleCount, visibleOrdinal, newOrdinal, landedMask;
    local float maxAspect, iconAspect, iconHeight, iconWidth, stepX, stepY;
    local float medalU, medalV, medalUL, medalVL;
    local float pileWidth, pileHeight, fallDistance, flashMargin, finalX, finalY, drawX, drawY;
    local float animationTime, progress, scale, alpha;
    local float gleamElapsed;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor, drawColor;
    local Font oldFont;
    local Texture medal;
    local Material drawMedal, medalGleam;

    if (mask == 0 || newMask == 0 || width <= 0.0 || height <= 0.0) {
        return 0;
    }

    for (i = 1; i <= 8; ++i) {
        if ((mask & (1 << (i - 1))) != 0) {
            medal = GetRecordMedalIcon(i);
            if (medal != none && medal.MaterialVSize() > 0) {
                if (i == 8) {
                    // TopRecordIcon has transparent vertical padding around its emblem.
                    iconAspect = 116.0/75.0;
                } else {
                    // Record medal textures include transparent side padding.
                    iconAspect = 112.0/61.0;
                }
                if ((newMask & (1 << (i - 1))) != 0) {
                    if (elapsed >= newOrdinal*revealInterval) {
                        visibleMask = visibleMask | (1 << (i - 1));
                        ++visibleCount;
                        maxAspect = FMax(maxAspect, iconAspect);
                    }
                    ++newOrdinal;
                } else {
                    visibleMask = visibleMask | (1 << (i - 1));
                    ++visibleCount;
                    maxAspect = FMax(maxAspect, iconAspect);
                }
            }
        }
    }
    if (visibleCount == 0 || maxAspect <= 0.0) {
        return 0;
    }

    iconHeight = FMin(height, width/(maxAspect + 0.12*(visibleCount - 1)));
    if (iconHeight <= 0.0) {
        return 0;
    }

    stepX = iconHeight*0.12;
    stepY = iconHeight*0.18;
    pileWidth = iconHeight*maxAspect + stepX*(visibleCount - 1);
    pileHeight = iconHeight + stepY*(visibleCount - 1);
    fallDistance = iconHeight*1.35;
    flashMargin = iconHeight*0.4;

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

    C.SetOrigin(oldOrgX + x, oldOrgY + y - fallDistance - flashMargin);
    C.SetClip(width, pileHeight + fallDistance + flashMargin);
    C.Style = 5;

    newOrdinal = 0;
    for (i = 1; i <= 8; ++i) {
        if ((mask & (1 << (i - 1))) == 0) {
            continue;
        }

        medal = GetRecordMedalIcon(i);
        if (medal == none || medal.MaterialVSize() <= 0) {
            continue;
        }

        if ((newMask & (1 << (i - 1))) != 0) {
            animationTime = elapsed - newOrdinal*revealInterval;
            ++newOrdinal;
            if (animationTime < 0.0) {
                continue;
            }
        }
        if ((visibleMask & (1 << (i - 1))) == 0) {
            continue;
        }

        if (i == 8) {
            medalU = 6;
            medalV = 27;
            medalUL = 116;
            medalVL = 75;
        } else {
            medalU = 8;
            medalV = 1;
            medalUL = 112;
            medalVL = 61;
        }
        iconAspect = medalUL/medalVL;
        iconWidth = iconHeight*iconAspect;
        finalX = (width - pileWidth)*0.5 + visibleOrdinal*stepX
            + (maxAspect*iconHeight - iconWidth)*0.5;
        finalY = fallDistance + flashMargin + (visibleCount - visibleOrdinal - 1)*stepY;
        drawX = finalX;
        drawY = finalY;
        scale = 1.0;
        alpha = 1.0;

        if ((newMask & (1 << (i - 1))) != 0) {
            progress = FClamp(animationTime/fallDuration, 0.0, 1.0);
            scale = 1.7 - 0.7*progress;
            alpha = FMin(1.0, progress/0.12);
            drawY -= fallDistance*(1.0 - progress)*(1.0 - progress);
            if (progress >= 1.0) {
                landedMask = landedMask | (1 << (i - 1));
            }
        } else {
            alpha = 0.45;
        }

        drawMedal = medal;
        if ((newMask & (1 << (i - 1))) != 0) {
            gleamElapsed = animationTime - fallDuration;
            if (gleamElapsed >= 0.0 && gleamElapsed < 2.5) {
                medalGleam = class'BTClient_Resources'.default.MedalGleamMaterials[i];
                if (medalGleam != none) {
                    drawMedal = medalGleam;
                }
            }
        }

        drawX -= iconWidth*(scale - 1.0)*0.5;
        drawY -= iconHeight*(scale - 1.0)*0.5;
        drawColor = tint;
        drawColor.A = byte(tint.A*alpha);
        C.DrawColor = drawColor;
        C.SetPos(drawX, drawY);
        C.DrawTileClipped(drawMedal, iconWidth*scale, iconHeight*scale, medalU, medalV,
            medalUL, medalVL);
        ++visibleOrdinal;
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
    return landedMask;
}

static final function DrawRecordIndicators(
    Canvas C,
    float right,
    float y,
    float size,
    bool bGhost,
    bool bCheckpoint)
{
    local float checkpointSize;

    checkpointSize = size*1.25;
    if (bGhost) {
        C.SetPos(right - size - (checkpointSize + 5.0)*int(bCheckpoint), y);
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.Style = 5;
        C.DrawTile(Texture'RecordGhostIcon', size, size, 0, 0, 64, 64);
    }
    if (bCheckpoint) {
        C.SetPos(right - checkpointSize, y - (checkpointSize - size)*0.5);
        C.DrawColor = class'BTClient_Resources'.default.CheckpointDiscColor;
        C.Style = 2;
        C.DrawTile(Texture'CheckpointDiscIcon', checkpointSize, checkpointSize, 0, 0, 64, 64);
    }
    C.Style = 1;
}

#include classes/BTColorHashUtil.uci

defaultproperties
{
    PersonalBestLabel="Personal Best"
    CompactPersonalBestLabel="Pers. Best"

    StatCardBackgroundColor=(R=15,G=17,B=19,A=255)
    StatCardBorderColor=(R=28,G=35,B=40,A=255)
    StatCardIconBackgroundColor=(R=27,G=36,B=44,A=255)
    FeaturedCardBorderColor=(R=52,G=67,B=78,A=255)
    FeaturedCardIconBackgroundColor=(R=48,G=65,B=77,A=255)
    LabelColor=(R=184,G=200,B=216,A=255)
    ValueColor=(R=214,G=214,B=214,A=255)
    StatCardNoteColor=(R=159,G=182,B=200,A=255)
    LabelAccentColor=(R=249,G=224,B=187,A=255)
    RatingLabelColor=(R=242,G=246,B=252,A=255)
    MutedIconColor=(R=201,G=209,B=218,A=255)

    RecordDeltaFasterColor=(R=131,G=131,B=231,A=255)
    RecordDeltaSlowerColor=(R=231,G=131,B=131,A=255)

    RecordMedalColors(1)=(R=48,G=122,B=245,A=255)
    RecordMedalColors(2)=(R=116,G=133,B=154,A=255)
    RecordMedalColors(3)=(R=226,G=114,B=72,A=255)
    RecordMedalColors(4)=(R=191,G=128,B=65,A=255)
    RecordMedalColors(5)=(R=192,G=216,B=236,A=255)
    RecordMedalColors(6)=(R=242,G=185,B=55,A=255)

    PersonalBestColor=(R=66,G=210,B=123,A=255)
    RacingBestTimeColor=(R=255,G=209,B=104,A=255)
}
