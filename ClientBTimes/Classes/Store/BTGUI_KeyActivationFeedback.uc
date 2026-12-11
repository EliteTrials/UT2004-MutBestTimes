//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_KeyActivationFeedback extends BTGUI_ScoreboardBase;

var automated GUIScrollTextBox eb_Message;
var automated GUIButton b_Ok;

function SetMessage( string message )
{
    eb_Message.MyScrollText.SetContent( message );
    eb_Message.MyScrollBar.AlignThumb();
    eb_Message.MyScrollBar.UpdateGripPosition( 0 );
}

function bool InternalOnClick( GUIComponent sender )
{
    if( sender == b_Ok )
    {
        Controller.CloseMenu( true );
        return true;
    }

    return false;
}

defaultproperties
{
    WinLeft=0.34
    WinTop=0.38
    WinWidth=0.32
    WinHeight=0.24

    WindowName="BestTimes Key Activation"
    bAllowedAsLast=true

    Begin Object Class=GUIScrollTextBox Name=oMessage
        WinLeft=0.05
        WinTop=0.16
        WinWidth=0.90
        WinHeight=0.52
        bNoTeletype=true
        bVisibleWhenEmpty=true
        bNeverFocus=true
        StyleName="NoBackground"
    End Object
    eb_Message=oMessage

    Begin Object Class=GUIButton Name=oOk
        Caption="OK"
        WinLeft=0.40
        WinTop=0.76
        WinWidth=0.20
        WinHeight=0.16
        OnClick=InternalOnClick
    End Object
    b_Ok=oOk
}
