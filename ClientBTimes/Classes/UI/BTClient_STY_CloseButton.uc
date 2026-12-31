class BTClient_STY_CloseButton extends BTClient_STY_Button;

function bool DrawCloseButton(Canvas C, eMenuState MenuState, float left, float top, float width, float height)
{
    local byte oldStyle;
    local Color oldColor, fillColor;

    switch (MenuState) {
        case MSAT_Watched:
            fillColor = C.MakeColor(22, 68, 94, 255);
            break;
        case MSAT_Pressed:
            fillColor = C.MakeColor(12, 42, 66, 255);
            break;
        case MSAT_Disabled:
            fillColor = C.MakeColor(80, 88, 94, 128);
            break;
        default:
            fillColor = C.MakeColor(11, 33, 48, 255);
            break;
    }

    oldStyle = C.Style;
    oldColor = C.DrawColor;
    C.Style = 1;
    C.DrawColor = fillColor;
    C.SetPos(left, top);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    return true;
}

defaultproperties
{
	KeyName="BTCloseButton"
    bDrawIdleUnderline=false

    ImgColors(0)=(R=22,G=68,B=94,A=0)
    ImgColors(1)=(R=22,G=68,B=94,A=180)
    ImgColors(2)=(R=40,G=105,B=137,A=210)
    ImgColors(3)=(R=12,G=42,B=66,A=190)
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
    OnDraw=DrawCloseButton
}
