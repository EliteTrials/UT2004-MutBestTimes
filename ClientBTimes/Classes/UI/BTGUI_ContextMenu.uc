// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_ContextMenu extends GUIContextMenu;

var() color SeparatorColor;
var() float SeparatorMargin;

private function bool HasSeparatorBefore(int index)
{
    if (index <= 0) {
        return false;
    }

    // Keep action indices intact for the native selection and existing handlers.
    return ContextItems[index] ~= "Ping in Chat"
        || ContextItems[index] ~= "Sell Item to Vendor"
        || ContextItems[index] ~= "Erase Record";
}

private function bool DrawMenu(Canvas C)
{
    local float x, y, width, rowY, textY, textWidth, textHeight;
    local byte oldStyle;
    local Color oldColor;
    local Font oldFont;
    local GUIFont menuFont;
    local int i;

    // Native context menus are opened without InitComponent. DrawMenu is bound
    // in defaultproperties so the smaller labels are used on every menu.
    x = ClientBounds[0];
    y = ClientBounds[1];
    width = ClientBounds[2] - x;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    oldFont = C.Font;
    menuFont = Controller.GetMenuFont("UT2SmallFont");
    if (menuFont != none) {
        C.Font = menuFont.GetFont(Controller.ResX);
    }
    C.Style = 1;
    for (i = 0; i < ContextItems.Length; ++i) {
        rowY = y + i * ItemHeight;
        if (i == ItemIndex && SelectionStyle != none) {
            SelectionStyle.Draw(C, MSAT_Blurry, x, rowY, width, ItemHeight);
        }
        if (HasSeparatorBefore(i)) {
            C.Style = 5;
            C.DrawColor = SeparatorColor;
            C.SetPos(x + 4, rowY);
            C.DrawTile(Texture'Engine.WhiteTexture', width - 8, 1, 0, 0, 1, 1);
        }
        C.StrLen(ContextItems[i], textWidth, textHeight);
        textY = rowY + (ItemHeight - textHeight) * 0.5;
        C.Style = 1;
        C.DrawColor = class'Canvas'.static.MakeColor(219, 230, 243, 255);
        if (i == ItemIndex) {
            C.DrawColor = class'Canvas'.static.MakeColor(255, 255, 255, 255);
        }
        C.SetPos(x + 12, textY);
        C.DrawTextClipped(ContextItems[i]);
    }
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    C.Font = oldFont;
    return true;
}

defaultproperties
{
    StyleName="BTContextMenu"
    SelectionStyleName="BTContextSelection"
    OnDraw=DrawMenu
    FontScale=FNS_Medium
    SeparatorColor=(R=58,G=106,B=137,A=210)
    SeparatorMargin=3
}
