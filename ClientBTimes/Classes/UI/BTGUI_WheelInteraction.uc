// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
// Global input runs before the native GUI controller consumes wheel events.
class BTGUI_WheelInteraction extends Interaction;

var private GUIController Controller;
var private EInputKey HandledWheel;

static final function Install(InteractionMaster master, GUIController inController)
{
    local BTGUI_WheelInteraction wheel;
    local int i;

    for (i = 0; i < master.GlobalInteractions.Length; ++i) {
        wheel = BTGUI_WheelInteraction(master.GlobalInteractions[i]);
        if (wheel != none) {
            break;
        }
    }
    if (wheel == none) {
        wheel = BTGUI_WheelInteraction(master.AddInteraction(string(class'BTGUI_WheelInteraction')));
    }
    if (wheel != none) {
        wheel.Controller = inController;
        wheel.bActive = true;
    }
}

event NotifyLevelChange()
{
    HandledWheel = IK_None;
    Controller = none;
    bActive = false;
}

// Docked panels and dropdowns extend beyond their owners. Hit-test only
// the scroll views themselves, in reverse drawing order.
private function GUIComponent FindScrollTarget(GUIMultiComponent parent)
{
    local GUIComponent component, target;
    local GUIListBoxBase box;
    local GUITabControl tabs;
    local int i;

    tabs = GUITabControl(parent);
    for (i = parent.Controls.Length - 1; i >= 0; --i) {
        component = parent.Controls[i];
        if (component == none || !component.bVisible || component.MenuState == MSAT_Disabled) {
            continue;
        }
        if (tabs != none && GUITabPanel(component) != none
            && (tabs.ActiveTab == none || tabs.ActiveTab.MyPanel != component)) {
            continue;
        }

        box = GUIListBoxBase(component);
        if (box != none && box.MyList != none && box.IsInBounds()) {
            return box.MyList;
        }
        if ((GUIListBase(component) != none || GUIScrollBarBase(component) != none)
            && component.IsInBounds()) {
            return component;
        }
        if (GUIMultiComponent(component) != none) {
            target = FindScrollTarget(GUIMultiComponent(component));
            if (target != none) {
                return target;
            }
        }
    }
    return none;
}

function bool KeyEvent(out EInputKey key, out EInputAction action, float delta)
{
    local GUIComponent component;
    local GUIListBase list;
    local GUIScrollBarBase scrollBar;
    local GUIComboBox combo;

    if ((key != IK_MouseWheelUp && key != IK_MouseWheelDown)
        || (action != IST_Press && action != IST_Release)) {
        return false;
    }

    // Consume the matching release even if scrolling moved the view.
    if (action == IST_Release && HandledWheel == key) {
        HandledWheel = IK_None;
        return true;
    }
    HandledWheel = IK_None;
    if (Controller == none || !Controller.bActive || Controller.ActivePage == none
        || Controller.ContextMenu != none) {
        return false;
    }

    // The open combo owns focus and draws above sibling lists.
    for (component = Controller.FocusedControl; component != none && component != Controller.ActivePage; component = component.MenuOwner) {
        combo = GUIComboBox(component);
        if (combo != none && combo.MyListBox.bVisible && combo.MyListBox.IsInBounds()) {
            list = combo.List;
            break;
        }
    }
    if (list == none) {
        component = FindScrollTarget(Controller.ActivePage);
        list = GUIListBase(component);
        scrollBar = GUIScrollBarBase(component);
    }
    if (list == none && scrollBar == none) {
        return false;
    }

    if (action == IST_Press) {
        HandledWheel = key;
    }
    if (list != none) {
        if (key == IK_MouseWheelUp) {
            list.WheelUp();
        } else {
            list.WheelDown();
        }
    } else if (key == IK_MouseWheelUp) {
        scrollBar.WheelUp();
    } else {
        scrollBar.WheelDown();
    }
    return true;
}
