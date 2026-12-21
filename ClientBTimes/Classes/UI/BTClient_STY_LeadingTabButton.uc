// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTClient_STY_LeadingTabButton extends BTClient_STY_TabButton;

function bool DrawTabButton(Canvas C, eMenuState MenuState, float left, float top, float width, float height)
{
    local float inset;

    // The leading spaces in the first caption reserve room for the group inset.
    inset = FMin(width * 0.18, height * 0.35);
    return super.DrawTabButton(C, MenuState, left + inset, top, width - inset, height);
}

defaultproperties
{
    KeyName="BTLeadingTabButton"
    OnDraw=DrawTabButton
}
