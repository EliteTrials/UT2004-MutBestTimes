// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_ComboBox extends GUIComboBox;

event InitComponent( GUIController myController, GUIComponent myOwner )
{
    super.InitComponent(myController, myOwner);

    Edit.bAlwaysNotify = true;
    Edit.StyleName = "BTEditBox";
    Edit.Style = Controller.GetStyle("BTEditBox", Edit.FontScale);
    Edit.BorderOffsets[0] = 8;
    Edit.BorderOffsets[1] = 3;
    Edit.BorderOffsets[2] = 6;
    Edit.BorderOffsets[3] = 3;

    MyShowListBtn.StyleName = "BTComboButton";
    MyShowListBtn.Style = Controller.GetStyle(MyShowListBtn.StyleName, MyShowListBtn.FontScale);
    MyShowListBtn.OnDraw = InternalOnDrawButton;
    MyShowListBtn.ImageIndex = -1;
    MyShowListBtn.Graphic = none;

    MyListBox.StyleName = "BTEditBox";
    MyListBox.Style = Controller.GetStyle(MyListBox.StyleName, MyListBox.FontScale);
    List.StyleName = "BTComboList";
    List.Style = Controller.GetStyle(List.StyleName, List.FontScale);
    List.SelectedStyleName = "BTListSelection";
    List.SelectedStyle = Controller.GetStyle(List.SelectedStyleName, List.FontScale);
    List.GetItemHeight = InternalGetItemHeight;
    List.OnRendered = InternalOnRenderedDropdownPanel;
    if (MyListBox.MyScrollBar != none) {
        MyListBox.MyScrollBar.OnRendered = InternalOnRenderedDropdownPanel;
    }
}

function InternalOnRenderedDropdownPanel(Canvas C)
{
    local float width, height, oldCurX, oldCurY;
    local float oldOrgX, oldOrgY, oldClipX, oldClipY;
    local byte oldStyle;
    local Color oldDrawColor, borderColor;

    if (MyListBox == none || !MyListBox.bVisible) {
        return;
    }

    width = MyListBox.ActualWidth();
    height = MyListBox.ActualHeight();
    if (width <= 0 || height <= 0) {
        return;
    }

    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;

    C.SetOrigin(MyListBox.ActualLeft(), MyListBox.ActualTop());
    C.SetClip(width, height);
    C.Style = 1;
    borderColor.R = 49;
    borderColor.G = 105;
    borderColor.B = 133;
    borderColor.A = 230;
    C.DrawColor = borderColor;

    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);
    C.SetPos(0, height - 1);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);
    C.SetPos(0, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, height, 0, 0, 1, 1);
    C.SetPos(width - 1, 0);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', 1, height, 0, 0, 1, 1);

    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
}

function HideListBox()
{
    super.HideListBox();
    if (MyShowListBtn != none) {
        MyShowListBtn.Graphic = none;
    }
}

function bool ShowListBox(GUIComponent Sender)
{
    local bool bHandled;

    bHandled = super.ShowListBox(Sender);
    if (MyShowListBtn != none) {
        MyShowListBtn.Graphic = none;
    }
    return bHandled;
}

function bool InternalOnDrawButton(Canvas C)
{
    local Texture arrowIcon;
    local float width, height, iconSize, oldCurX, oldCurY;
    local byte oldStyle;
    local Color oldDrawColor, arrowColor;

    if (MyShowListBtn == none) {
        return true;
    }

    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;
    width = MyShowListBtn.ActualWidth();
    height = MyShowListBtn.ActualHeight();
    if (MyShowListBtn.Style != none) {
        MyShowListBtn.Style.Draw(C, MyShowListBtn.MenuState,
            MyShowListBtn.ActualLeft(), MyShowListBtn.ActualTop(), width, height);
    }

    arrowIcon = class'BTClient_STY_VertDownButton'.default.ArrowIcon;
    if (MyListBox != none && MyListBox.bVisible) {
        arrowIcon = class'BTClient_STY_VertUpButton'.default.ArrowIcon;
    }

    arrowColor.R = 91;
    arrowColor.G = 170;
    arrowColor.B = 185;
    arrowColor.A = 220;
    if (MyShowListBtn.MenuState == MSAT_Watched || MyShowListBtn.MenuState == MSAT_Focused) {
        arrowColor.R = 126;
        arrowColor.G = 218;
        arrowColor.B = 218;
        arrowColor.A = 255;
    } else if (MyShowListBtn.MenuState == MSAT_Pressed) {
        arrowColor.R = 255;
        arrowColor.G = 215;
        arrowColor.B = 104;
        arrowColor.A = 255;
    } else if (MyShowListBtn.MenuState == MSAT_Disabled) {
        arrowColor.R = 82;
        arrowColor.G = 105;
        arrowColor.B = 116;
        arrowColor.A = 170;
    }

    iconSize = FMin(16, FMin(width - 4, height - 4));
    if (arrowIcon != none && iconSize > 0) {
        C.Style = 5;
        C.DrawColor = arrowColor;
        C.SetPos(MyShowListBtn.ActualLeft() + (width - iconSize)*0.5,
            MyShowListBtn.ActualTop() + (height - iconSize)*0.5);
        C.DrawTileClipped(arrowIcon, iconSize, iconSize, 0, 0, arrowIcon.USize, arrowIcon.VSize);
    }

    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    return true;
}

function float InternalGetItemHeight( Canvas C )
{
    local float xl, yl;

    List.Style.TextSize( C, List.MenuState, "T", xl, yl, List.FontScale );
    return yl + 8;
}

defaultproperties
{
}
