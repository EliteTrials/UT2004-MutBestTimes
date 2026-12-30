// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_Changelog extends BTGUI_TabBase;

var private automated GUIListBox Dates;
var private automated GUIScrollTextBox Changes;
var private int DisplayedDate;

function InitComponent(GUIController controller, GUIComponent owner)
{
    local int i;

    super.InitComponent(controller, owner);
    controller.RegisterStyle(class'BTClient_STY_BriefingText', true);
    Dates.List.Style = controller.GetStyle("BTBriefingText", Dates.FontScale);
    Dates.List.SelectedStyle = controller.GetStyle("BTListSelection", Dates.FontScale);
    Dates.List.TextAlign = TXTA_Left;
    Changes.MyScrollText.Style = controller.GetStyle("BTBriefingText", Changes.FontScale);
    class'BTStaticUtils'.static.ApplyCompactScrollBar(Dates.MyScrollBar, controller);
    class'BTStaticUtils'.static.ApplyCompactScrollBars(Changes, controller);
    Changes.MyScrollText.bNoTeletype = true;
    DisplayedDate = -1;
    for (i = 0; i < class'BTChangelogData'.static.DateCount(); ++i) {
        Dates.List.Add(class'BTChangelogData'.static.DateLabel(i));
    }
    if (Dates.List.ItemCount > 0) {
        Dates.List.SetIndex(0);
        ShowDate(0);
    }
}

private function DateChanged(GUIComponent sender)
{
    ShowDate(Dates.List.Index);
}

private function ShowDate(int index)
{
    local int i;
    local string content;

    if (index < 0 || index >= class'BTChangelogData'.static.DateCount() || index == DisplayedDate) {
        return;
    }
    DisplayedDate = index;
    content = class'BTChangelogData'.static.DateLabel(index) $ "||";
    for (i = 0; i < class'BTChangelogData'.static.EntryCount(index); ++i) {
        content $= "- " $ class'BTChangelogData'.static.Entry(index, i) $ "||";
    }
    Changes.MyScrollText.SetContent(content);
    Changes.MyScrollBar.AlignThumb();
    Changes.MyScrollBar.UpdateGripPosition(0);
}

defaultproperties
{
    Begin Object Class=BTGUI_SectionPanel Name=oDateFrame
        Caption="RELEASE DATES"
        bUseGradient=false
        bBoundToParent=true
        bScaleToParent=true
        WinLeft=0.015
        WinTop=0.025
        WinWidth=0.22
        WinHeight=0.968
    End Object

    Begin Object Class=BTGUI_SectionPanel Name=oChangesFrame
        Caption="CHANGELOG"
        bUseGradient=false
        bBoundToParent=true
        bScaleToParent=true
        WinLeft=0.245
        WinTop=0.025
        WinWidth=0.74
        WinHeight=0.968
    End Object

    Begin Object Class=GUIListBox Name=oDates
        StyleName="NoBackground"
        SelectedStyleName="BTListSelection"
        bVisibleWhenEmpty=true
        bBoundToParent=true
        bScaleToParent=true
        FontScale=FNS_Small
        WinLeft=0.025
        WinTop=0.085
        WinWidth=0.20
        WinHeight=0.865
        OnChange=DateChanged
    End Object
    Dates=oDates

    Begin Object Class=GUIScrollTextBox Name=oChanges
        StyleName="NoBackground"
        bNoTeletype=true
        bBoundToParent=true
        bScaleToParent=true
        FontScale=FNS_Small
        WinLeft=0.26
        WinTop=0.095
        WinWidth=0.71
        WinHeight=0.855
    End Object
    Changes=oChanges
}
