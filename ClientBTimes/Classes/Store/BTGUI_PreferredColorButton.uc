//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_PreferredColorButton extends GUIButton;

function InternalOnRendered(Canvas C)
{
    local Color preferredColor;
    local float oldCurX, oldCurY, swatchSize, swatchX, swatchY;
    local float oldOrgX, oldOrgY, oldClipX, oldClipY;

    preferredColor = class'BTClient_Config'.static.FindSavedData().PreferedColor;

    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;

    swatchSize = Min(ActualHeight() - 8, 24);
    if (swatchSize < 8) {
        return;
    }

    C.SetOrigin(ActualLeft(), ActualTop());
    C.SetClip(ActualWidth(), ActualHeight());
    swatchX = ActualWidth() - swatchSize - 8;
    swatchY = (ActualHeight() - swatchSize) * 0.5;
    class'BTGUI_PreferredColorDisplay'.static.DrawSwatch(C, swatchX, swatchY, swatchSize, swatchSize, preferredColor);

    C.OrgX = oldOrgX;
    C.OrgY = oldOrgY;
    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
    C.CurX = oldCurX;
    C.CurY = oldCurY;
}

defaultproperties
{
    FontScale=FNS_Small
    OnRendered=InternalOnRendered
}
