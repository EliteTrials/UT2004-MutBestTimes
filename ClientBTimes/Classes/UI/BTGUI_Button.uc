// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_Button extends GUIButton;

private function bool EnsureControlHeight(Canvas C)
{
    return class'BTGUI_ControlMetrics'.static.EnsureMinHeight(self);
}

defaultproperties
{
    OnPreDraw=EnsureControlHeight
}
