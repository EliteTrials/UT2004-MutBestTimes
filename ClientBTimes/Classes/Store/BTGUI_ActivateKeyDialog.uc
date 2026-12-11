//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_ActivateKeyDialog extends BTGUI_ScoreboardBase;

var automated GUILabel l_Instructions;
var automated GUIEditBox eb_Key;
var automated GUIButton b_Activate, b_Cancel;

function Opened( GUIComponent sender )
{
    SetCompactPosition();
}

function SetCompactPosition()
{
    SetPosition( 0.36, 0.39, 0.28, 0.22, true );
}

function bool InternalOnClick( GUIComponent sender )
{
    local string keyText;

    if( sender == b_Activate )
    {
        keyText = Repl( eb_Key.GetText(), " ", "" );
        if( keyText == "" )
        {
            l_Instructions.Caption = "Enter a valid key to redeem.";
            l_Instructions.TextColor.R = 255;
            l_Instructions.TextColor.G = 96;
            l_Instructions.TextColor.B = 96;
            l_Instructions.TextColor.A = 255;
            return false;
        }

        PlayerOwner().ConsoleCommand( "ActivateKey" @ keyText );
        Controller.CloseMenu( true );
        return true;
    }
    else if( sender == b_Cancel )
    {
        Controller.CloseMenu( true );
        return true;
    }

    return false;
}

defaultproperties
{
    WinLeft=0.36
    WinTop=0.39
    WinWidth=0.28
    WinHeight=0.22

    WindowName="BestTimes Redeem a Key"
    bAllowedAsLast=true

    Begin Object Class=GUILabel Name=oInstructions
        Caption="Enter or paste your BestTimes key below."
        TextColor=(R=255,G=210,B=35,A=255)
        FontScale=FNS_Small
        WinLeft=0.05
        WinTop=0.12
        WinWidth=0.90
        WinHeight=0.16
    End Object
    l_Instructions=oInstructions

    Begin Object Class=GUIEditBox Name=oKey
        WinLeft=0.05
        WinTop=0.33
        WinWidth=0.90
        WinHeight=0.08
        Hint="BestTimes key"
    End Object
    eb_Key=oKey

    Begin Object Class=GUIButton Name=oActivate
        Caption="Redeem"
        WinLeft=0.50
        WinTop=0.68
        WinWidth=0.20
        WinHeight=0.16
        OnClick=InternalOnClick
    End Object
    b_Activate=oActivate

    Begin Object Class=GUIButton Name=oCancel
        Caption="Cancel"
        WinLeft=0.72
        WinTop=0.68
        WinWidth=0.20
        WinHeight=0.16
        OnClick=InternalOnClick
    End Object
    b_Cancel=oCancel
}
