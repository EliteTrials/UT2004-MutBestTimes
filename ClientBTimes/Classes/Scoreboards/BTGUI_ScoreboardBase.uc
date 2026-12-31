class BTGUI_ScoreboardBase extends FloatingWindow;

function SetDefaultPosition()
{
    if (bPositioned) {
        class'BTGUI_WindowLayout'.static.Restore(self);
    }
    super.SetDefaultPosition();
}

function SaveCurrentPosition()
{
    class'BTGUI_WindowLayout'.static.Save(self);
}

// Removed i_FrameBG access
function InitComponent( GUIController MyController, GUIComponent MyOwner )
{
	super(PopupPageBase).InitComponent( MyController, MyOwner );
	t_WindowTitle.SetCaption(WindowName);
	if ( bMoveAllowed )
	{
		t_WindowTitle.bAcceptsInput = true;
		t_WindowTitle.MouseCursorIndex = HeaderMouseCursorIndex;
	}
	AddSystemMenu();
}

// Removed i_FrameBG access
function bool AlignFrame(Canvas C)
{
	return bInit;
}

function AddSystemMenu()
{
    b_ExitButton = BTGUI_WindowHeader(t_WindowTitle).CreateCloseButton(self);
    b_ExitButton.OnClick = XButtonClicked;
    b_ExitButton.OnPreDraw = SystemMenuPreDraw;
}

function bool SystemMenuPreDraw(canvas Canvas)
{
    BackgroundColor = class'BTClient_Config'.static.FindSavedData().CTable;
    BTGUI_WindowHeader(t_WindowTitle).PositionCloseButton();
	return true;
}

defaultproperties
{
    bDrawFocusedLast=false
	i_FrameBG=none
	Background=Texture'BTScoreBoardBG'
	BackgroundRStyle=MSTY_Normal

    Begin Object Class=BTGUI_WindowHeader Name=TitleBar
        WinLeft=0.0
        WinWidth=1.0
        WinTop=0.0
        WinHeight=0.038
        RenderWeight=0.1
        FontScale=FNS_Large
        Justification=TXTA_Left
        TextIndent=4
        bUseTextHeight=false
        bAcceptsInput=True
        bBoundToParent=true
        bScaleToParent=true
        OnMousePressed=FloatingMousePressed
        OnMouseRelease=FloatingMouseRelease
        ScalingType=SCALE_X
        StyleName="BTTrialHeader"
    End Object
    t_WindowTitle=TitleBar
}
