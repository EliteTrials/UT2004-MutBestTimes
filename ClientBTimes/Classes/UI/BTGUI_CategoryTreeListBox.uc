// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
// Shared category tree visuals for the Store and Accolades panels.
//=============================================================================
class BTGUI_CategoryTreeListBox extends GUITreeListBox;

var private int HoveredCategoryIndex;
var private float CategoryHoverStartedAt;

delegate Material ResolveCategoryIcon(string categoryValue);

function InitComponent(GUIController MyController, GUIComponent MyOwner)
{
    super.InitComponent(MyController, MyOwner);

    if (List != none) {
        List.SelectedStyleName = "BTCategorySelection";
        List.SelectedStyle = MyController.GetStyle(List.SelectedStyleName, List.FontScale);
        List.OnPreDraw = InternalOnCategoryPreDraw;
        List.OnDrawItem = InternalOnCategoryItemDraw;
        List.GetItemHeight = InternalGetCategoryItemHeight;
    }
    HoveredCategoryIndex = -1;
}

function SelectCategory(string categoryId)
{
    local int categoryIndex;

    categoryIndex = List.FindIndexByValue(categoryId, true);
    if (categoryIndex >= 0 && List.Index != categoryIndex) {
        List.SilentSetIndex(categoryIndex);
    }
}

private function bool InternalOnCategoryPreDraw(Canvas C)
{
    local int hoveredIndex;

    hoveredIndex = -1;
    if (List.IsInClientBounds() && List.ItemsPerPage > 0) {
        hoveredIndex = List.CalculateIndex(true);
    }
    if (hoveredIndex != HoveredCategoryIndex) {
        HoveredCategoryIndex = hoveredIndex;
        CategoryHoverStartedAt = PlayerOwner().Level.TimeSeconds;
    }
    return false;
}

private function InternalOnCategoryItemDraw(
    Canvas C,
    int item,
    float x,
    float y,
    float w,
    float h,
    bool bSelected,
    bool bPending)
{
    local float textX, textWidth, textHeight, iconSize, rowRight;
    local float hoverAge, bracketStretch, hoverAlpha;
    local byte oldStyle;
    local Color oldDrawColor, textColor;
    local Font oldFont;
    local Material icon;
    local string caption;
    local bool bHovered;

    if (!List.IsValidIndex(item)) {
        return;
    }

    rowRight = x + w;
    bHovered = item == HoveredCategoryIndex;
    hoverAge = PlayerOwner().Level.TimeSeconds - CategoryHoverStartedAt;
    iconSize = FMin(h * 0.58, 24);
    oldDrawColor = C.DrawColor;
    oldStyle = C.Style;
    oldFont = C.Font;
    C.Style = 5;
    C.DrawColor = #0x0000001C;
    C.SetPos(x, y);
    C.DrawTileClipped(Texture'TimerBackdropGradient', w, h, 0, 0, 512, 64);

    if (bSelected) {
        C.DrawColor = #0x104553A0;
        C.SetPos(x, y);
        C.DrawTileClipped(Texture'TimerBackdropGradient', w, h, 0, 0, 512, 64);
    }
    if (bHovered) {
        hoverAlpha = 140.0*class'BTStaticUtils'.static.GetSelectionHoverFade(hoverAge);
        C.DrawColor = C.MakeColor(32, 91, 151, byte(hoverAlpha));
        C.SetPos(x, y);
        C.DrawTileClipped(Texture'TimerBackdropGradient', w, h, 0, 0, 512, 64);
    }
    C.Style = 1;

    textColor = class'BTStaticUtils'.default.LabelAccentColor;
    if (bSelected || bHovered) {
        textColor = class'HUD'.default.WhiteColor;
    }
    if (!List.Elements[item].bEnabled) {
        textColor = #0x90A5B3FF;
    }

    C.Font = class'UT2MidGameFont'.static.GetMidGameFont(C.SizeX);
    textX = x + 8 + List.SelectedPrefixWidth * List.Elements[item].Level;
    if (List.HasChildren(item)) {
        C.DrawColor = textColor;
        C.SetPos(FMax(x + 4, textX - 7), y + (h - 18)*0.5);
        C.DrawTextClipped(Eval(List.IsExpanded(item), "-", "+"));
        textX += 9;
    }

    icon = ResolveCategoryIcon(List.Elements[item].Value);
    if (icon != none && textX + iconSize < rowRight - 8) {
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.SetPos(textX, y + (h - iconSize)*0.5);
        C.DrawTileClipped(icon, iconSize, iconSize, 0, 0, icon.MaterialUSize(), icon.MaterialVSize());
    }
    textX += iconSize + 8;

    caption = List.Elements[item].Caption;
    textWidth = rowRight - textX - 8;
    C.StrLen(caption, textWidth, textHeight);
    if (textWidth > rowRight - textX - 8) {
        C.Font = Font'UT2003Fonts.jFontSmallText800x600';
        C.StrLen(caption, textWidth, textHeight);
        if (textWidth > rowRight - textX - 8) {
            caption = class'BTStaticUtils'.static.FitMessageText(C, caption, rowRight - textX - 8, true);
        }
    }
    C.DrawColor = textColor;
    C.SetPos(textX, y + (h - textHeight)*0.5);
    C.DrawTextClipped(caption);

    if (bSelected || bHovered) {
        bracketStretch = 0.0;
        if (bHovered) {
            bracketStretch = class'BTStaticUtils'.static.GetSelectionHoverStretch(hoverAge);
        }
        class'BTStaticUtils'.static.DrawSelectionSideBracketsAt(C, x, y, w, h, bracketStretch);
    }

    C.DrawColor = oldDrawColor;
    C.Style = oldStyle;
    C.Font = oldFont;
}

private function float InternalGetCategoryItemHeight(Canvas C)
{
    local float textWidth, textHeight;

    List.Style.TextSize(
        C,
        List.MenuState,
        "Ag",
        textWidth,
        textHeight,
        List.FontScale
    );

    return textHeight * 2.0 + 6;
}

defaultproperties
{
    FontScale=FNS_Medium
}

#include classes/BTColorHashUtil.uci
