// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_PersonalTitlePicker extends BTGUI_ComboBox
    dependson(BTClient_ClientReplication);

var private BTClient_ClientReplication Client;
var private int ListRevision;
var private int HoveredTitleOption;
var private float TitleHoverStartedAt;

event Free()
{
    Client = none;
    super.Free();
}

event InitComponent(GUIController InController, GUIComponent InOwner)
{
    super.InitComponent(InController, InOwner);
    Edit.OnDraw = DrawWornTitle;
    List.OnDrawItem = DrawTitleOption;
    List.OnPreDraw = UpdateTitleHover;
    List.OnKeyEvent = HandleListKey;
    class'BTStaticUtils'.static.ApplyCompactScrollBars(MyListBox, InController);
    MyListBox.MyScrollBar.MinGripPixels = 26;
    MyListBox.OnDraw = DrawDropdownBackdrop;
    HoveredTitleOption = -1;
    DisableMe();
}

private function bool UpdateTitleHover(Canvas C)
{
    local int hoveredItem;

    hoveredItem = -1;
    if (List.IsInClientBounds() && List.ItemsPerPage > 0) {
        hoveredItem = List.CalculateIndex(true);
    }
    if (hoveredItem != HoveredTitleOption) {
        HoveredTitleOption = hoveredItem;
        TitleHoverStartedAt = PlayerOwner().Level.TimeSeconds;
    }
    return false;
}

private function bool DrawDropdownBackdrop(Canvas C)
{
    local float oldX, oldY;
    local byte oldStyle;
    local Color oldColor;

    oldX = C.CurX;
    oldY = C.CurY;
    oldStyle = C.Style;
    oldColor = C.DrawColor;

    C.Style = 1;
    C.DrawColor = class'Canvas'.static.MakeColor(8, 25, 41, 255);
    C.SetPos(MyListBox.ActualLeft(), MyListBox.ActualTop());
    C.DrawTileClipped(Texture'Engine.WhiteTexture', MyListBox.ActualWidth(), MyListBox.ActualHeight(),
        0.0, 0.0, 1.0, 1.0);

    C.SetPos(oldX, oldY);
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    return false;
}

final function SetClient(BTClient_ClientReplication newClient)
{
    if (Client != newClient) {
        HideListBox();
        Client = newClient;
        ListRevision = -1;
    }
}

private function bool UpdatePicker(Canvas C)
{
    if (Client != none && Client.bHasPersonalTitles) {
        if (MenuState == MSAT_Disabled) {
            EnableMe();
        }
        if (MyListBox.bVisible) {
            Client.RequestPersonalTitles();
            if (ListRevision != Client.PersonalTitlesRevision) {
                UpdateOptions();
            }
        }
    } else if (MenuState != MSAT_Disabled) {
        HideListBox();
        DisableMe();
    }

    return false;
}

function bool ShowListBox(GUIComponent sender)
{
    if (Client == none || !Client.bHasPersonalTitles) {
        return false;
    }
    if (!MyListBox.bVisible) {
        Client.RequestPersonalTitles();
        if (ListRevision != Client.PersonalTitlesRevision) {
            UpdateOptions();
        } else {
            SelectWornTitle();
        }
    }
    return super.ShowListBox(sender);
}

private function UpdateOptions()
{
    local int i;

    ListRevision = Client.PersonalTitlesRevision;
    Clear();
    if (Client.bPersonalTitlesReady) {
        for (i = 0; i < Client.PersonalTitles.Length; ++i) {
            AddItem(Client.PersonalTitles[i].Title, none, string(i));
        }
        if (List.ItemCount > 1) {
            List.SortList();
        }
        List.Insert(0, "No Title", none, "-1");
    } else {
        AddItem("Loading titles...");
    }
    SelectWornTitle();
}

private function SelectWornTitle()
{
    SetIndex(Max(0, List.FindIndex(Client.Title, true)));
}

function bool InternalListClick(GUIComponent sender)
{
    if (List.InternalOnClick(sender)) {
        ChooseTitle(List.Index);
    }
    return true;
}

private function bool HandleListKey(out byte key, out byte state, float delta)
{
    if (state == 3 && EInputKey(key) == IK_Enter) {
        ChooseTitle(List.Index);
        return true;
    }
    return List.InternalOnKeyEvent(key, state, delta);
}

private function ChooseTitle(int selectedIndex)
{
    local string rowData, title;
    local int titleIndex;

    Edit.SetFocus(none);
    HideListBox();
    if (Client == none || !Client.bPersonalTitlesReady || ListRevision != Client.PersonalTitlesRevision) {
        return;
    }

    rowData = List.GetExtraAtIndex(selectedIndex);
    if (rowData == "") {
        return;
    }
    titleIndex = int(rowData);
    if (titleIndex >= 0 && titleIndex < Client.PersonalTitles.Length) {
        title = Client.PersonalTitles[titleIndex].Title;
    } else if (titleIndex != -1) {
        return;
    }
    if (title != Client.Title) {
        Client.ServerSetPersonalTitle(title);
    }
}

private function bool DrawWornTitle(Canvas C)
{
    local float x, y, w, h;
    local string title;
    local Color titleColor;
    local BTClient_ClientReplication.ETitleEffectType effectType;

    x = Edit.ActualLeft();
    y = Edit.ActualTop();
    w = Edit.ActualWidth();
    h = Edit.ActualHeight();
    Edit.Style.Draw(C, Edit.MenuState, x, y, w, h);
    titleColor = Edit.Style.FontColors[Edit.MenuState];
    title = "No titles available";
    if (Client != none) {
        if (Client.Title != "") {
            title = Client.Title;
            titleColor = Client.PersonalTitleEffectColor;
            effectType = Client.PersonalTitleEffectType;
        } else if (Client.bHasPersonalTitles) {
            title = "No Title";
        }
    }
    DrawTitle(C, Edit.Style, Edit.MenuState, Edit.FontScale, x, y, w, h, title, titleColor, effectType);
    return true;
}

private function DrawTitleOption(Canvas C, int item, float x, float y, float w, float h, bool bSelected, bool bPending)
{
    local string rowData;
    local int titleIndex;
    local GUIStyles titleStyle;
    local Color titleColor;
    local BTClient_ClientReplication.ETitleEffectType effectType;
    local bool bHovered;
    local float hoverAge, bracketStretch;

    bHovered = (item == HoveredTitleOption);
    hoverAge = PlayerOwner().Level.TimeSeconds - TitleHoverStartedAt;
    titleStyle = List.Style;
    if (bSelected) {
        titleStyle = List.SelectedStyle;
        titleStyle.Draw(C, List.MenuState, x, y, w, h);
    }
    if (bHovered) {
        class'BTStaticUtils'.static.DrawSelectionHoverFillAt(C, x, y, w, h);
    }
    titleColor = titleStyle.FontColors[List.MenuState];
    rowData = List.GetExtraAtIndex(item);
    if (Client != none && Client.bPersonalTitlesReady && rowData != "") {
        titleIndex = int(rowData);
        if (titleIndex >= 0 && titleIndex < Client.PersonalTitles.Length) {
            titleColor = Client.PersonalTitles[titleIndex].EffectColor;
            effectType = Client.PersonalTitles[titleIndex].EffectType;
        }
    }
    DrawTitle(C, titleStyle, List.MenuState, List.FontScale, x, y, w, h,
        List.GetItemAtIndex(item), titleColor, effectType);
    if (bSelected || bPending || bHovered) {
        bracketStretch = 0.0;
        if (bHovered) {
            bracketStretch = class'BTStaticUtils'.static.GetSelectionHoverStretch(hoverAge);
        }
        class'BTStaticUtils'.static.DrawSelectionBracketsAt(C, x, y, w, h, bracketStretch);
    }
}

private function DrawTitle(
    Canvas C,
    GUIStyles titleStyle,
    eMenuState state,
    eFontScale scale,
    float x,
    float y,
    float w,
    float h,
    string title,
    Color titleColor,
    BTClient_ClientReplication.ETitleEffectType effectType)
{
    local float textWidth, textHeight, time, cycle, offset, textY;
    local float oldOrgX, oldOrgY, oldClipX, oldClipY, oldCurX, oldCurY;
    local Color oldColor;
    local Font oldFont;
    local byte oldStyle;
    local bool bOldCenter;

    w -= 16.0;
    if (w <= 0.0) {
        return;
    }
    oldFont = C.Font;
    C.Font = titleStyle.Fonts[int(state) + 5*int(scale)].GetFont(C.SizeX);
    C.TextSize(title, textWidth, textHeight);
    if (Client != none) {
        time = Client.Level.TimeSeconds;
    }
    oldOrgX = C.OrgX;
    oldOrgY = C.OrgY;
    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    oldCurX = C.CurX;
    oldCurY = C.CurY;
    oldStyle = C.Style;
    oldColor = C.DrawColor;
    bOldCenter = C.bCenter;

    C.SetOrigin(x + 8.0, y);
    C.SetClip(w, h);
    C.bCenter = false;
    C.Style = 5;
    C.DrawColor = class'BTStaticUtils'.static.ApplyTitleEffectColor(titleColor, effectType, time);
    textY = (h - textHeight)*0.5;
    if (effectType == TET_Scroll && textWidth > w) {
        cycle = textWidth + 16.0;
        offset = time*28.0 - float(int(time*28.0/cycle))*cycle;
        C.SetPos(-offset, textY);
        C.DrawTextClipped(title, false);
        C.SetPos(cycle - offset, textY);
    } else {
        title = class'BTStaticUtils'.static.FitMessageText(C, title, w);
        C.SetPos(0.0, textY);
    }
    C.DrawTextClipped(title, false);

    C.SetOrigin(oldOrgX, oldOrgY);
    C.SetClip(oldClipX, oldClipY);
    C.SetPos(oldCurX, oldCurY);
    C.bCenter = bOldCenter;
    C.Style = oldStyle;
    C.DrawColor = oldColor;
    C.Font = oldFont;
}

defaultproperties
{
    bReadOnly=true
    Hint="Choose a title from your earned accolades"
    OnPreDraw=UpdatePicker
    ListRevision=-1
}
