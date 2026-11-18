//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_ColorSlider extends GUISlider;

function bool InternalCapturedMouseMove(float deltaX, float deltaY)
{
    local bool bHandled;

    bHandled = super.InternalCapturedMouseMove(deltaX, deltaY);
    OnChange(self);

    return bHandled;
}

function bool InternalOnKeyEvent(out byte Key, out byte State, float delta)
{
    if (bReadOnly || State != 1) {
        return false;
    }

    switch (Key) {
        case 0x25:
            SetValue(Value - 1);
            break;

        case 0x27:
            SetValue(Value + 1);
            break;

        case 0x24:
            SetValue(MinValue);
            break;

        case 0x23:
            SetValue(MaxValue);
            break;

        default:
            return super.InternalOnKeyEvent(Key, State, delta);
    }

    OnChange(self);

    return true;
}

defaultproperties
{
    MinValue=0
    MaxValue=255
    bIntSlider=true
    bShowCaption=false
    MarkerWidth=26
    OnCapturedMouseMove=InternalCapturedMouseMove
    OnKeyEvent=InternalOnKeyEvent
}
