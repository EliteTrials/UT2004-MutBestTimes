// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTGUI_Account extends BTGUI_TabBase;

var automated GUIButton b_TradeCurrency;
var automated GUIEditBox eb_TradePlayer, eb_TradeAmount;

function bool InternalOnClick( GUIComponent sender )
{
    PlayerOwner().ConsoleCommand( "CloseDialog" );
    if( sender == b_TradeCurrency )
    {
        if( eb_TradePlayer.GetText() == "" )
        {
            PlayerOwner().ClientMessage( "Please specifiy a player's name!" );
            return false;
        }

        if( eb_TradeAmount.GetText() == "" )
        {
            PlayerOwner().ClientMessage( "Enter how many Liandri Credits you want to transfer." );
            return false;
        }

        if( int(eb_TradeAmount.GetText()) <= 0 )
        {
            PlayerOwner().ClientMessage( "Enter at least 1 Liandri Credit." );
            return false;
        }

        PlayerOwner().ConsoleCommand( "TradeMoney" @ eb_TradePlayer.GetText() @ int(eb_TradeAmount.GetText()) );
        return true;
    }
    return false;
}

defaultproperties
{
    Begin Object class=GUIButton name=oTradeCurrency
        Caption="Transfer Credits"
        WinTop=0.01
        WinLeft=0.0
        WinWidth=0.25
        WinHeight=0.05
        OnClick=InternalOnClick
        Hint="Send Liandri Credits to another player. A 20% fee applies."
    End Object
    b_TradeCurrency=oTradeCurrency

    Begin Object class=GUIEditBox name=oTradePlayer
        bScaleToParent=True
        bBoundToParent=True
        WinTop=0.01
        WinLeft=0.26
        WinWidth=0.25
        WinHeight=0.05
        Hint="Player Name"
    End Object
    eb_TradePlayer=oTradePlayer

    Begin Object class=GUIEditBox name=oTradeAmount
        bScaleToParent=True
        bBoundToParent=True
        WinTop=0.01
        WinLeft=0.52
        WinWidth=0.25
        WinHeight=0.05
        Hint="Amount in Liandri Credits (20% fee applies)"
    End Object
    eb_TradeAmount=oTradeAmount
}
