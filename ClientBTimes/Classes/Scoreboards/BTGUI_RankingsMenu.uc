// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_RankingsMenu extends BTGUI_ScoreboardBase;

var automated BTClient_RankingsPanel RankingsPanel;

event bool NotifyLevelChange()
{
    bPersistent = false;
    return super.NotifyLevelChange();
}

function ShowMapRecords(string mapName)
{
    RankingsPanel.ShowMapRecords(mapName);
}

final static function BTGUI_RankingsMenu GetMenu(PlayerController localPC)
{
    local GUIController myController;

    if (localPC == none || localPC.Player == none) {
        return none;
    }
    myController = GUIController(localPC.Player.GUIController);
    if (myController == none) {
        return none;
    }

    return BTGUI_RankingsMenu(myController.FindPersistentMenuByClass(default.Class));
}

defaultproperties
{
	WindowName="BestTimes Leaderboards"
	bPersistent=true
	bAllowedAsLast=true

	WinLeft=0.05
	WinTop=0.1
	WinWidth=0.9
	WinHeight=0.8
    FadeTime=1.0
    MinPageHeight=0.4
    MinPageWidth=0.8

    Begin Object Class=BTClient_RankingsPanel Name=oRankingsPanel
        WinLeft=0.01
        WinTop=0.05
        WinWidth=0.98
        WinHeight=0.99
        bBoundToParent=true
        bScaleToParent=true
    End Object
    RankingsPanel=oRankingsPanel
}
