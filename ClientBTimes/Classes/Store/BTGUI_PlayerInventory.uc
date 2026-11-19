//=============================================================================
// Copyright 2011-2026 Eliot Van Uytfanghe. All Rights Reserved.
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

var automated GUITreeListBox                CategoriesListBox;
var automated BTGUI_PreviewCanvas           ItemsBackground;
var automated GUISectionBackground          CategoriesBackground;
var automated BTGUI_PlayerItemsListBox      ItemsListBox;
var GUIContextMenu                          ItemsContextMenu;

var automated BTGUI_PreviewCanvas           PreviewCanvas;
var automated BTGUI_PawnPreviewComponent    PawnPreview;

var() const Color RarityColor[7];
var() const name RarityTitle[7];

var automated BTGUI_PreferredColorButton b_ColorDialog;
var automated BTGUI_PreferredColorDisplay PreferredColorDisplay;
var automated BTGUI_CurrencyDisplay CurrencyDisplay;
var automated GUILabel ItemsCountLabel;
var automated GUIEditBox ItemsSearchBox;

function InitComponent( GUIController InController, GUIComponent InOwner )
{
    super.InitComponent( InController, InOwner );
    ItemsListBox.List.OnDrawItem = InternalOnDrawItem;
    ItemsListBox.List.OnRightClick = InternalOnListRightClick;
    ItemsListBox.List.OnDblClick = InternalOnListDblClick;
    ItemsListBox.List.OnChange = InternalOnListChange;
    ItemsListBox.List.bAllowEmptyItems = true;
    ItemsListBox.ContextMenu.OnSelect = InternalOnSelect;
    ItemsSearchBox.OnChange = InternalOnFilterChanged;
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
            CRI.OnPlayerItemsTransferChanged = InternalOnPlayerItemsTransferChanged;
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
    if (CRI != none && index >= 0 && index < CRI.PlayerItems.Length
        && MatchesPlayerItem(CRI.PlayerItems[index])) {
        ItemsListBox.List.Add(Texture'itemChecked', index, 0);
    }

    UpdateItemsCount();
}

// List elements retain the index of their matching CRI.PlayerItems entry.
function InternalOnPlayerItemRemoved( int index )
{
    local int i;

    for (i = 0; i < ItemsListBox.List.Elements.Length; ++i) {
        if (ItemsListBox.List.Elements[i].Item == index) {
            ItemsListBox.List.Remove(i);
            break;
        }
    }

    for (i = 0; i < ItemsListBox.List.Elements.Length; ++i) {
        if (ItemsListBox.List.Elements[i].Item > index) {
            --ItemsListBox.List.Elements[i].Item;
        }
    }

    UpdateItemsCount(true);
}

function InternalOnPlayerItemUpdated( int index )
{
}

private function RebuildPlayerItemsList()
{
    local int i;

    ItemsListBox.List.Clear();
    if (CRI != none) {
        for (i = 0; i < CRI.PlayerItems.Length; ++i) {
            if (MatchesPlayerItem(CRI.PlayerItems[i])) {
                ItemsListBox.List.Add(Texture'itemChecked', i, 0);
            }
        }
    }

    if (ItemsListBox.List.Elements.Length > 0) {
        ItemsListBox.List.SetIndex(0);
    }

    UpdateItemsCount();
}

private function bool MatchesPlayerItem(BTClient_ClientReplication.sPlayerItemClient playerItem)
{
    local string searchText;

    if (ItemsSearchBox == none) {
        return true;
    }

    searchText = Caps(ItemsSearchBox.GetText());
    return searchText == "" || InStr(Caps(playerItem.Name), searchText) != -1;
}

private function InternalOnPlayerItemsTransferChanged()
{
    UpdateItemsCount();
}

private function UpdateItemsCount(optional bool bRemovalPending)
{
    local int totalCount, visibleCount;

    if (CRI != none) {
        totalCount = CRI.PlayerItems.Length;
    }
    if (bRemovalPending && totalCount > 0) {
        --totalCount;
    }
    if (ItemsListBox != none && ItemsListBox.List != none) {
        visibleCount = ItemsListBox.List.Elements.Length;
    }

    if (ItemsCountLabel != none) {
        if (CRI != none && !CRI.bItemsTransferComplete) {
            ItemsCountLabel.Caption = "LOADING ITEMS...";
            if (CRI.PlayerItemsTotal > 0) {
                ItemsCountLabel.Caption = "LOADING" @ totalCount @ "/" @ CRI.PlayerItemsTotal @ "ITEMS";
            }
            return;
        }
        ItemsCountLabel.Caption = string(visibleCount) @ "/" @ string(totalCount) @ " ITEMS";
    }
}

function InternalOnFilterChanged(GUIComponent sender)
{
    RebuildPlayerItemsList();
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
    local float statusBadgeWidth, statusBadgeHeight, statusIconSize;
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

    statusIconSize = 24;
    statusBadgeWidth = statusTextWidth + statusIconSize + 14;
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
        C.SetPos(w - statusIconSize - 6, 4);
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.Style = 5;
        C.DrawTileClipped(stateTex, statusIconSize, statusIconSize, 0, 0, stateTex.MaterialUSize(), stateTex.MaterialVSize());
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
        statusBadgeHeight = FMax(statusTextHeight + 8, statusIconSize + 4);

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

        C.SetPos(w - statusBadgeWidth + 5, 4 + (statusBadgeHeight - statusIconSize) * 0.5);
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.Style = 5;
        if( playerItem.bEnabled )
        {
            C.DrawTileClipped(CheckedTexture, statusIconSize, statusIconSize, 0, 0, CheckedTexture.MaterialUSize(), CheckedTexture.MaterialVSize());
        }
        else
        {
            C.DrawTileClipped(UnCheckedTexture, statusIconSize, statusIconSize, 0, 0, UnCheckedTexture.MaterialUSize(), UnCheckedTexture.MaterialVSize());
        }

        C.Style = 1;
        C.SetPos(w - statusBadgeWidth + 5 + statusIconSize + 4, 4 + (statusBadgeHeight - statusTextHeight) * 0.5);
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
        C.DrawColor = #0xFFCD32FF;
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
    if( Sender == b_ColorDialog )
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

    begin object class=BTGUI_PreviewCanvas name=oPreviewCanvas
        WinWidth=0.300000
        WinHeight=0.94
        WinLeft=0.0
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
        Caption="PREVIEW"
    end object
    PreviewCanvas=oPreviewCanvas

    begin object class=BTGUI_PawnPreviewComponent name=oPawnPreview
        WinWidth=0.300000
        WinHeight=0.76
        WinLeft=0.0
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
    end object
    PawnPreview=oPawnPreview

    Begin Object class=BTGUI_PreviewCanvas name=oItemsBackground
        Caption="LOCKER ITEMS"
        WinWidth=0.690000
        WinHeight=0.94
        WinLeft=0.310000
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.05
    End Object
    ItemsBackground=oItemsBackground

    begin object class=BTGUI_PlayerItemsListBox name=oItemsListBox
        WinHeight=0.765000
        WinLeft=0.325000
        WinTop=0.125000
        WinWidth=0.660000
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

    Begin Object Class=GUILabel Name=oItemsCountLabel
        Caption="0 / 0 ITEMS"
        TextColor=(R=218,G=231,B=244,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Left
        WinWidth=0.360000
        WinHeight=0.045000
        WinLeft=0.325000
        WinTop=0.90
        bBoundToParent=true
        bScaleToParent=true
    End Object
    ItemsCountLabel=oItemsCountLabel

    Begin Object Class=BTGUI_SearchEditBox Name=oItemsSearchBox
        StyleName="BTEditBox"
        BorderOffsets(0)=8
        BorderOffsets(1)=3
        BorderOffsets(2)=6
        BorderOffsets(3)=3
        Hint="Search your items by name"
        WinWidth=0.660
        WinHeight=0.045000
        WinLeft=0.325
        WinTop=0.065000
        bBoundToParent=true
        bScaleToParent=true
    End Object
    ItemsSearchBox=oItemsSearchBox

    Begin Object class=BTGUI_CurrencyDisplay name=oCurrencyDisplay
        WinWidth=0.20
        WinHeight=0.045
        WinLeft=0.780
        WinTop=0.90
        bAlignRight=true
    End Object
    CurrencyDisplay=oCurrencyDisplay

    Begin Object Class=BTGUI_PreferredColorDisplay Name=oPreferredColorDisplay
        WinLeft=0.015
        WinTop=0.790
        WinWidth=0.27
        WinHeight=0.085
    End Object
    PreferredColorDisplay=oPreferredColorDisplay

    begin object Class=BTGUI_PreferredColorButton Name=oColorDialog
        Caption="Change Color"
        WinLeft=0.015
        WinTop=0.885
        WinWidth=0.27
        WinHeight=0.05
        OnClick=InternalOnClick
        Hint="Choose a new preferred color. The swatch shows your current color."
        StyleName="SquareButton"
    end object
    b_ColorDialog=oColorDialog
}
