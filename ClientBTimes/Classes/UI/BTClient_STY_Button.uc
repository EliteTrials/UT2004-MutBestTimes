class BTClient_STY_Button extends BTClient_STY_HUD;

struct sButtonHoverState
{
    var float Left, Top, Width, Height, Intensity, UpdatedAt;
};

var() bool bDrawIdleUnderline;
var() Texture ButtonFadeTexture;
var private array<sButtonHoverState> ButtonHoverStates;
var private int CachedButtonHoverStateIndex;

final function bool DrawFadedButton(Canvas C, eMenuState MenuState, float left, float top, float width, float height)
{
    DrawButtonSurface(C, MenuState, left, top, width, height, true);
    return true;
}

final function float DrawButtonSurface(
    Canvas C,
    eMenuState MenuState,
    float left,
    float top,
    float width,
    float height,
    bool bDrawUnderline,
    optional Texture fadeTexture,
    optional float fillStrength)
{
    local int stateIndex, hoverStateIndex;
    local float now, deltaTime, stateIntensity, targetIntensity, underlineHeight;
    local byte oldStyle;
    local bool bActiveState, bHovered;
    local Color oldColor, fillColor, idleLineColor, activeLineColor, underlineColor;

    if (fadeTexture == none) {
        fadeTexture = ButtonFadeTexture;
    }

    stateIndex = int(MenuState);
    bHovered = MenuState != MSAT_Disabled
        && Controller.MouseX >= left && Controller.MouseX <= left + width
        && Controller.MouseY >= top && Controller.MouseY <= top + height;
    bActiveState = MenuState == MSAT_Watched || MenuState == MSAT_Pressed || bHovered;
    now = Controller.ViewportOwner.Actor.Level.TimeSeconds;
    hoverStateIndex = FindButtonHoverState(left, top, width, height);
    deltaTime = FClamp(now - ButtonHoverStates[hoverStateIndex].UpdatedAt, 0.0, 0.1);
    ButtonHoverStates[hoverStateIndex].UpdatedAt = now;
    targetIntensity = 1.0;
    if (fillStrength > 0.0) {
        targetIntensity = FClamp(fillStrength, 0.0, 1.0);
    }
    if (bActiveState && ButtonHoverStates[hoverStateIndex].Intensity < targetIntensity) {
        ButtonHoverStates[hoverStateIndex].Intensity = FMin(targetIntensity,
            ButtonHoverStates[hoverStateIndex].Intensity + deltaTime/0.22);
    } else {
        if (!bActiveState) {
            targetIntensity = 0.0;
        }
        ButtonHoverStates[hoverStateIndex].Intensity = FMax(targetIntensity,
            ButtonHoverStates[hoverStateIndex].Intensity - deltaTime/0.18);
    }
    stateIntensity = ButtonHoverStates[hoverStateIndex].Intensity;

    if (MenuState == MSAT_Blurry) {
        stateIndex = 1;
    }
    fillColor = ImgColors[stateIndex];
    fillColor.A = byte(fillColor.A*stateIntensity);

    idleLineColor = ImgColors[0];
    idleLineColor.A = 170;
    activeLineColor = ImgColors[stateIndex];
    activeLineColor.A = 255;
    underlineColor = C.MakeColor(
        byte(idleLineColor.R + (activeLineColor.R - idleLineColor.R)*stateIntensity),
        byte(idleLineColor.G + (activeLineColor.G - idleLineColor.G)*stateIntensity),
        byte(idleLineColor.B + (activeLineColor.B - idleLineColor.B)*stateIntensity),
        byte(idleLineColor.A + (activeLineColor.A - idleLineColor.A)*stateIntensity));
    if (MenuState == MSAT_Disabled) {
        underlineColor = ImgColors[4];
        underlineColor.A = 130;
    }

    oldStyle = C.Style;
    oldColor = C.DrawColor;
    C.Style = 5;
    if (fillColor.A > 0) {
        C.DrawColor = fillColor;
        C.SetPos(left, top);
        C.DrawTileClipped(fadeTexture, width, height, 0, 0, 512, 64);
    }
    if (bDrawUnderline && (bDrawIdleUnderline || MenuState != MSAT_Blurry || stateIntensity > 0.0)) {
        underlineHeight = FClamp(height*0.06, 2.0, 4.0);
        C.DrawColor = underlineColor;
        C.SetPos(left, top + height - underlineHeight);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', width, underlineHeight, 0, 0, 1, 1);
    }
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    return stateIntensity;
}

private function int FindButtonHoverState(float left, float top, float width, float height)
{
    local int i;

    if (CachedButtonHoverStateIndex >= 0 && CachedButtonHoverStateIndex < ButtonHoverStates.Length
        && ButtonHoverStates[CachedButtonHoverStateIndex].Left == left
        && ButtonHoverStates[CachedButtonHoverStateIndex].Top == top
        && ButtonHoverStates[CachedButtonHoverStateIndex].Width == width
        && ButtonHoverStates[CachedButtonHoverStateIndex].Height == height) {
        return CachedButtonHoverStateIndex;
    }

    for (i = 0; i < ButtonHoverStates.Length; ++i) {
        if (ButtonHoverStates[i].Left == left
            && ButtonHoverStates[i].Top == top
            && ButtonHoverStates[i].Width == width
            && ButtonHoverStates[i].Height == height) {
            CachedButtonHoverStateIndex = i;
            return i;
        }
    }

    i = ButtonHoverStates.Length;
    ButtonHoverStates.Length = i + 1;
    ButtonHoverStates[i].Left = left;
    ButtonHoverStates[i].Top = top;
    ButtonHoverStates[i].Width = width;
    ButtonHoverStates[i].Height = height;
    ButtonHoverStates[i].Intensity = 0.0;
    ButtonHoverStates[i].UpdatedAt = Controller.ViewportOwner.Actor.Level.TimeSeconds;
    CachedButtonHoverStateIndex = i;
    return i;
}

defaultproperties
{
    KeyName="BTButton"

    bDrawIdleUnderline=true
    ButtonFadeTexture=Texture'ButtonFade'

    ImgColors(0)=(R=40,G=137,B=185,A=28)
    ImgColors(1)=(R=22,G=79,B=128,A=185)
    ImgColors(2)=(R=30,G=94,B=148,A=205)
    ImgColors(3)=(R=14,G=53,B=89,A=180)
    ImgColors(4)=(R=80,G=88,B=94,A=80)

    FontColors(2)=(R=255,G=255,B=255)
    FontColors(3)=(R=255,G=255,B=255)
    FontColors(4)=(R=128,G=128,B=128)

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
    OnDraw=DrawFadedButton
}
