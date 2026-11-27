class BTGUI_PersonalGhostToggle extends GUIButton;

var bool bRacePersonalBest;

final function float GetPreferredWidth(float height)
{
    return FMax(80.0, height*2.5);
}

private function bool ToggleGhost(GUIComponent sender)
{
    bRacePersonalBest = !bRacePersonalBest;
    SetHint(Eval(bRacePersonalBest, "Race your personal best ghost (on)", "Race your personal best ghost (off)"));
    return true;
}

private function bool DrawGhostToggle(Canvas C)
{
    local float x, y, w, h, size, oldX, oldY, textWidth, textHeight, labelWidth, iconLeft;
    local bool bShowState;
    local string stateText;
    local byte oldStyle;
    local Color oldColor;
    local Color outlineColor, stateColor;
    local Texture icon;
    local Font oldFont;

    if (!bVisible) {
        return true;
    }

    x = ActualLeft();
    y = ActualTop();
    w = ActualWidth();
    h = ActualHeight();
    if (w < 2.0 || h < 2.0) {
        return true;
    }

    size = FMin(30.0, FMin(w, h)*0.62);
    oldX = C.CurX;
    oldY = C.CurY;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    oldFont = C.Font;
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.StrLen("ON", labelWidth, textHeight);
    C.StrLen("OFF", textWidth, textHeight);
    labelWidth = FMax(labelWidth, textWidth);
    bShowState = w >= size + labelWidth + 20.0 && h >= textHeight + 4.0;
    iconLeft = x + (w - size)*0.5;
    if (bShowState) {
        iconLeft = x + (w - size - labelWidth - 6.0)*0.5;
    }

    C.Style = 5;
    C.DrawColor = class'Canvas'.static.MakeColor(9, 32, 49, 245);
    C.SetPos(x, y);
    C.DrawTile(Texture'Engine.WhiteTexture', w, h, 0, 0, 1, 1);
    if (bRacePersonalBest) {
        stateColor = class'BTClient_Ghost'.default.PersonalBestPulseColor;
        outlineColor = stateColor;
    } else {
        stateColor = class'Canvas'.static.MakeColor(131, 153, 165, 255);
        outlineColor = class'Canvas'.static.MakeColor(78, 113, 132, 220);
    }
    if (MenuState == MSAT_Watched || MenuState == MSAT_Focused) {
        if (bRacePersonalBest) {
            outlineColor = class'Canvas'.static.MakeColor(116, 250, 164, 255);
        } else {
            outlineColor = class'Canvas'.static.MakeColor(132, 184, 202, 255);
        }
    }
    C.DrawColor = outlineColor;
    C.SetPos(x, y);
    C.DrawTile(Texture'Engine.WhiteTexture', w, 1, 0, 0, 1, 1);
    C.SetPos(x, y + h - 1);
    C.DrawTile(Texture'Engine.WhiteTexture', w, 1, 0, 0, 1, 1);
    C.SetPos(x, y);
    C.DrawTile(Texture'Engine.WhiteTexture', 1, h, 0, 0, 1, 1);
    C.SetPos(x + w - 1, y);
    C.DrawTile(Texture'Engine.WhiteTexture', 1, h, 0, 0, 1, 1);

    icon = Texture'RecordGhostIcon';
    C.DrawColor = stateColor;
    C.SetPos(iconLeft, y + (h - size)*0.5);
    C.DrawTile(icon, size, size, 0, 0, icon.USize, icon.VSize);
    if (bShowState) {
        C.Style = 1;
        stateText = Eval(bRacePersonalBest, "ON", "OFF");
        C.StrLen(stateText, textWidth, textHeight);
        C.SetPos(iconLeft + size + 6.0 + (labelWidth - textWidth)*0.5, y + (h - textHeight)*0.5);
        C.DrawTextClipped(stateText);
    }
    C.SetPos(oldX, oldY);
    C.DrawColor = oldColor;
    C.Font = oldFont;
    C.Style = oldStyle;
    return true;
}

defaultproperties
{
    bRacePersonalBest=true
    bAutoShrink=false
    bBoundToParent=true
    bScaleToParent=true
    Hint="Race your personal best ghost (on)"
    OnClick=ToggleGhost
    OnDraw=DrawGhostToggle
}
