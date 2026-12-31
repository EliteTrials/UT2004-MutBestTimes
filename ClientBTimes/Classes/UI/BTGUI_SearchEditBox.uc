// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_SearchEditBox extends GUIEditBox;

var localized string Placeholder;

function DrawPlaceholder(Canvas C)
{
    class'BTStaticUtils'.static.DrawEditBoxPlaceholder(C, self, Placeholder);
}

defaultproperties
{
    Placeholder="Search"
    OnRendered=DrawPlaceholder
}
