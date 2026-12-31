class BTGUI_MapVoteCategoryList extends GUIList;

var private array<BTClient_VRI.MapVoteCategory> Categories;
var private int HoveredCategoryIndex;
var private float CategoryHoverStartedAt;

final function byte SetCategories(out array<BTClient_VRI.MapVoteCategory> entries, byte selectedId)
{
    local int i, selectedRow;
    local bool bRebuild;

    bRebuild = entries.Length != Categories.Length;
    for (i = 0; i < entries.Length; ++i) {
        if (entries[i].Id == selectedId) {
            selectedRow = i;
        }
        if (!bRebuild && entries[i].Label != Categories[i].Label) {
            bRebuild = true;
        }
    }
    Categories = entries;
    if (bRebuild) {
        Clear();
        for (i = 0; i < Categories.Length; ++i) {
            Add(Categories[i].Label);
        }
    }
    if (Categories.Length > 0) {
        if (Index != selectedRow) {
            SetIndex(selectedRow);
        }
        return Categories[selectedRow].Id;
    }
    return selectedId;
}

final function bool GetSelectedCategory(out BTClient_VRI.MapVoteCategory category)
{
    if (Index < 0 || Index >= Categories.Length) {
        return false;
    }
    category = Categories[Index];
    return true;
}

private function float GetCategoryHeight(Canvas C)
{
    return FClamp(C.ClipY*0.046, 26.0, 44.0);
}

private function bool UpdateCategoryHover(Canvas C)
{
    local int hoveredIndex;

    hoveredIndex = -1;
    if (IsInClientBounds() && ItemsPerPage > 0) {
        hoveredIndex = CalculateIndex(true);
    }
    if (hoveredIndex != HoveredCategoryIndex) {
        HoveredCategoryIndex = hoveredIndex;
        CategoryHoverStartedAt = PlayerOwner().Level.TimeSeconds;
    }
    return false;
}

private function DrawCategory(
    Canvas C,
    int item,
    float x,
    float y,
    float w,
    float h,
    bool bSelected,
    bool bPending)
{
    local float iconSize, iconX, iconY, textLeft, hoverAge, bracketStretch;
    local Color iconTint, oldColor, textColor;
    local byte oldStyle;
    local bool bHovered;

    if (item < 0 || item >= Categories.Length) {
        return;
    }

    oldStyle = C.Style;
    oldColor = C.DrawColor;
    bHovered = item == HoveredCategoryIndex;
    hoverAge = PlayerOwner().Level.TimeSeconds - CategoryHoverStartedAt;
    h -= 3.0;
    C.Style = 1;
    C.DrawColor = #0x102B40FF;
    if (bSelected) {
        C.DrawColor = #0x20465BFF;
    }
    C.SetPos(x, y);
    C.DrawTile(Texture'Engine.WhiteTexture', w, h, 0, 0, 1, 1);
    if (bHovered) {
        class'BTStaticUtils'.static.DrawSelectionHoverFillAtAlpha(
            C, x, y, w, h, byte(100.0*class'BTStaticUtils'.static.GetSelectionHoverFade(hoverAge)));
    }

    iconSize = FMin(22.0, h*0.65);
    iconX = x + 7.0;
    iconY = y + (h - iconSize)*0.5;
    iconTint = Categories[item].Tint;
    if (iconTint.A == 0) {
        iconTint = #0x829AAEFF;
    }
    C.Style = 5;
    C.DrawColor = #0xD5E4F0FF;
    C.SetPos(iconX, iconY);
    C.DrawTile(Texture'MapVoteTierIcon', iconSize, iconSize, 0, 0, 32, 32);
    C.DrawColor = iconTint;
    C.SetPos(iconX + 2.0, iconY + 2.0);
    C.DrawTile(Texture'MapVoteTierIcon', iconSize - 4.0, iconSize - 4.0, 0, 0, 32, 32);

    textLeft = 12.0 + iconSize;
    textColor = oldColor;
    if (bSelected || bHovered) {
        textColor = class'HUD'.default.WhiteColor;
    }
    C.DrawColor = textColor;
    Style.DrawText(C, MSAT_Blurry, x + textLeft, y, FMax(0.0, w - textLeft - 4.0), h, TXTA_Left,
        Categories[item].Label, FontScale);
    if (bSelected || bHovered) {
        bracketStretch = 0.0;
        if (bHovered) {
            bracketStretch = class'BTStaticUtils'.static.GetSelectionHoverStretch(hoverAge);
        }
        class'BTStaticUtils'.static.DrawSelectionSideBracketsAt(C, x, y, w, h, bracketStretch);
    }
    C.Style = oldStyle;
    C.DrawColor = oldColor;
}

#include classes/BTColorHashUtil.uci

defaultproperties
{
    StyleName="BTMultiColumnList"
    FontScale=FNS_Small
    GetItemHeight=GetCategoryHeight
    OnPreDraw=UpdateCategoryHover
    OnDrawItem=DrawCategory
    HoveredCategoryIndex=-1
}
