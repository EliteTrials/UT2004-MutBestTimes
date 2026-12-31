//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTClient_STY_VertScrollButton extends GUI2Styles;

#exec texture import name=BTScrollArrowUp file="Resources/BTScrollArrowUp.tga" mips=off DXT=5 LODSet=5 ALPHA=1
#exec texture import name=BTScrollArrowDown file="Resources/BTScrollArrowDown.tga" mips=off DXT=5 LODSet=5 ALPHA=1

var Texture ArrowIcon;
var bool bPointUp;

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
    local float oldCurX, oldCurY, iconSize;
    local byte oldStyle;
    local Color oldDrawColor, separatorColor, faceColor, arrowColor;

    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldStyle = C.Style;
    oldDrawColor = C.DrawColor;
    C.Style = 1;

    faceColor.R = 5;
    faceColor.G = 20;
    faceColor.B = 34;
    faceColor.A = 245;
    separatorColor.R = 20;
    separatorColor.G = 53;
    separatorColor.B = 70;
    separatorColor.A = 230;
    arrowColor.R = 91;
    arrowColor.G = 170;
    arrowColor.B = 185;
    arrowColor.A = 220;

    if (MenuState == MSAT_Watched || MenuState == MSAT_Focused) {
        faceColor.G = 29;
        faceColor.B = 42;
        arrowColor.R = 126;
        arrowColor.G = 218;
        arrowColor.B = 218;
        arrowColor.A = 255;
    } else if (MenuState == MSAT_Pressed) {
        faceColor.R = 30;
        faceColor.G = 31;
        faceColor.B = 29;
        separatorColor.R = 139;
        separatorColor.G = 104;
        separatorColor.B = 43;
        arrowColor.R = 255;
        arrowColor.G = 215;
        arrowColor.B = 104;
    } else if (MenuState == MSAT_Disabled) {
        faceColor.R = 5;
        faceColor.G = 17;
        faceColor.B = 29;
        faceColor.A = 190;
        arrowColor.R = 82;
        arrowColor.G = 105;
        arrowColor.B = 116;
        arrowColor.A = 170;
    }

    DrawBlock(C, Left, Top, Width, Height, faceColor);
    if (bPointUp) {
        DrawBlock(C, Left, Top + Height - 1, Width, 1, separatorColor);
    } else {
        DrawBlock(C, Left, Top, Width, 1, separatorColor);
    }

    if (ArrowIcon != none) {
        iconSize = FMin(16, FMin(Width - 4, Height - 4));
        C.DrawColor = arrowColor;
        C.SetPos(Left + (Width - iconSize) * 0.5, Top + (Height - iconSize) * 0.5);
        C.DrawTileClipped(ArrowIcon, iconSize, iconSize, 0, 0, ArrowIcon.USize, ArrowIcon.VSize);
    }

    C.CurX = oldCurX;
    C.CurY = oldCurY;
    C.Style = oldStyle;
    C.DrawColor = oldDrawColor;
    return true;
}

defaultproperties
{
    ArrowIcon=Texture'BTScrollArrowUp'
    OnDraw=InternalOnDraw
}
