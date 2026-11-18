// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_STY2EditBox extends STY2EditBox;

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

    borderColor.R = 49;
    borderColor.G = 105;
    borderColor.B = 133;
    borderColor.A = 230;
    faceColor.R = 3;
    faceColor.G = 21;
    faceColor.B = 38;
    faceColor.A = 238;

    if (MenuState == MSAT_Watched) {
        borderColor.R = 57;
        borderColor.G = 145;
        borderColor.B = 171;
        faceColor.G = 27;
        faceColor.B = 46;
    } else if (MenuState == MSAT_Focused || MenuState == MSAT_Pressed) {
        borderColor.R = 56;
        borderColor.G = 195;
        borderColor.B = 205;
        borderColor.A = 255;
        faceColor.G = 34;
        faceColor.B = 53;
    } else if (MenuState == MSAT_Disabled) {
        borderColor.R = 48;
        borderColor.G = 67;
        borderColor.B = 80;
        borderColor.A = 175;
        faceColor.R = 8;
        faceColor.G = 16;
        faceColor.B = 25;
        faceColor.A = 200;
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
    KeyName="BTEditBox"
    OnDraw=InternalOnDraw

    FontColors(0)=(R=222,G=233,B=244,A=255)
    FontColors(1)=(R=255,G=255,B=255,A=255)
    FontColors(2)=(R=255,G=255,B=255,A=255)
    FontColors(3)=(R=255,G=255,B=255,A=255)
    FontColors(4)=(R=133,G=148,B=160,A=255)

    Images(0)=Texture'BTScoreBoardBG'
    Images(1)=Texture'BTScoreBoardBG'
    Images(2)=Texture'BTScoreBoardBG'
    Images(3)=Texture'BTScoreBoardBG'
    Images(4)=Texture'BTScoreBoardBG'

    BorderOffsets(0)=8
    BorderOffsets(1)=4
    BorderOffsets(2)=6
    BorderOffsets(3)=4

    ImgColors(0)=(R=255,G=255,B=255,A=255)
    ImgColors(1)=(R=255,G=255,B=255,A=255)
    ImgColors(2)=(R=255,G=255,B=255,A=255)
    ImgColors(3)=(R=255,G=255,B=255,A=255)
    ImgColors(4)=(R=255,G=255,B=255,A=255)
}
