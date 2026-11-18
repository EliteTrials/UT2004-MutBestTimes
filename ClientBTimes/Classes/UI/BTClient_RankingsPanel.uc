class BTClient_RankingsPanel extends MidGamePanel;

// var automated BTGUI_RankingsMenu w_RankingsMenu;
var automated GUIButton b_OpenRankings;

function bool InternalOnOpenRankings( GUIComponent sender )
{
    Controller.OpenMenu(string(class'BTGUI_RankingsMenu'));
    return true;
}

defaultproperties
{
    // Begin Object Class=BTGUI_RankingsMenu Name=oRankingsMenu
    //     WinWidth=1
    //     WinHeight=1
    // End Object
    // w_RankingsMenu=oRankingsMenu

    Begin Object Class=GUIButton Name=oOpenRankings
        Caption="Open Leaderboards"
        Hint="View player rankings and map records. You can also press F12."
        StyleName="BTButton"
        WinWidth=0.38
        WinHeight=0.07
        WinLeft=0.31
        WinTop=0.43
        OnClick=InternalOnOpenRankings
    End Object
    b_OpenRankings=oOpenRankings
}
