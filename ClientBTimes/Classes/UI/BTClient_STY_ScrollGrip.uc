// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_STY_ScrollGrip extends STY2VertGrip;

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
    local float thumbWidth, thumbLeft, markWidth, markLeft, markY, oldCurX, oldCurY;
    local byte oldStyle;
    local Color oldDrawColor, borderColor, thumbColor, markColor;

    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;
    C.Style = 1;

    thumbWidth = FMin(12.0, FMax(7.0, Width * 0.40));
    thumbWidth = FMin(Width, thumbWidth);
    thumbLeft = Left + (Width - thumbWidth) * 0.5;
    borderColor.R = 3;
    borderColor.G = 20;
    borderColor.B = 34;
    borderColor.A = 245;
    thumbColor.R = 31;
    thumbColor.G = 122;
    thumbColor.B = 143;
    thumbColor.A = 235;
    markColor.R = 157;
    markColor.G = 207;
    markColor.B = 216;
    markColor.A = 255;

    if (MenuState == MSAT_Watched || MenuState == MSAT_Focused) {
        thumbColor.R = 37;
        thumbColor.G = 166;
        thumbColor.B = 176;
        thumbColor.A = 255;
        markColor.R = 195;
        markColor.G = 246;
        markColor.B = 239;
        markColor.A = 255;
    } else if (MenuState == MSAT_Pressed) {
        thumbColor.R = 236;
        thumbColor.G = 174;
        thumbColor.B = 54;
        thumbColor.A = 255;
        markColor.R = 255;
        markColor.G = 235;
        markColor.B = 172;
        markColor.A = 255;
    } else if (MenuState == MSAT_Disabled) {
        thumbColor.R = 75;
        thumbColor.G = 95;
        thumbColor.B = 110;
        thumbColor.A = 170;
        markColor.R = 125;
        markColor.G = 145;
        markColor.B = 155;
        markColor.A = 170;
    }

    DrawBlock(C, thumbLeft, Top + 1, thumbWidth, Height - 2, borderColor);
    DrawBlock(C, thumbLeft + 1, Top + 2, thumbWidth - 2, Height - 4, thumbColor);

    markWidth = FMin(5.0, thumbWidth - 4);
    markLeft = Left + (Width - markWidth) * 0.5;
    markY = Top + Height * 0.5 - 2;
    DrawBlock(C, markLeft, markY, markWidth, 1, markColor);
    DrawBlock(C, markLeft, markY + 2, markWidth, 1, markColor);
    DrawBlock(C, markLeft, markY + 4, markWidth, 1, markColor);

    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    return true;
}

defaultproperties
{
    KeyName="BTVertGrip"
    OnDraw=InternalOnDraw
}
