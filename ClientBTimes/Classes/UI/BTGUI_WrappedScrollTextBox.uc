//=============================================================================
// Copyright 2011-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_WrappedScrollTextBox extends GUIScrollTextBox;

var private string SourceText, SourceSeparator;
var private float WrappedWidth;
var private int WrappedResolution, WrappedFontScale;
var private bool bWrapPending;

function InitComponent(GUIController inController, GUIComponent inOwner)
{
    super.InitComponent(inController, inOwner);
    MyScrollText.OnPreDraw = WrapContent;
}

function SetContent(string NewContent, optional string sep)
{
    SourceText = NewContent;
    SourceSeparator = sep;
    bWrapPending = true;
    super.SetContent(NewContent, sep);
}

private function bool WrapContent(Canvas C)
{
    local string text, line, result, ch, inputSeparator;
    local float width, textWidth, textHeight;
    local int i, lastSpace;

    width = MyScrollText.ActualWidth() - 4;
    if (width <= 0 || MyScrollText.Style == none) {
        return false;
    }
    if (!bWrapPending && width == WrappedWidth && Controller.ResX == WrappedResolution &&
        MyScrollText.FontScale == WrappedFontScale) {
        return false;
    }

    inputSeparator = SourceSeparator;
    if (inputSeparator == "") {
        inputSeparator = default.Separator;
    }
    text = Repl(Repl(SourceText, Chr(13), ""), inputSeparator, Chr(10));
    lastSpace = -1;
    for (i = 0; i < Len(text); ++i) {
        ch = Mid(text, i, 1);
        if (ch == Chr(10)) {
            result $= line $ default.Separator;
            line = "";
            lastSpace = -1;
            continue;
        }

        line $= ch;
        if (ch == " ") {
            lastSpace = Len(line) - 1;
        }
        MyScrollText.Style.TextSize(C, MSAT_Blurry, line, textWidth, textHeight, MyScrollText.FontScale);
        if (textWidth <= width || Len(line) == 1) {
            continue;
        }
        if (lastSpace >= 0) {
            result $= Left(line, lastSpace) $ default.Separator;
            line = Mid(line, lastSpace + 1);
        } else {
            result $= Left(line, Len(line) - 1) $ default.Separator;
            line = ch;
        }
        lastSpace = -1;
    }
    result $= line;
    MyScrollText.SetContent(result, default.Separator);
    WrappedWidth = width;
    WrappedResolution = Controller.ResX;
    WrappedFontScale = MyScrollText.FontScale;
    bWrapPending = false;
    return false;
}
