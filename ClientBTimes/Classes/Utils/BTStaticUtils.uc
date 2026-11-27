//==============================================================================
// Copyright (C) 2005-2026 Eliot van Uytfanghe. All Rights Reserved.
//==============================================================================
class BTStaticUtils extends Object;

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

    controller.RegisterStyle(class'BTClient_STY_ScrollGrip', true);
    controller.RegisterStyle(class'BTClient_STY_ScrollZone', true);
    controller.RegisterStyle(class'BTClient_STY_VertUpButton', true);
    controller.RegisterStyle(class'BTClient_STY_VertDownButton', true);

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

final static function DrawDetailsRow(Canvas C, int row, float X, float Y, float W, float H, bool bSelected, optional bool bHideAccent)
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
    if (bSelected) {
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

final static function string FitMessageText(Canvas C, string text, float width, optional bool bAppendEllipsis)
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
    optional string availableLabel)
{
    local float iconSize, iconX, iconY, contentX, contentWidth, titleY, statusY, textWidth, textHeight;
    local float oldClipX, oldClipY, oldOrgX, oldOrgY, oldCurX, oldCurY;
    local byte oldStyle;
    local bool oldCenter;
    local Color oldDrawColor, borderColor;
    local Font oldFont;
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
    C.bCenter = false;
    C.Style = 1;
    C.SetPos(0, 0);
    C.DrawColor = #0x091E31FF;
    C.DrawTileClipped(Texture'Engine.WhiteTexture', W, H, 0, 0, 1, 1);

    if (bSelected) {
        borderColor = #0xFFCD32FF;
    } else if (bEarned) {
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

#include classes/BTColorHashUtil.uci
