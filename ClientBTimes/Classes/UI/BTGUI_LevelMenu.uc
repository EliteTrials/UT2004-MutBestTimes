// Copyright 2018-2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_LevelMenu extends BTGUI_ScoreboardBase;

var private automated BTGUI_LevelSelectionPanel LevelsPanel;

function bool InternalOnPreDraw(Canvas C)
{
    local float inset, width, height, top;

    width = ActualWidth();
    height = ActualHeight();
    inset = FClamp(width*0.012, 8.0, 16.0);
    top = FMax(t_WindowTitle.ActualHeight(), t_WindowTitle.WinHeight*height) + inset;
    if (width > 2.0*inset && height > top + inset) {
        LevelsPanel.SetPosition(ActualLeft() + inset, ActualTop() + top, width - 2.0*inset, height - top - inset, true);
    }

    return super.InternalOnPreDraw(C);
}

defaultproperties
{
    WindowName="Level Selection"
    bPersistent=false
    bAllowedAsLast=true
    bCaptureInput=true

	WinLeft=0.05
	WinTop=0.1
	WinWidth=0.9
	WinHeight=0.8
    FadeTime=1.0
    MinPageHeight=0.4
    MinPageWidth=0.8

    bMoveAllowed=false
    bResizeWidthAllowed=false
    bResizeHeightAllowed=false

    Begin Object Class=BTGUI_LevelSelectionPanel Name=oLevelsPanel
        WinLeft=0
        WinTop=0.044
        WinWidth=1
        WinHeight=0.956
        bBoundToParent=true
        bScaleToParent=true
    End Object
    LevelsPanel=oLevelsPanel
}
