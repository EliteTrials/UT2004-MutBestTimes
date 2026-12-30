class BTClient_STY_TabButton extends BTClient_STY_Button;

var() bool bOpaqueBackground;

function bool DrawTabButton(Canvas C, eMenuState MenuState, float left, float top, float width, float height)
{
    local float indicatorSize, stateIntensity, fillStrength;
    local byte oldStyle;
    local Color oldColor, idleLineColor, activeLineColor, underlineColor;
    local bool bHovered, bSelected;
    local eMenuState backgroundState;
    local Texture fadeTexture;

    bHovered = Controller.MouseX >= left && Controller.MouseX <= left + width
        && Controller.MouseY >= top && Controller.MouseY <= top + height;
    bSelected = MenuState == MSAT_Focused || MenuState == MSAT_Pressed;
    backgroundState = MenuState;
    if ((bHovered || bSelected) && MenuState != MSAT_Disabled) {
        backgroundState = MSAT_Watched;
    }
    if (bOpaqueBackground && height < width*0.65) {
        oldStyle = C.Style;
        oldColor = C.DrawColor;
        C.Style = 1;
        C.DrawColor = C.MakeColor(13, 52, 68, 255);
        if (MenuState == MSAT_Disabled) {
            C.DrawColor = C.MakeColor(21, 43, 53, 255);
        }
        C.SetPos(left, top);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);
        C.Style = oldStyle;
        C.DrawColor = oldColor;
    }
    fadeTexture = Texture'TabButtonFadeInverted';
    if (height >= width*0.65) {
        fadeTexture = Texture'VerticalTabGradient';
        fillStrength = 0.45;
        if (bSelected) {
            fillStrength = 1.0;
        }
    }
    stateIntensity = DrawButtonSurface(C, backgroundState, left, top, width, height, false, fadeTexture, fillStrength);
    // The vertical icon rail draws its own right-edge indicator after this style pass.
    if (height >= width*0.65) {
        return true;
    }

    idleLineColor = C.MakeColor(42, 91, 112, 145);
    activeLineColor = C.MakeColor(113, 201, 232, 255);
    if (MenuState == MSAT_Disabled) {
        idleLineColor = C.MakeColor(88, 105, 117, 130);
        activeLineColor = idleLineColor;
    }
    underlineColor = C.MakeColor(
        byte(idleLineColor.R + (activeLineColor.R - idleLineColor.R)*stateIntensity),
        byte(idleLineColor.G + (activeLineColor.G - idleLineColor.G)*stateIntensity),
        byte(idleLineColor.B + (activeLineColor.B - idleLineColor.B)*stateIntensity),
        byte(idleLineColor.A + (activeLineColor.A - idleLineColor.A)*stateIntensity));

    oldStyle = C.Style;
    oldColor = C.DrawColor;
    C.Style = 5;
    C.DrawColor = underlineColor;
    indicatorSize = FClamp(height*0.06, 2.0, 4.0);
    C.SetPos(left, top + height - indicatorSize);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, indicatorSize, 0, 0, 1, 1);
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    return true;
}

defaultproperties
{
	KeyName="BTTabButton"
	bDrawIdleUnderline=false
	ButtonFadeTexture=Texture'TabButtonFadeInverted'
	BorderOffsets(0)=12
	BorderOffsets(2)=12

    FontColors(2)=(R=255,G=255,B=255,A=255)
    FontColors(3)=(R=255,G=255,B=255,A=255)
    FontColors(1)=(R=255,G=255,B=255,A=255)
	FontColors(4)=(R=128,G=128,B=128)

	ImgColors(0)=(R=40,G=137,B=185,A=0)
    ImgColors(1)=(R=45,G=110,B=164,A=225)
    ImgColors(2)=(R=30,G=94,B=148,A=220)
    ImgColors(3)=(R=14,G=53,B=89,A=200)
    ImgColors(4)=(R=80,G=88,B=94,A=80)

    FontNames(0)="UT2MidGameFont"
    FontNames(1)="UT2MidGameFont"
    FontNames(2)="UT2MidGameFont"
    FontNames(3)="UT2MidGameFont"
    FontNames(4)="UT2MidGameFont"
    FontNames(5)="UT2MidGameFont"
    FontNames(6)="UT2MidGameFont"
    FontNames(7)="UT2MidGameFont"
    FontNames(8)="UT2MidGameFont"
    FontNames(9)="UT2MidGameFont"
    FontNames(10)="UT2MidGameFont"
    FontNames(11)="UT2MidGameFont"
    FontNames(12)="UT2MidGameFont"
    FontNames(13)="UT2MidGameFont"
    FontNames(14)="UT2MidGameFont"
    OnDraw=DrawTabButton
}
