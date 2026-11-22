// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_RecordQueryDataPanel extends BTGUI_QueryDataPanel;

var automated GUIButton ViewMapButton, ViewPlayerButton, ViewGhostButton, WatchGhostButton;

var private string PlayerId, MapId;

function bool InternalOnPreDrawLayout(Canvas C)
{
    local float x, y, width, height, buttonHeight, profileWidth, rowsHeight;
    local int actionRows;
    local bool bStackProfiles;

    x = ActualLeft();
    y = ActualTop();
    width = ActualWidth();
    height = ActualHeight();
    if (width < 80 || height < 40) {
        return false;
    }

    bStackProfiles = width < 260;
    actionRows = 2 + 2*int(bStackProfiles);
    buttonHeight = FMin(FClamp(C.SizeY * 0.036, 24, 38), (height - actionRows * 6) / (actionRows + 1));
    rowsHeight = LayoutRows(C, height - actionRows * (buttonHeight + 6));
    y += rowsHeight + 6;

    if (bStackProfiles) {
        ViewMapButton.SetPosition(x, y, width, buttonHeight, true);
        y += buttonHeight + 6;
        ViewPlayerButton.SetPosition(x, y, width, buttonHeight, true);
        y += buttonHeight + 6;
        ViewGhostButton.SetPosition(x, y, width, buttonHeight, true);
        WatchGhostButton.SetPosition(x, y + buttonHeight + 6, width, buttonHeight, true);
    } else {
        profileWidth = (width - 6) * 0.5;
        ViewMapButton.SetPosition(x, y, profileWidth, buttonHeight, true);
        ViewPlayerButton.SetPosition(x + profileWidth + 6, y, profileWidth, buttonHeight, true);
        y += buttonHeight + 6;
        ViewGhostButton.SetPosition(x, y, profileWidth, buttonHeight, true);
        WatchGhostButton.SetPosition(x + profileWidth + 6, y, profileWidth, buttonHeight, true);
    }

    return false;
}

function ApplyData( BTQueryDataReplicationInfo queryRI )
{
	local BTRecordReplicationInfo myQueryRI;

	myQueryRI = BTRecordReplicationInfo(queryRI);

    if (myQueryRI == none)
        return;

    // Completed Objectives
    DataRows[0].Value = Formatize(myQueryRI.Completed, F_Numeric);
    DataRows[1].Value = Format(myQueryRI.AverageDodgeTiming);
    DataRows[2].Value = Format(myQueryRI.BestDodgeTiming);
    DataRows[3].Value = Format(myQueryRI.WorstDodgeTiming);
    DataRows[4].Value = Eval(myQueryRI.GhostId > 0, "Yes", "No");

    if (myQueryRI.bRequesterHasRecord)
    {
        DataRows[5].Value = class'BTClient_Interaction'.static.FormatTimeCompact(myQueryRI.RequesterRecordTime);
        DataRows[6].Value = Eval(myQueryRI.bRequesterRecordUsedCheckpoint, "Yes", "No");
    }
    else
    {
        DataRows[5].Value = "N/A";
        DataRows[6].Value = "N/A";
    }

    if (myQueryRI.GhostId > 0 && myQueryRI.bIsCurrentMap) {
        ViewGhostButton.EnableMe();
        WatchGhostButton.EnableMe();
    } else {
        ViewGhostButton.DisableMe();
        WatchGhostButton.DisableMe();
    }

    PlayerId = myQueryRI.PlayerId;
    MapId = myQueryRI.MapId;
    if( PlayerId == "" || PlayerId == "0" )
    {
        ViewPlayerButton.DisableMe();
    }
}

function bool InternalOnClick( GUIComponent sender )
{
    switch( sender )
    {
        case ViewMapButton:
            OnQueryRequest("map:"$MapId);
            return true;

        case ViewPlayerButton:
            OnQueryRequest("player:"$PlayerId);
            return true;

        case ViewGhostButton:
            PlayerOwner().ConsoleCommand("mutate recordghost" @ MapId @ PlayerId);
            Controller.CloseAll(false, true);
            return true;

        case WatchGhostButton:
            PlayerOwner().ConsoleCommand("mutate watchrecordghost" @ MapId @ PlayerId);
            Controller.CloseAll(false, true);
            return true;
    }
    return false;
}

defaultproperties
{
    OnPreDraw=InternalOnPreDrawLayout

    DataRows(0)=(Caption="Objectives Completed")
    DataRows(1)=(Caption="Average Dodge")
    DataRows(2)=(Caption="Best Dodge")
    DataRows(3)=(Caption="Worst Dodge")
    DataRows(4)=(Caption="Ghost Available")
    DataRows(5)=(Caption="Your Record",Format=F_Time)
    DataRows(6)=(Caption="Checkpoint")

    begin object class=GUIButton name=oViewMapButton
        WinTop=0.80
        WinHeight=0.09
        WinWidth=0.48
        WinLeft=0.01
        FontScale=FNS_Small
        StyleName="BTButton"
        Caption="Map Profile"
        OnClick=InternalOnClick
    end object
    ViewMapButton=oViewMapButton

    begin object class=GUIButton name=oViewPlayerButton
        WinTop=0.9
        WinHeight=0.09
        WinWidth=0.48
        WinLeft=0.01
        FontScale=FNS_Small
        StyleName="BTButton"
        Caption="Player Profile"
        OnClick=InternalOnClick
    end object
    ViewPlayerButton=oViewPlayerButton

    begin object class=GUIButton name=oViewGhostButton
        WinTop=0.9
        WinHeight=0.09
        WinWidth=0.48
        WinLeft=0.51
        FontScale=FNS_Small
        StyleName="BTButton"
        Caption="Race Ghost"
        OnClick=InternalOnClick
    end object
    ViewGhostButton=oViewGhostButton

    Begin Object Class=GUIButton Name=oWatchGhostButton
        FontScale=FNS_Small
        StyleName="BTButton"
        Caption="Watch Ghost"
        OnClick=InternalOnClick
    End Object
    WatchGhostButton=oWatchGhostButton
}
