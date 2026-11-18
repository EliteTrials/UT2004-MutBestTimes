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
    local float iconSize, x, y, oldCurX, oldCurY;
    local byte oldStyle;
    local Color oldDrawColor, markerColor, markerShade;
    local Material icon;
    local Texture iconTexture;
    local bool bHasChildren;

    if (List == none) {
        return;
    }

    iconSize = FMin(List.ItemHeight * 0.58, 24);
    if (iconSize <= 0) {
        return;
    }

    oldDrawColor = C.DrawColor;
    oldStyle = C.Style;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    C.DrawColor = class'HUD'.default.WhiteColor;
    C.Style = 1;
    markerColor.R = 44;
    markerColor.G = 203;
    markerColor.B = 144;
    markerColor.A = 255;
    markerShade.R = 23;
    markerShade.G = 59;
    markerShade.B = 67;
    markerShade.A = 255;

    for (i = 0; i < List.ItemsPerPage; ++i) {
        elementIndex = List.FindVisibleIndex(List.Top, i + 1);
        if (!List.IsValidIndex(elementIndex)) {
            break;
        }

        y = List.ClientBounds[1] + i * List.ItemHeight;
        if (elementIndex == List.Index) {
            C.DrawColor = markerColor;
            C.SetPos(List.ClientBounds[0] + 1, y);
            C.DrawTileClipped(Texture'Engine.WhiteTexture', 4, List.ItemHeight, 0, 0, 1, 1);
            C.DrawColor = markerShade;
            C.SetPos(List.ClientBounds[0] + 5, y);
            C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, List.ItemHeight, 0, 0, 1, 1);
        }

        if (!List.Elements[elementIndex].bEnabled) {
            continue;
        }

        icon = ResolveCategoryIcon(List.Elements[elementIndex].Value);
        if (icon == none) {
            continue;
        }

        iconTexture = Texture(icon);
        x = List.ClientBounds[0]
            + List.SelectedPrefixWidth * (List.Elements[elementIndex].Level + 1)
            - 4;
        bHasChildren = List.HasChildren(elementIndex);
        if (!bHasChildren) {
            x -= FMax(3, iconSize * 0.2);
        }
        y += (List.ItemHeight - iconSize) * 0.5;
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.SetPos(x, y);
        if (iconTexture != none) {
            C.DrawTileClipped(icon, iconSize, iconSize, 0, 0, iconTexture.USize, iconTexture.VSize);
        } else {
            C.DrawTileClipped(icon, iconSize, iconSize, 0, 0, 64, 64);
        }
    }

    C.DrawColor = oldDrawColor;
    C.Style = oldStyle;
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
