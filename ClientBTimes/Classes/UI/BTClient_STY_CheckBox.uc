// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_STY_CheckBox extends GUI2Styles;

private function DrawBlock(Canvas C, float X, float Y, float Width, float Height, Color Tint)
{
    if (Width <= 0 || Height <= 0) {
        return;
    }

    C.DrawColor = Tint;
    C.SetPos(X, Y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', Width, Height, 0, 0, 1, 1);
}

private function bool InternalOnDraw(Canvas C, eMenuState MenuState, float Left, float Top, float Width, float Height)
{
    local float oldCurX, oldCurY;
    local byte oldStyle;
    local Color oldDrawColor, borderColor, faceColor;

    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;
    C.Style = 1;

    borderColor.R = 72;
    borderColor.G = 105;
    borderColor.B = 124;
    borderColor.A = 230;
    faceColor.R = 4;
    faceColor.G = 19;
    faceColor.B = 32;
    faceColor.A = 235;

    if (MenuState == MSAT_Watched || MenuState == MSAT_Focused) {
        borderColor.R = 68;
        borderColor.G = 170;
        borderColor.B = 187;
        borderColor.A = 255;
        faceColor.G = 27;
        faceColor.B = 43;
    } else if (MenuState == MSAT_Pressed) {
        borderColor.R = 185;
        borderColor.G = 145;
        borderColor.B = 65;
        borderColor.A = 255;
        faceColor.R = 31;
        faceColor.G = 29;
        faceColor.B = 24;
    } else if (MenuState == MSAT_Disabled) {
        borderColor.R = 60;
        borderColor.G = 73;
        borderColor.B = 82;
        borderColor.A = 165;
        faceColor.R = 9;
        faceColor.G = 15;
        faceColor.B = 21;
        faceColor.A = 190;
    }

    DrawBlock(C, Left, Top, Width, Height, borderColor);
    DrawBlock(C, Left + 1, Top + 1, Width - 2, Height - 2, faceColor);

    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    return true;
}

defaultproperties
{
    KeyName="BTCheckBox"
    OnDraw=InternalOnDraw
}
