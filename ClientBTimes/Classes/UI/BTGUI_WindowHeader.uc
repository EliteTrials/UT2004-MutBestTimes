class BTGUI_WindowHeader extends GUIHeader;

var private GUIButton CloseButton;

final function GUIButton CreateCloseButton(GUIMultiComponent window)
{
    CloseButton = GUIButton(window.AddComponent("XInterface.GUIButton"));
    CloseButton.FontScale = FNS_Small;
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
    inset = FClamp(height*0.28, 8.0, 14.0);
    textWidth = FMax(0.0, width - height - 2.0*inset);
    oldStyle = C.Style;
    oldColor = C.DrawColor;

    C.Style = 1;
    C.DrawColor = #0x102C46FF;
    C.SetPos(x, y);
    C.DrawTile(Texture'Engine.WhiteTexture', width, height, 0, 0, 1, 1);
    C.DrawColor = #0x32627DFF;
    C.SetPos(x, y + height - 1.0);
    C.DrawTile(Texture'Engine.WhiteTexture', width, 1, 0, 0, 1, 1);
    Style.DrawText(C, MSAT_Blurry, x + inset, y, textWidth, height, TXTA_Left, Caption, FontScale);

    C.Style = oldStyle;
    C.DrawColor = oldColor;
    return true;
}

#include classes/BTColorHashUtil.uci

defaultproperties
{
    bNeverFocus=true
    StyleName="BTHeader"
    OnDraw=DrawWindowHeader
}
