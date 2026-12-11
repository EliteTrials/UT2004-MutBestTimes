class BTClient_STY_PrimaryButton extends BTClient_STY_Button;

var private bool bHasButtonPosition;
var private float PrimaryHoverIntensity, PrimaryHoverUpdatedAt, LastButtonLeft, LastButtonTop;

final function bool DrawPrimaryButton(Canvas C, eMenuState MenuState, float left, float top, float width, float height)
{
    local float underlineHeight, now, deltaTime;
    local byte oldStyle;
    local byte activeAlpha, backgroundAlpha;
    local bool bActiveState;
    local Color oldColor, fillColor, underlineColor, idleUnderlineColor, activeUnderlineColor;

    switch (MenuState) {
        case MSAT_Watched:
            fillColor = C.MakeColor(232, 181, 72, 255);
            activeAlpha = 210;
            bActiveState = true;
            break;
        case MSAT_Focused:
            fillColor = C.MakeColor(232, 181, 72, 255);
            activeAlpha = 100;
            break;
        case MSAT_Pressed:
            fillColor = C.MakeColor(196, 145, 47, 255);
            activeAlpha = 195;
            bActiveState = true;
            break;
        case MSAT_Disabled:
            fillColor = C.MakeColor(92, 89, 67, 190);
            backgroundAlpha = 52;
            break;
        default:
            fillColor = C.MakeColor(232, 181, 72, 255);
            activeAlpha = 100;
            break;
    }

    now = Controller.ViewportOwner.Actor.Level.TimeSeconds;
    if (!bHasButtonPosition || left != LastButtonLeft || top != LastButtonTop) {
        PrimaryHoverIntensity = 0.0;
        PrimaryHoverUpdatedAt = now;
        bHasButtonPosition = true;
        LastButtonLeft = left;
        LastButtonTop = top;
    }
    deltaTime = FClamp(now - PrimaryHoverUpdatedAt, 0.0, 0.1);
    PrimaryHoverUpdatedAt = now;
    if (bActiveState) {
        PrimaryHoverIntensity = FMin(1.0, PrimaryHoverIntensity + deltaTime/0.22);
    } else {
        PrimaryHoverIntensity = FMax(0.0, PrimaryHoverIntensity - deltaTime/0.18);
    }
    if (MenuState == MSAT_Disabled) {
        backgroundAlpha = 30;
    } else {
        backgroundAlpha = byte(100.0 + (float(activeAlpha) - 100.0)*PrimaryHoverIntensity);
    }

    idleUnderlineColor = C.MakeColor(130, 138, 145, 190);
    activeUnderlineColor = C.MakeColor(232, 181, 72, 255);
    underlineColor = C.MakeColor(
        byte(idleUnderlineColor.R + (activeUnderlineColor.R - idleUnderlineColor.R)*PrimaryHoverIntensity),
        byte(idleUnderlineColor.G + (activeUnderlineColor.G - idleUnderlineColor.G)*PrimaryHoverIntensity),
        byte(idleUnderlineColor.B + (activeUnderlineColor.B - idleUnderlineColor.B)*PrimaryHoverIntensity),
        byte(idleUnderlineColor.A + (activeUnderlineColor.A - idleUnderlineColor.A)*PrimaryHoverIntensity));

    oldStyle = C.Style;
    oldColor = C.DrawColor;
    underlineHeight = FClamp(height*0.06, 2.0, 4.0);
    C.Style = 5;
    fillColor.A = backgroundAlpha;
    C.DrawColor = fillColor;
    C.SetPos(left, top);
    C.DrawTileClipped(Texture'ButtonFade', width, height, 0, 0, 512, 64);
    C.DrawColor = underlineColor;
    C.SetPos(left, top + height - underlineHeight);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', width, underlineHeight, 0, 0, 1, 1);
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    return true;
}

defaultproperties
{
    KeyName="BTPrimaryButton"

    FontColors(0)=(R=255,G=255,B=255,A=205)
    FontColors(1)=(R=255,G=255,B=255,A=255)
    FontColors(2)=(R=255,G=255,B=255,A=255)
    FontColors(3)=(R=255,G=255,B=255,A=255)
    FontColors(4)=(R=102,G=105,B=108,A=220)

    OnDraw=DrawPrimaryButton
}
