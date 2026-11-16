//=============================================================================
// Copyright 2011-2018 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_PlayerInventory extends BTGUI_StatsTab
    dependson(BTClient_ClientReplication);

#exec texture import name=itemBackground file="Resources/itemBg.tga" mips=off DXT=1 LODSet=5
#exec texture import name=itemBar file="Resources/itemBar.tga" mips=off DXT=1 LODSet=5
#exec texture import name=itemUnChecked file="Resources/itemUnChecked.tga" mips=off DXT=1 LODSet=5
#exec texture import name=itemChecked file="Resources/itemChecked.tga" mips=off DXT=1 LODSet=5
#exec texture import name=InventoryCheckedIcon file="Resources/InventoryCheckedIcon.tga" mips=off DXT=5 LODSet=5 ALPHA=1
#exec texture import name=InventoryInactiveIcon file="Resources/InventoryInactiveIcon.tga" mips=off DXT=5 LODSet=5 ALPHA=1

var() const Texture TileMat;
var() const Texture FooterTexture;
var() const Texture CheckedTexture, UnCheckedTexture;

var automated GUITreeListBox            CategoriesListBox;
var automated GUISectionBackground      ItemsBackground, CategoriesBackground;
var automated BTGUI_PlayerItemsListBox  ItemsListBox;
var GUIContextMenu                      ItemsContextMenu;

var automated AltSectionBackground          PreviewBackground;
var automated BTGUI_PawnPreviewComponent    PawnPreview;

var() const Color RarityColor[7];
var() const name RarityTitle[7];

var automated GUIButton b_ActivateKey, b_ColorDialog;
var automated BTGUI_CurrencyDisplay CurrencyDisplay;

function InitComponent( GUIController InController, GUIComponent InOwner )
{
    super.InitComponent( InController, InOwner );
    ItemsListBox.List.OnDrawItem = InternalOnDrawItem;
    ItemsListBox.List.OnRightClick = InternalOnListRightClick;
    ItemsListBox.List.OnDblClick = InternalOnListDblClick;
    ItemsListBox.List.OnChange = InternalOnListChange;
    ItemsListBox.List.bAllowEmptyItems = true;
    ItemsListBox.ContextMenu.OnSelect = InternalOnSelect;
}

function ShowPanel( bool bShow )
{
    super.ShowPanel( bShow );

    if (bShow) {
        PawnPreview.InitPawn3D();
        if (CRI != none)
        {
            CurrencyDisplay.CRI = CRI;
            CRI.ServerRequestPlayerCurrency();

            CRI.OnPlayerItemReceived = InternalOnPlayerItemReceived;
            CRI.OnPlayerItemRemoved = InternalOnPlayerItemRemoved;
            CRI.OnPlayerItemUpdated = InternalOnPlayerItemUpdated;
            RebuildPlayerItemsList();

            if (!CRI.bItemsTransferComplete && !CRI.bPlayerItemsRequestStarted) {
                CRI.bPlayerItemsRequestStarted = true;
                CRI.ServerRequestPlayerItems();
            }
        }
    }
    else {
        PawnPreview.DestroyPawn3D();
    }
}

function InternalOnPlayerItemReceived( int index )
{
    // itemChecked is just a placeholder otherwise the list won't accept our item.
    ItemsListBox.List.Add( Texture'itemChecked', index, 0 );
}

// Assuming the list represents that exact order of CRI.PlayerItems
function InternalOnPlayerItemRemoved( int index )
{
    local int i;

    ItemsListBox.List.Remove( index );
    for( i = index; i < ItemsListBox.List.Elements.Length; ++ i )
    {
        -- ItemsListBox.List.Elements[i].Item;
    }
}

function InternalOnPlayerItemUpdated( int index )
{
}

private function RebuildPlayerItemsList()
{
    local int i;

    ItemsListBox.List.Clear();
    for( i = 0; i < CRI.PlayerItems.Length; ++ i )
    {
        ItemsListBox.List.Add( Texture'itemChecked', i, 0 );
    }

    if( CRI.PlayerItems.Length > 0 )
    {
        ItemsListBox.List.SetIndex( 0 );
    }
}

function InternalOnDrawItem( Canvas C, int Item, float X, float Y, float W, float H, bool bSelected, bool bPending )
{
    local BTClient_ClientReplication.sPlayerItemClient playerItem;
    local float XL, YL;
    local GUIVertImageList list;
    local float iconSize;
    local float oldClipX, oldClipY;
    local float footerHeight;
    local float statusTextWidth, statusTextHeight, rarityWidth, rarityHeight;
    local float statusBadgeWidth, statusBadgeHeight;
    local string statusText;
    local Texture stateTex;

    list = ItemsListBox.List;
    X += int((float(Item - list.Top)%float(list.NoVisibleCols)))*(w+list.HorzBorder);
    Y += int(((float(Item - list.Top)/float(list.NoVisibleCols)%float(list.NoVisibleRows))))*(h+list.VertBorder);
    w -= list.HorzBorder*list.NoVisibleCols;
    h -= list.VertBorder*list.VertBorder;
    playerItem = CRI.PlayerItems[Item];

    C.OrgX = 0;
    C.OrgY = 0;

    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    C.ClipX = X + W;
    C.ClipY = Y + H;

    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.Style = 1;

    C.StrLen( "T", XL, YL );
    footerHeight = YL*2 + 8*2;

    // RENDER: Background
    C.DrawColor = #0xEEEEEE88;
    C.OrgX = int(X);
    C.OrgY = int(Y);
    C.SetPos( 0, 0 );
    C.DrawTileClipped( TileMat, int(w), int(h) - footerHeight, 0, 0, TileMat.MaterialUSize(), TileMat.MaterialVSize() );

    // RENDER: Icon
    if( playerItem.IconTexture != none )
    {
        iconSize = Max(0, h - 32 - footerHeight);
        if (iconSize > 8) {
            C.DrawColor = class'HUD'.default.WhiteColor;
            C.OrgX = X;
            C.OrgY = Y;
            C.SetPos(w * 0.5 - iconSize * 0.5 + 2, 28);
            C.DrawTileClipped(playerItem.IconTexture, iconSize - 8, iconSize - 8, 0.0, 0.0, playerItem.IconTexture.MaterialUSize(), playerItem.IconTexture.MaterialVSize());
            C.OrgX = X;
            C.OrgY = Y;
            C.ClipX = W;
        }
    }

    if( playerItem.bEnabled )
    {
        statusText = "ACTIVE";
    }
    else
    {
        statusText = "INACTIVE";
    }

    C.StrLen(statusText, statusTextWidth, statusTextHeight);
    C.StrLen(RarityTitle[playerItem.Rarity], rarityWidth, rarityHeight);
    statusBadgeWidth = statusTextWidth + 34;
    if (w < rarityWidth + statusBadgeWidth + 16) {
        if( playerItem.bEnabled )
        {
            stateTex = CheckedTexture;
        }
        else
        {
            stateTex = UnCheckedTexture;
        }
    }

    if (stateTex != none) {
        C.OrgX = int(X);
        C.OrgY = int(Y);
        C.ClipX = W;
        C.SetPos(w - 20 - 8, 6);
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.Style = 5;
        C.DrawTileClipped(stateTex, 20, 20, 0, 0, stateTex.MaterialUSize(), stateTex.MaterialVSize());
        C.Style = 1;
    }

    // RENDER: Name
    // Footer
    C.TextSize( playerItem.Name, XL, YL );
    C.OrgX = int(X);
    C.OrgY = int(Y) + h - footerHeight;
    C.ClipX = w;
    C.SetPos( 0, 0 );
    C.DrawColor = RarityColor[playerItem.Rarity];
    C.DrawTileClipped( FooterTexture, w, footerHeight, 0, 0, 256, 64 );

    C.OrgX = X + 4;
    C.OrgY = Y + h - footerHeight;
    C.ClipX = W - 8;
    C.SetPos( 0, 8 );
    C.DrawColor = class'HUD'.default.WhiteColor;
    C.DrawTextClipped( playerItem.Name );
    C.CurX = w*0.5;
    C.CurY = YL + 8;
    C.SetPos( 0, YL + 12 );
    C.DrawColor = RarityColor[playerItem.Rarity];
    C.DrawTextClipped( RarityTitle[playerItem.Rarity] );

    if (stateTex == none) {
        statusBadgeHeight = statusTextHeight + 10;

        C.OrgX = int(X);
        C.OrgY = int(Y);
        C.ClipX = W;
        C.ClipY = H;
        C.SetPos(w - statusBadgeWidth - 4, 4);
        if( playerItem.bEnabled )
        {
            C.DrawColor = #0x0A5C42C0;
        }
        else
        {
            C.DrawColor = #0x263746D8;
        }
        C.Style = 3;
        C.DrawTileClipped(FooterTexture, statusBadgeWidth, statusBadgeHeight, 0, 0, 256, 64);

        C.SetPos(w - statusBadgeWidth + 5, 4 + (statusBadgeHeight - 20) * 0.5);
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.Style = 5;
        if( playerItem.bEnabled )
        {
            C.DrawTileClipped(CheckedTexture, 20, 20, 0, 0, CheckedTexture.MaterialUSize(), CheckedTexture.MaterialVSize());
        }
        else
        {
            C.DrawTileClipped(UnCheckedTexture, 20, 20, 0, 0, UnCheckedTexture.MaterialUSize(), UnCheckedTexture.MaterialVSize());
        }

        C.Style = 1;
        C.SetPos(w - statusBadgeWidth + 29, 4 + (statusBadgeHeight - statusTextHeight) * 0.5);
        if( playerItem.bEnabled )
        {
            C.DrawColor = #0xC8FFE4FF;
        }
        else
        {
            C.DrawColor = #0xE1E8EFFF;
        }
        C.DrawTextClipped(statusText);
    }

    C.OrgX = X-2;
    C.OrgY = Y-2;
    C.ClipX = W;
    C.ClipY = H;
    C.SetPos( 0, 0 );
    if( bSelected || bPending )
    {
        C.DrawColor = #0x8E8EFEFF;
    }
    else if (playerItem.bEnabled)
    {
        C.DrawColor = #0x2D8D6BFF;
    }
    else
    {
        C.DrawColor = #0x52606CFF;
    }
    C.DrawBox( C, w, h );
    C.ClipX = oldClipX;
    C.ClipY = oldClipY;

    C.OrgX = 0;
    C.OrgY = 0;
}

function InternalOnListChange( GUIComponent sender )
{
    local int i;

    i = ItemsListBox.List.GetItem();
    if( i != -1 )
    {
        PawnPreview.ApplyPlayerItem( CRI.PlayerItems[i] );
    }
}

function bool InternalOnListRightClick( GUIComponent sender )
{
    return false;
}

function bool InternalOnListDblClick( GUIComponent sender )
{
    return ToggleSelectedItem();
}

function InternalOnSelect( GUIContextMenu sender, int clickIndex )
{
    switch( clickIndex )
    {
        case 0:
            ToggleSelectedItem();
            break;

        case 1:
            EditSelectedItem();
            break;

        case 2:
            SellSelectedItem();
            break;

        case 3:
            DestroySelectedItem();
            break;
    }
}


final function bool ToggleSelectedItem()
{
    local int i;

    i = ItemsListBox.List.GetItem();
    if( i != -1 )
    {
        CRI.ServerToggleItem( CRI.PlayerItems[i].ID );
        return true;
    }
    return false;
}

final function bool EditSelectedItem()
{
    local int i;

    i = ItemsListBox.List.GetItem();
    if( i != -1 )
    {
        PlayerOwner().ConsoleCommand( "Store Edit" @ CRI.PlayerItems[i].ID );
        return true;
    }
    return false;
}

final function bool SellSelectedItem()
{
    local int i;

    i = ItemsListBox.List.GetItem();
    if( i != -1 )
    {
        CRI.ServerSellItem( CRI.PlayerItems[i].ID );
        return true;
    }
    return false;
}

final function bool DestroySelectedItem()
{
    local int i;

    i = ItemsListBox.List.GetItem();
    if( i != -1 )
    {
        CRI.ServerDestroyItem( CRI.PlayerItems[i].ID );
        return true;
    }
    return false;
}

function bool InternalOnClick( GUIComponent sender )
{
    local BTGUI_ActivateKeyDialog keyDialog;

    if( sender == b_ActivateKey )
    {
        Controller.OpenMenu( string(class'BTGUI_ActivateKeyDialog') );
        keyDialog = BTGUI_ActivateKeyDialog(Controller.TopPage());
        if( keyDialog != none )
        {
            keyDialog.SetCompactPosition();
        }
        return true;
    }
    else if( Sender == b_ColorDialog )
    {
        PlayerOwner().ConsoleCommand( "PreferedColorDialog" );
        return true;
    }
    return false;
}

#include classes/BTColorHashUtil.uci

defaultproperties
{
    RarityColor[0]=(R=231,G=207,B=182,A=255)
    RarityColor[1]=(R=96,G=164,B=218,A=255)
    RarityColor[2]=(R=26,G=147,B=6,A=255)
    RarityColor[3]=(R=252,G=208,B=11,A=255)
    RarityColor[4]=(R=255,G=164,B=5,A=255)
    RarityColor[5]=(R=251,G=62,B=141,A=255)
    RarityColor[6]=(R=76,G=19,B=157,A=255)

    RarityTitle[0]=Basic
    RarityTitle[1]=Fine
    RarityTitle[2]=Uncommon
    RarityTitle[3]=Rare
    RarityTitle[4]=Exotic
    RarityTitle[5]=Ascended
    RarityTitle[6]=Legendary

    OnKeyEvent=OnKeyEvent
    TileMat=itemBackground
    FooterTexture=itemBar
    CheckedTexture=InventoryCheckedIcon
    UnCheckedTexture=InventoryInactiveIcon

    begin object class=AltSectionBackground name=oPreviewBackground
        WinWidth=0.300000
        WinHeight=0.88
        WinLeft=0.0
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
        Caption="Preview"
    end object
    PreviewBackground=oPreviewBackground

    begin object class=BTGUI_PawnPreviewComponent name=oPawnPreview
        WinWidth=0.300000
        WinHeight=0.88
        WinLeft=0.0
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
    end object
    PawnPreview=oPawnPreview

    // begin object class=GUISectionBackground name=oItemsBackground
    //     WinWidth=0.690000
    //     WinHeight=0.88
    //     WinLeft=0.310000
    //     WinTop=0.01
    //     bBoundToParent=true
    //     bScaleToParent=true
    //     Caption="Your Items"
    //     HeaderBase=Texture'XInterface.S_UTClassic'
    //     HeaderBar=Shader'Achievement_Effect'
    // end object
    // ItemsBackground=oItemsBackground

    begin object class=BTGUI_PlayerItemsListBox name=oItemsListBox
        WinHeight=0.870000
        WinLeft=0.31000
        WinTop=0.010000
        WinWidth=0.690000
        bBoundToParent=true
        bScaleToParent=true

        CellStyle=Cell_FixedCount
        NoVisibleCols=4
        NoVisibleRows=4
        TabOrder=0

        VertBorder=2
        HorzBorder=1
    end object
    ItemsListBox=oItemsListBox

    begin object class=GUIButton name=oActivateKey
        Caption="Redeem a Key"
        WinTop=0.9
        WinLeft=0.0
        WinWidth=0.25
        WinHeight=0.05
        OnClick=InternalOnClick
        Hint="Redeem a BestTimes key"
    end object
    b_ActivateKey=oActivateKey

    Begin Object class=BTGUI_CurrencyDisplay name=oCurrencyDisplay
        WinWidth=0.27
        WinHeight=0.045
        WinLeft=0.015
        WinTop=0.845
    End Object
    CurrencyDisplay=oCurrencyDisplay

    begin object Class=GUIButton Name=oColorDialog
        Caption="Preferred Color"
        WinLeft=0.01
        WinTop=0.79
        WinWidth=0.28
        WinHeight=0.05
        OnClick=InternalOnClick
        Hint="Edit your preferred color"
        StyleName="LadderButtonHi"
    end object
    b_ColorDialog=oColorDialog
}
