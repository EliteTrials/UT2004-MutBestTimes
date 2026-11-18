//=============================================================================
// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_CurrencyDisplay extends GUIImage;

var BTClient_ClientReplication CRI;
var() bool bAlignRight;

event Free()
{
    CRI = none;
    super.Free();
}

function bool InternalOnDraw( Canvas C )
{
    local float textWidth, textHeight, iconSize;
    local string balanceText;
    local Color oldDrawColor;
    local Font oldFont;
    local byte oldStyle;

    if( CRI == none )
    {
        return false;
    }

    balanceText = "Balance: " $ class'BTClient_Interaction'.static.Decimal( CRI.BTPoints ) @ "LC";
    oldDrawColor = C.DrawColor;
    oldFont = C.Font;
    oldStyle = C.Style;
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.TextSize( balanceText, textWidth, textHeight );

    iconSize = FMin(20, ActualHeight() - 4);
    C.DrawColor = class'HUD'.default.WhiteColor;
    if (bAlignRight) {
        C.SetPos(
            ActualLeft() + ActualWidth() - textWidth - iconSize - 8,
            ActualTop() + (ActualHeight() - iconSize) * 0.5
        );
    } else {
        C.SetPos(ActualLeft() + 2, ActualTop() + (ActualHeight() - iconSize) * 0.5);
    }
    C.DrawTile(class'BTClient_Resources'.default.CurrencyIcon, iconSize, iconSize, 0, 0, 128, 128);

    C.DrawColor = class'HUD'.default.GoldColor;
    if (bAlignRight) {
        C.SetPos(ActualLeft() + ActualWidth() - textWidth, ActualTop() + (ActualHeight() - textHeight) * 0.5);
    } else {
        C.SetPos(ActualLeft() + iconSize + 8, ActualTop() + (ActualHeight() - textHeight) * 0.5);
    }
    C.DrawTextClipped( balanceText );

    C.DrawColor = oldDrawColor;
    C.Font = oldFont;
    C.Style = oldStyle;
    return true;
}

defaultproperties
{
    bScaleToParent=true
    bBoundToParent=true
    ImageColor=(R=255,G=255,B=255,A=0)
    ImageRenderStyle=MSTY_Alpha
    ImageStyle=ISTY_Stretched
    Hint="Liandri Credits balance"
    OnDraw=InternalOnDraw
}
