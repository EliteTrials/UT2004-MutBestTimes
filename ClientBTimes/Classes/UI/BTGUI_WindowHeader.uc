class BTGUI_WindowHeader extends GUIHeader;

var private GUIButton CloseButton;
var() bool bDrawTitleBackground, bDrawTitleBottomBorder;

final function GUIButton CreateCloseButton(GUIMultiComponent window)
{
    bDrawTitleBackground = false;
    bDrawTitleBottomBorder = false;
    StyleName = "BTTrialHeader";
    Style = Controller.GetStyle(StyleName, FontScale);
    AddTrialWindowFrame(window);
    CloseButton = GUIButton(window.AddComponent("XInterface.GUIButton"));
    CloseButton.FontScale = FNS_Small;
    CloseButton.StyleName = "BTCloseButton";
    CloseButton.Style = Controller.GetStyle("BTCloseButton", CloseButton.FontScale);
    CloseButton.Caption = "X";
    CloseButton.SetHint("Close");
    CloseButton.bNeverFocus = false;
    CloseButton.RenderWeight = 1.0;
    CloseButton.bScaleToParent = false;
    CloseButton.bAutoShrink = false;
    CloseButton.bRepeatClick = false;
    return CloseButton;
}

private function AddTrialWindowFrame(GUIMultiComponent window)
{
    local BTGUI_SectionPanel frameBorder;
    local BTGUI_TrialFrameOverlay frameCorners;

    frameBorder = BTGUI_SectionPanel(window.AddComponent(string(class'BTGUI_SectionPanel')));
    frameBorder.WinLeft = 0.0;
    frameBorder.WinTop = 0.0;
    frameBorder.WinWidth = 1.0;
    frameBorder.WinHeight = 1.0;
    frameBorder.bBoundToParent = true;
    frameBorder.bScaleToParent = true;
    frameBorder.bAcceptsInput = false;
    frameBorder.HeaderHeight = 0.0;
    frameBorder.bDrawBody = false;
    frameBorder.bDrawBorder = true;
    frameBorder.BorderTint = class'Canvas'.static.MakeColor(40, 137, 185, 230);
    frameBorder.RenderWeight = 0.90;

    frameCorners = BTGUI_TrialFrameOverlay(window.AddComponent(string(class'BTGUI_TrialFrameOverlay')));
    frameCorners.WinLeft = 0.0;
    frameCorners.WinTop = 0.0;
    frameCorners.WinWidth = 1.0;
    frameCorners.WinHeight = 1.0;
    frameCorners.bBoundToParent = true;
    frameCorners.bScaleToParent = true;
    frameCorners.AccentTint = class'Canvas'.static.MakeColor(40, 137, 185, 255);
    frameCorners.RenderWeight = 0.95;
}

final function PositionCloseButton()
{
    local float inset, size;

    inset = FClamp(ActualHeight()*0.14, 3.0, 7.0);
    size = FMax(0.0, ActualHeight() - 2.0*inset);
    CloseButton.SetPosition(ActualLeft() + ActualWidth() - inset - size, ActualTop() + inset, size, size, true);
}

private function bool DrawWindowHeader(Canvas C)
{
    local float x, y, width, height, textWidth, inset;
    local byte oldStyle;
    local Color oldColor;

    x = ActualLeft();
    y = ActualTop();
    width = ActualWidth();
    height = ActualHeight();
    inset = 16.0;
    textWidth = FMax(0.0, width - height - 2.0*inset);
    oldStyle = C.Style;
    oldColor = C.DrawColor;

    C.Style = 1;
    if (bDrawTitleBackground) {
        C.DrawColor = #0x102C46FF;
        C.SetPos(x, y);
        C.DrawTile(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);
    }
    if (bDrawTitleBottomBorder) {
        C.DrawColor = #0x32627DFF;
        C.SetPos(x, y + height - 1.0);
        C.DrawTile(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);
    }
    Style.DrawText(C, MSAT_Blurry, x + inset, y, textWidth, height, TXTA_Left, Caption, FontScale);

    C.Style = oldStyle;
    C.DrawColor = oldColor;
    return true;
}

#include classes/BTColorHashUtil.uci

defaultproperties
{
    bDrawTitleBackground=false
    bDrawTitleBottomBorder=false
    bNeverFocus=true
    StyleName="BTTrialHeader"
    OnDraw=DrawWindowHeader
}
