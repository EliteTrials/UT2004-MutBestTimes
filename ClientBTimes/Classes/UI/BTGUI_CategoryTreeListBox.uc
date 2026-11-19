// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
// Shared category tree visuals for the Store and Accolades panels.
//=============================================================================
class BTGUI_CategoryTreeListBox extends GUITreeListBox;

delegate Material ResolveCategoryIcon(string categoryValue);

function InitComponent(GUIController MyController, GUIComponent MyOwner)
{
    super.InitComponent(MyController, MyOwner);

    if (List != none) {
        List.SelectedStyleName = "BTCategorySelection";
        List.SelectedStyle = MyController.GetStyle(List.SelectedStyleName, List.FontScale);
        List.OnRendered = InternalOnCategoriesRendered;
        List.GetItemHeight = InternalGetCategoryItemHeight;
    }
}

function InternalOnCategoriesRendered(Canvas C)
{
    local int i, elementIndex;
    local float left, right, x, y, width, height, iconSize, textWidth, textHeight, oldCurX, oldCurY;
    local byte oldStyle;
    local Color oldDrawColor, textColor;
    local Font oldFont;
    local Material icon;
    local string caption;

    if (List == none || List.ItemHeight <= 0) {
        return;
    }

    left = List.ClientBounds[0];
    right = List.ClientBounds[2];
    height = List.ItemHeight;
    iconSize = FMin(height * 0.58, 24);
    oldDrawColor = C.DrawColor;
    oldStyle = C.Style;
    oldFont = C.Font;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    C.Style = 1;

    for (i = 0; i < List.ItemsPerPage; ++i) {
        elementIndex = List.FindVisibleIndex(List.Top, i + 1);
        if (!List.IsValidIndex(elementIndex)) {
            break;
        }

        y = List.ClientBounds[1] + i * height;
        C.DrawColor = #0x08192AFF;
        textColor = #0xEDAD00FF;
        if (elementIndex == List.Index) {
            C.DrawColor = #0x104553FF;
            textColor = class'HUD'.default.WhiteColor;
        }
        C.SetPos(left, y);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', right - left, height, 0, 0, 1, 1);

        if (elementIndex == List.Index) {
            C.DrawColor = #0x2CCB90FF;
            C.SetPos(left, y);
            C.DrawTileClipped(Texture'Engine.WhiteTexture', 4, height, 0, 0, 1, 1);
        }
        if (!List.Elements[elementIndex].bEnabled) {
            textColor = #0x90A5B3FF;
        }

        C.Font = class'UT2MidGameFont'.static.GetMidGameFont(C.SizeX);
        x = left + 8 + List.SelectedPrefixWidth * List.Elements[elementIndex].Level;
        if (List.HasChildren(elementIndex)) {
            C.DrawColor = textColor;
            C.SetPos(FMax(left + 4, x - 7), y + (height - 18) * 0.5);
            C.DrawTextClipped(Eval(List.IsExpanded(elementIndex), "-", "+"));
            x += 9;
        }

        icon = ResolveCategoryIcon(List.Elements[elementIndex].Value);
        if (icon != none && x + iconSize < right - 8) {
            C.DrawColor = class'HUD'.default.WhiteColor;
            C.SetPos(x, y + (height - iconSize) * 0.5);
            C.DrawTileClipped(icon, iconSize, iconSize, 0, 0, icon.MaterialUSize(), icon.MaterialVSize());
        }
        x += iconSize + 8;

        width = right - x - 8;
        caption = List.Elements[elementIndex].Caption;
        C.StrLen(caption, textWidth, textHeight);
        if (textWidth > width) {
            C.Font = Font'UT2003Fonts.jFontSmallText800x600';
            C.StrLen(caption, textWidth, textHeight);
            if (textWidth > width) {
                caption = class'BTStaticUtils'.static.FitMessageText(C, caption, width, true);
            }
        }
        C.DrawColor = textColor;
        C.SetPos(x, y + (height - textHeight) * 0.5);
        C.DrawTextClipped(caption);
    }

    C.DrawColor = oldDrawColor;
    C.Style = oldStyle;
    C.Font = oldFont;
    C.SetPos(oldCurX, oldCurY);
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
