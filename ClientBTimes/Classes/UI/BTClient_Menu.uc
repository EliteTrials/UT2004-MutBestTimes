//==============================================================================
// Copyright (C) 2005-2026 Eliot van Uytfanghe. All Rights Reserved.
//==============================================================================
class BTClient_Menu extends MidGamePanel
    dependson(BTGUI_CompetitorTabButton)
    config(ClientBTimes);

var automated GUITabControl c_Tabs;

struct sBTTab
{
    var() string Caption;
    var() class<BTGUI_TabBase> TabClass;
    var() string Hint;
    var() GUIStyles Style;
};

var protected array<sBTTab> BTTabs;
var private array<BTGUI_CompetitorTabButton> CompetitorTabButtons;

event Free()
{
    local int i;

    for( i = 0; i < BTTabs.Length; ++ i )
    {
        BTTabs[i].Style = none;
    }
    super.Free();
}

function InternalOnChange(GUIComponent sender)
{
    UpdateCompetitorTabSelection();
}

private function ApplyCompetitorButtonStyle(GUIComponent component, GUIButton tabButton)
{
    local GUIMultiComponent multiComponent;
    local GUICheckBoxButton checkBox;
    local GUIEditBox editBox;
    local GUIButton button;
    local GUISpinnerButton spinner;
    local GUIGripButtonBase gripButton;
    local GUIScrollBarBase scrollBar;
    local GUIScrollButtonBase scrollButton;
    local int i;

    if (component == none) {
        return;
    }

    editBox = GUIEditBox(component);
    if (editBox != none) {
        editBox.StyleName = "BTEditBox";
        editBox.Style = Controller.GetStyle(editBox.StyleName, editBox.FontScale);
        editBox.BorderOffsets[0] = 8;
        editBox.BorderOffsets[1] = 3;
        editBox.BorderOffsets[2] = 6;
        editBox.BorderOffsets[3] = 3;
    }

    checkBox = GUICheckBoxButton(component);
    if (checkBox != none) {
        checkBox.StyleName = "BTCheckBox";
        checkBox.Style = Controller.GetStyle(checkBox.StyleName, checkBox.FontScale);
    }

    scrollButton = GUIScrollButtonBase(component);
    gripButton = GUIGripButtonBase(component);
    scrollBar = GUIScrollBarBase(component);
    if (scrollBar != none) {
        class'BTStaticUtils'.static.ApplyCompactScrollBar(scrollBar, Controller);
    }

    spinner = GUISpinnerButton(component);
    if (spinner != none) {
        spinner.StyleName = "BTSpinner";
        spinner.Style = Controller.GetStyle(spinner.StyleName, spinner.FontScale);
    }

    button = GUIButton(component);
    if (button != none && button != tabButton && editBox == none && checkBox == none
        && scrollButton == none && gripButton == none && spinner == none) {
        if (button.StyleName != "BTPrimaryButton" && button.StyleName != "BTSecondaryButton") {
            button.StyleName = "BTButton";
        }
        button.Style = Controller.GetStyle(button.StyleName, button.FontScale);
    }

    multiComponent = GUIMultiComponent(component);
    if (multiComponent != none) {
        for (i = 0; i < multiComponent.Controls.Length; ++i) {
            ApplyCompetitorButtonStyle(multiComponent.Controls[i], tabButton);
        }
    }
}

function PostInitPanel()
{
    local int i;
    local BTGUI_TabBase tab;
    local BTGUI_CompetitorTabButton tabButton;

    for( i = 0; i < BTTabs.Length; ++ i )
    {
        tab = BTGUI_TabBase(c_Tabs.AddTab(
            BTTabs[i].Caption,
            string(BTTabs[i].TabClass),,
            BTTabs[i].Hint,
            i == 0
        ));
        if (tab == none) {
            continue;
        }

        tab.PostInitPanel();

        ApplyCompetitorButtonStyle(tab, tab.MyButton);
        tab.MyButton.StyleName = "BTTabButton";
        tab.MyButton.Style = Controller.GetStyle("BTTabButton", tab.MyButton.FontScale);
        tab.MyButton.Caption = "";
        tab.MyButton.SetVisibility(false);

        tabButton = BTGUI_CompetitorTabButton(AddComponent(string(class'BTGUI_CompetitorTabButton'), true));
        if (tabButton != none) {
            tabButton.Tag = c_Tabs.TabStack.Length - 1;
            tabButton.Caption = "";
            tabButton.Hint = BTTabs[i].Hint;
            tabButton.Icon = GetCompetitorTabIcon(i);
            tabButton.StyleName = "BTTabButton";
            tabButton.Style = Controller.GetStyle("BTTabButton", tabButton.FontScale);
            tabButton.OnClick = InternalOnCompetitorTabClicked;
            tabButton.WinLeft = 0.004;
            tabButton.WinTop = 0.018 + i * 0.068;
            tabButton.WinWidth = 0.038;
            tabButton.WinHeight = 0.060;
            tabButton.bBoundToParent = true;
            tabButton.bScaleToParent = true;
            CompetitorTabButtons[CompetitorTabButtons.Length] = tabButton;
        }
    }

    UpdateCompetitorTabSelection();
}

private function bool InternalOnCompetitorTabClicked(GUIComponent sender)
{
    local BTGUI_CompetitorTabButton tabButton;
    local bool bActivated;

    tabButton = BTGUI_CompetitorTabButton(sender);
    if (tabButton == none || tabButton.Tag < 0 || tabButton.Tag >= c_Tabs.TabStack.Length) {
        return true;
    }

    bActivated = c_Tabs.ActivateTab(c_Tabs.TabStack[tabButton.Tag], true);
    UpdateCompetitorTabSelection();
    return bActivated;
}

private function UpdateCompetitorTabSelection()
{
    local int i;

    for (i = 0; i < CompetitorTabButtons.Length; ++i) {
        if (CompetitorTabButtons[i].Tag >= 0 && CompetitorTabButtons[i].Tag < c_Tabs.TabStack.Length) {
            CompetitorTabButtons[i].bSelected = c_Tabs.TabStack[CompetitorTabButtons[i].Tag] == c_Tabs.ActiveTab;
        }
    }
}

private function Texture GetCompetitorTabIcon(int index)
{
    switch (index) {
        case 0:
            return class'BTClient_Resources'.default.CompetitorDossierIcon;
        case 1:
            return class'BTClient_Resources'.default.CompetitorLockerIcon;
        case 2:
            return class'BTClient_Resources'.default.CompetitorAccoladesIcon;
        case 3:
            return class'BTClient_Resources'.default.CompetitorTrophyIcon;
        case 4:
            return class'BTClient_Resources'.default.MedalChallengesIcon;
        case 5:
            return class'BTClient_Resources'.default.CompetitorSettingsIcon;
    }

    return none;
}

defaultproperties
{
    WinWidth=0.700000
    WinHeight=1.000000
    WinLeft=0.000000
    WinTop=0.100000

    BTTabs(0)=(Caption="Dossier",TabClass=class'BTGUI_CompetitorHero',Hint="View your competitor dossier and BestTimes statistics")
    BTTabs(1)=(Caption="Locker",TabClass=class'BTGUI_PlayerInventory',Hint="Browse equipment slots and equip owned items")
    BTTabs(2)=(Caption="Accolades",TabClass=class'BTGUI_Achievements',Hint="View your earned Tournament accolades")
    BTTabs(3)=(Caption="Trophies",TabClass=class'BTGUI_Trophies',Hint="View and claim your trophies!")
    BTTabs(4)=(Caption="Medal Challenges",TabClass=class'BTGUI_MedalTarget',Hint="Find your closest medal targets")
    BTTabs(5)=(Caption="Settings",TabClass=class'BTGUI_Settings',Hint="View and edit your BestTimes settings!")

    Begin Object class=GUITabControl name=oPageTabs
        WinWidth=0.950
        WinLeft=0.05
        WinTop=0.0
        WinHeight=1.0
        TabHeight=0.0
        bFillBackground=false
        bFillSpace=false
        bAcceptsInput=true
        bDockPanels=true
        OnChange=InternalOnChange
        BackgroundStyleName=""
    End Object
    c_Tabs=oPageTabs
}
