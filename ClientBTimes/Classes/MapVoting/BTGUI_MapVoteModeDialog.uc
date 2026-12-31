class BTGUI_MapVoteModeDialog extends BTGUI_ScoreboardBase;

var private automated BTGUI_SectionPanel WindowBackground, ModeFrame;
var private automated GUILabel MapLabel;
var private automated BTGUI_ComboBox ModeSelect;
var private automated GUIButton VoteButton, CancelButton;
var private BTClient_VRI VoteRI;
var private int MapIndex;
var private string MapName;

event Free()
{
    VoteRI = none;
    super.Free();
}

function Opened(GUIComponent sender)
{
    super.Opened(sender);
    SetDefaultPosition();
}

function SetDefaultPosition()
{
    local float width, height;

    width = FMin(600.0, Controller.ResX - 24.0);
    height = FMin(276.0, Controller.ResY - 24.0);
    SetPosition((Controller.ResX - width)*0.5, (Controller.ResY - height)*0.5, width, height, true);
    bInit = false;
}

final function Setup(BTClient_VRI source, int voteIndex, out array<int> modes)
{
    local int i, j, modeIndex, preferred;
    local string label;

    VoteRI = source;
    MapIndex = voteIndex;
    MapName = source.GetMapNameString(voteIndex);
    MapLabel.Caption = MapName;
    ModeSelect.List.Clear();
    for (i = 0; i < modes.Length; ++i) {
        modeIndex = modes[i];
        label = source.GameConfig[modeIndex].GameName;
        for (j = 0; j < modes.Length; ++j) {
            if (i != j && label ~= source.GameConfig[modes[j]].GameName) {
                label = label @ "(#" $ (modeIndex + 1) $ ")";
                break;
            }
        }
        ModeSelect.AddItem(label, none, string(modeIndex));
        if (modeIndex == source.CurrentGameConfig) {
            preferred = i;
        }
    }
    ModeSelect.SetIndex(preferred);
}

private function bool ConfirmVote(GUIComponent sender)
{
    local int modeIndex;

    if (VoteRI == none || ModeSelect.GetIndex() < 0 || ModeSelect.GetExtra() == "") {
        return false;
    }
    if (VoteRI.GetMapNameString(MapIndex) != MapName) {
        PlayerOwner().ClientMessage("The map list changed. Choose a map and vote again.");
        Controller.CloseMenu(true);
        return true;
    }

    modeIndex = int(ModeSelect.GetExtra());
    VoteRI.SendNamedMapVote(MapIndex, modeIndex);
    Controller.CloseMenu(false);
    return true;
}

private function bool CancelVote(GUIComponent sender)
{
    Controller.CloseMenu(true);
    return true;
}

defaultproperties
{
    WindowName="BestTimes Choose Game Mode"
    WinLeft=0.30
    WinTop=0.35
    WinWidth=600
    WinHeight=276
    bAllowedAsLast=true
    bResizeWidthAllowed=false
    bResizeHeightAllowed=false
    bMoveAllowed=false
    bDrawFocusedLast=true

    Begin Object Class=BTGUI_SectionPanel Name=oWindowBackground
        HeaderHeight=0
        bUseGradient=true
        bDrawBorder=false
        BodyTint=(R=6,G=24,B=43,A=255)
        GradientTint=(R=14,G=43,B=64,A=255)
        WinLeft=0.0
        WinTop=0.0
        WinWidth=1.0
        WinHeight=1.0
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.05
    End Object
    WindowBackground=oWindowBackground

    Begin Object Class=BTGUI_SectionPanel Name=oModeFrame
        Caption="GAME MODE"
        HeaderHeight=26
        bUseGradient=false
        bDrawBody=true
        WinLeft=0.01
        WinTop=0.17
        WinWidth=0.98
        WinHeight=0.68
        RenderWeight=0.10
    End Object
    ModeFrame=oModeFrame

    Begin Object Class=GUILabel Name=oMapLabel
        WinLeft=0.021667
        WinTop=0.31
        WinWidth=0.956666
        WinHeight=0.10
        TextColor=(R=238,G=244,B=250,A=255)
        TextFont="UT2SmallFont"
        FontScale=FNS_Small
    End Object
    MapLabel=oMapLabel

    Begin Object Class=BTGUI_ComboBox Name=oModeSelect
        WinLeft=0.021667
        WinTop=0.48
        WinWidth=0.956666
        WinHeight=0.14
        TabOrder=0
        FontScale=FNS_Small
        bReadOnly=true
    End Object
    ModeSelect=oModeSelect

    Begin Object Class=GUIButton Name=oVoteButton
        Caption="Vote"
        FontScale=FNS_Small
        WinLeft=0.58
        WinTop=0.87
        WinWidth=0.20
        WinHeight=0.11
        TabOrder=1
        StyleName="BTButton"
        OnClick=ConfirmVote
    End Object
    VoteButton=oVoteButton

    Begin Object Class=GUIButton Name=oCancelButton
        Caption="Cancel"
        FontScale=FNS_Small
        WinLeft=0.79
        WinTop=0.87
        WinWidth=0.20
        WinHeight=0.11
        TabOrder=2
        StyleName="BTButton"
        OnClick=CancelVote
    End Object
    CancelButton=oCancelButton
}
