// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_ControlMetrics extends Object;

const ControlMinHeight = 44;

// GUI coordinates are relative to the owning panel. Convert the pixel minimum
// back to that coordinate system before refreshing the component's bounds.
static final function bool EnsureMinHeight(GUIComponent control)
{
    local float height;

    height = control.ActualHeight();
    if (height <= 0 || height >= ControlMinHeight) {
        return false;
    }
    control.SetPosition(control.ActualLeft(), control.ActualTop() + (height - ControlMinHeight)*0.5,
        control.ActualWidth(), ControlMinHeight, true);
    return true;
}
