// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_WindowLayout extends Object
    config(ClientBTimes)
    perobjectconfig;

var private config float WindowLeft, WindowTop, WindowWidth, WindowHeight;

private static final function BTGUI_WindowLayout FindLayout(FloatingWindow window)
{
    local string layoutName;
    local BTGUI_WindowLayout layout;

    // Class.Name excludes the release-specific package prefix.
    layoutName = "BTLayout_" $ window.Class.Name;
    layout = BTGUI_WindowLayout(FindObject("Package." $ layoutName, default.Class));
    if (layout == none) {
        layout = new(none, layoutName) default.Class;
    }
    return layout;
}

static final function Restore(FloatingWindow window)
{
    local BTGUI_WindowLayout layout;

    if (!window.bMoveAllowed && !window.bResizeWidthAllowed && !window.bResizeHeightAllowed) {
        return;
    }

    layout = FindLayout(window);
    if (layout.WindowWidth <= 0 || layout.WindowHeight <= 0) {
        // Seed the shared layout from this release's existing GUI settings.
        layout.Store(window);
        return;
    }

    window.DefaultLeft = layout.WindowLeft;
    window.DefaultTop = layout.WindowTop;
    window.DefaultWidth = layout.WindowWidth;
    window.DefaultHeight = layout.WindowHeight;
}

static final function Save(FloatingWindow window)
{
    window.DefaultLeft = window.WinLeft;
    window.DefaultTop = window.WinTop;
    window.DefaultWidth = window.WinWidth;
    window.DefaultHeight = window.WinHeight;
    FindLayout(window).Store(window);
}

private final function Store(FloatingWindow window)
{
    WindowLeft = window.DefaultLeft;
    WindowTop = window.DefaultTop;
    WindowWidth = window.DefaultWidth;
    WindowHeight = window.DefaultHeight;
    SaveConfig();
}
