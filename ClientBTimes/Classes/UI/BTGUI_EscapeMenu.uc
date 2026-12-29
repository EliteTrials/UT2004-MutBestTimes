class BTGUI_EscapeMenu extends Object;

// One delegate target per roster. The stock panel still owns scores, selection,
// team switching, context menus and the managed list layout.
var private GUISectionBackground Roster;
var private Color Stripe;
var private bool bDrawStripe;
var private UT2K4PlayerLoginMenu EscapeWindow;
var private GUIButton CloseControl;
var private GUIImage TabBarBackground;

private function bool AlignFrame(Canvas C)
{
    if (EscapeWindow == none || EscapeWindow.i_FrameBG == none) {
        return false;
    }
    EscapeWindow.t_WindowTitle.Caption = "";
    EscapeWindow.t_WindowTitle.bVisible = false;
    EscapeWindow.i_FrameBG.SetPosition(EscapeWindow.ActualLeft(), EscapeWindow.ActualTop(),
        EscapeWindow.ActualWidth(), EscapeWindow.ActualHeight(), true);
    return false;
}

private function bool AlignClose(Canvas C)
{
    local float width, inset, top, height;

    if (EscapeWindow == none || CloseControl == none) {
        return false;
    }
    top = EscapeWindow.c_Main.ActualTop();
    height = EscapeWindow.ActualHeight()*0.05;
    if (EscapeWindow.c_Main.TabStack.Length > 0 && EscapeWindow.c_Main.TabStack[0] != none) {
        top = EscapeWindow.c_Main.TabStack[0].ActualTop();
        height = EscapeWindow.c_Main.TabStack[0].ActualHeight();
    }
    inset = EscapeWindow.ActualWidth()*0.006;
    width = FMin(height, EscapeWindow.ActualWidth()*0.06 - 2.0*inset);
    CloseControl.SetPosition(EscapeWindow.ActualLeft() + EscapeWindow.ActualWidth() - inset - width,
        top, width, height, true);
    return true;
}

private function bool AlignTabBarBackground(Canvas C)
{
    local float left, right, top, height, inset, closeWidth, closeLeft;
    local GUITabButton firstTab, lastTab;

    if (EscapeWindow == none || EscapeWindow.c_Main == none || TabBarBackground == none ||
        EscapeWindow.c_Main.TabStack.Length == 0) {
        return false;
    }
    firstTab = EscapeWindow.c_Main.TabStack[0];
    lastTab = EscapeWindow.c_Main.TabStack[EscapeWindow.c_Main.TabStack.Length - 1];
    if (firstTab == none || lastTab == none) {
        return false;
    }

    left = firstTab.ActualLeft() - 3.0;
    right = lastTab.ActualLeft() + lastTab.ActualWidth() + 3.0;
    top = firstTab.ActualTop() - 3.0;
    height = firstTab.ActualHeight() + 6.0;
    if (CloseControl != none && CloseControl.bVisible) {
        inset = EscapeWindow.ActualWidth()*0.006;
        closeWidth = FMin(height, EscapeWindow.ActualWidth()*0.06 - 2.0*inset);
        closeLeft = EscapeWindow.ActualLeft() + EscapeWindow.ActualWidth() - inset - closeWidth;
        right = FMin(right, closeLeft);
    }
    TabBarBackground.SetPosition(left, top, FMax(0.0, right - left), height, true);
    return true;
}

private function bool DrawRoster(Canvas C)
{
    local float x, y, w, h;
    local Color savedColor;
    local byte savedStyle;

    x = Roster.ActualLeft();
    y = Roster.ActualTop();
    w = Roster.ActualWidth();
    h = Roster.ActualHeight();
    savedColor = C.DrawColor;
    savedStyle = C.Style;
    C.Style = 1;
    C.DrawColor = C.MakeColor(15, 17, 19);
    C.SetPos(x, y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', w, h, 0, 0, 1, 1);
    C.DrawColor = C.MakeColor(23, 56, 86);
    C.SetPos(x, y);
    C.DrawTileClipped(Texture'Engine.WhiteTexture', w, 30, 0, 0, 1, 1);
    if (bDrawStripe) {
        C.DrawColor = Stripe;
        C.SetPos(x, y);
        C.DrawTileClipped(Texture'Engine.WhiteTexture', 3, 30, 0, 0, 1, 1);
    }
    Roster.CaptionStyle.DrawText(C, MSAT_Blurry, x + 9, y, w - 15, 30, TXTA_Left, Roster.Caption, FNS_Small);
    C.Style = savedStyle;
    C.DrawColor = savedColor;
    return true;
}

private static function StyleRoster(GUISectionBackground section, Color tint, bool drawStripe,
    float left, float width, float top)
{
    local BTGUI_EscapeMenu skin;

    if (section == none || section.CaptionStyle == none)
        return;

    skin = new(section) class'BTGUI_EscapeMenu';
    skin.Roster = section;
    skin.Stripe = tint;
    skin.bDrawStripe = drawStripe;
    section.WinLeft = left;
    section.WinWidth = width;
    section.WinTop = top;
    section.WinHeight = 0.75 - top;
    section.LeftPadding = 0;
    section.RightPadding = 0;
    section.TopPadding = 0;
    section.BottomPadding = 0;
    section.ImageOffset[0] = 6;
    section.ImageOffset[1] = 38;
    section.ImageOffset[2] = 6;
    section.ImageOffset[3] = 8;
    section.OnDraw = skin.DrawRoster;
}

private static function StyleButton(GUIButton button, string key)
{
    if (button == none || button.Controller == none)
        return;
    button.StyleName = key;
    button.Style = button.Controller.GetStyle(key, button.FontScale);
}

static function Apply(UT2K4PlayerLoginMenu menu, UT2K4Tab_PlayerLoginControls gamePanel)
{
    local int i;
    local float mainTabWeight, mainTabTotalWeight, mainTabLeft;
    local GUIButton button;
    local BTGUI_EscapeMenu headerSkin;

    if (menu == none)
        return;
    menu.BackgroundRStyle = MSTY_None;
    menu.i_FrameBG.Image = Texture'Engine.WhiteTexture';
    menu.i_FrameBG.ImageColor = class'Canvas'.static.MakeColor(6, 24, 43, 190);
    menu.i_FrameBG.ImageRenderStyle = MSTY_Alpha;
    // Disconnect the stock title's native tab docking and hide its own close button.
    menu.t_WindowTitle.DockedTabs = none;
    menu.t_WindowTitle.bAcceptsInput = false;
    menu.t_WindowTitle.Caption = "";
    menu.t_WindowTitle.StyleName = "NoBackground";
    menu.t_WindowTitle.Style = menu.Controller.GetStyle("NoBackground", menu.t_WindowTitle.FontScale);
    menu.t_WindowTitle.bUseTextHeight = false;
    menu.t_WindowTitle.WinHeight = 0.0;
    if (menu.b_ExitButton != none) {
        menu.b_ExitButton.SetVisibility(false);
    }
    menu.t_WindowTitle.SetVisibility(false);
    headerSkin = new(menu) class'BTGUI_EscapeMenu';
    headerSkin.EscapeWindow = menu;
    menu.i_FrameBG.OnPreDraw = headerSkin.AlignFrame;
    headerSkin.TabBarBackground = GUIImage(menu.AddComponent("XInterface.GUIImage"));
    if (headerSkin.TabBarBackground != none) {
        headerSkin.TabBarBackground.Image = Texture'Engine.WhiteTexture';
        headerSkin.TabBarBackground.ImageColor = class'Canvas'.static.MakeColor(6, 20, 32, 255);
        headerSkin.TabBarBackground.ImageRenderStyle = MSTY_Normal;
        headerSkin.TabBarBackground.ImageStyle = ISTY_Stretched;
        headerSkin.TabBarBackground.bAcceptsInput = false;
        headerSkin.TabBarBackground.bBoundToParent = true;
        headerSkin.TabBarBackground.bScaleToParent = true;
        headerSkin.TabBarBackground.OnPreDraw = headerSkin.AlignTabBarBackground;
        headerSkin.TabBarBackground.RenderWeight = 0.15;
    }
    headerSkin.CloseControl = GUIButton(menu.AddComponent("XInterface.GUIButton"));
    if (headerSkin.CloseControl != none) {
        StyleButton(headerSkin.CloseControl, "BTCloseButton");
        headerSkin.CloseControl.Caption = "X";
        headerSkin.CloseControl.SetHint("Close");
        headerSkin.CloseControl.OnClick = menu.XButtonClicked;
        headerSkin.CloseControl.OnPreDraw = headerSkin.AlignClose;
        headerSkin.CloseControl.bNeverFocus = true;
        headerSkin.CloseControl.bRepeatClick = false;
        headerSkin.CloseControl.bBoundToParent = true;
        headerSkin.CloseControl.bScaleToParent = true;
        headerSkin.CloseControl.RenderWeight = 1.0;
    }
    class'BTGUI_WindowHeader'.static.AddTrialWindowFrame(menu);

    menu.c_Main.BackgroundStyleName = "";
    menu.c_Main.BackgroundStyle = none;
    menu.c_Main.BackgroundImage = none;
    menu.c_Main.WinLeft = 0.006;
    menu.c_Main.WinTop = 0.006;
    menu.c_Main.WinWidth = 0.988;
    menu.c_Main.WinHeight = 0.988;
    menu.c_Main.TabHeight = 0.050;
    menu.c_Main.RenderWeight = 0.20;
    // Reserve the right edge for the separate close button instead of letting
    // the final tab stretch underneath it.
    menu.c_Main.bFillSpace = false;
    for (i = 0; i < menu.c_Main.TabStack.Length; ++i)
        mainTabTotalWeight += Len(menu.c_Main.TabStack[i].Caption) + 7.0;
    for (i = 0; i < menu.c_Main.TabStack.Length; ++i) {
        mainTabWeight = Len(menu.c_Main.TabStack[i].Caption) + 7.0;
        menu.c_Main.TabStack[i].WinLeft = mainTabLeft;
        menu.c_Main.TabStack[i].WinWidth = 0.95 * mainTabWeight / mainTabTotalWeight;
        mainTabLeft += menu.c_Main.TabStack[i].WinWidth;
        StyleButton(menu.c_Main.TabStack[i], "BTEscapeTabButton");
        if (menu.c_Main.TabStack[i].MyPanel != none) {
            menu.c_Main.TabStack[i].MyPanel.WinLeft = 0.0;
            menu.c_Main.TabStack[i].MyPanel.WinWidth = 1.0;
            menu.c_Main.TabStack[i].MyPanel.bFillHeight = true;
        }
    }

    if (gamePanel == none)
        return;
    StyleRoster(gamePanel.sb_Red, class'Canvas'.static.MakeColor(255, 110, 110), true,
        0.0, 0.496, 0.083);
    StyleRoster(gamePanel.sb_Blue, class'Canvas'.static.MakeColor(88, 175, 255), true,
        0.504, 0.496, 0.083);
    StyleRoster(gamePanel.sb_FFA, class'Canvas'.static.MakeColor(88, 213, 255), false,
        0.0, 1.0, 0.01);
    if (gamePanel.i_JoinRed != none)
        gamePanel.i_JoinRed.ImageColor.A = 18;
    if (gamePanel.i_JoinBlue != none)
        gamePanel.i_JoinBlue.ImageColor.A = 18;
    for (i = 0; i < gamePanel.Controls.Length; ++i) {
        button = GUIButton(gamePanel.Controls[i]);
        if (button != none)
            StyleButton(button, Eval(button == gamePanel.b_Spec, "BTPrimaryButton", "BTButton"));
    }
    StyleButton(gamePanel.b_MapVote, "BTButton");
}
