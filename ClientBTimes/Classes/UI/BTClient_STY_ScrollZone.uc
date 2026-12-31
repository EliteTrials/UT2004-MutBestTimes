// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_STY_ScrollZone extends STY2ScrollZone;

private function bool InternalOnDraw(Canvas C, eMenuState MenuState, float Left, float Top, float Width, float Height)
{
    local float railWidth, railLeft, oldCurX, oldCurY;
    local byte oldStyle;
    local Color oldDrawColor, railColor, insetColor;

    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;
    C.Style = 1;

    railWidth = FMin(Width, FMax(4.0, Width * 0.22));
    railLeft = Left + (Width - railWidth) * 0.5;
    railColor.R = 4;
    railColor.G = 16;
    railColor.B = 29;
    railColor.A = 190;
    insetColor.R = 10;
    insetColor.G = 43;
    insetColor.B = 62;
    insetColor.A = 220;
    if (MenuState == MSAT_Watched || MenuState == MSAT_Focused) {
        railColor.R = 5;
        railColor.G = 26;
        railColor.B = 42;
        railColor.A = 220;
        insetColor.R = 13;
        insetColor.G = 70;
        insetColor.B = 91;
        insetColor.A = 240;
    }

    C.DrawColor = railColor;
    C.SetPos(railLeft, Top);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', railWidth, Height, 0, 0, 1, 1);

    if (railWidth > 2.0) {
        C.DrawColor = insetColor;
        C.SetPos(railLeft + 1, Top);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', railWidth - 2, Height, 0, 0, 1, 1);
    }

    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    return true;
}

defaultproperties
{
    KeyName="BTScrollZone"
    OnDraw=InternalOnDraw
}
