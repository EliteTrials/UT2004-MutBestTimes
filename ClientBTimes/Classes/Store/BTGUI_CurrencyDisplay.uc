//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_CurrencyDisplay extends GUIImage;

var BTClient_ClientReplication CRI;

function bool InternalOnDraw( Canvas C )
{
    local float textWidth, textHeight;
    local string balanceText;

    if( CRI == none )
    {
        return false;
    }

    balanceText = "Balance: $" $ class'BTClient_Interaction'.static.Decimal( CRI.BTPoints );
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.TextSize( balanceText, textWidth, textHeight );
    C.DrawColor = class'HUD'.default.GoldColor;
    C.SetPos(
        ActualLeft() + 4,
        ActualTop() + (ActualHeight() - textHeight) * 0.5
    );
    C.DrawTextClipped( balanceText );
    return true;
}

defaultproperties
{
    bScaleToParent=true
    bBoundToParent=true
    ImageColor=(R=255,G=255,B=255,A=0)
    ImageRenderStyle=MSTY_Alpha
    ImageStyle=ISTY_Stretched
    OnDraw=InternalOnDraw
}
