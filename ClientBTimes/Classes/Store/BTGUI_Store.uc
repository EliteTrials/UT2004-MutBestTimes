//=============================================================================
// Copyright 2011-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_Store extends BTGUI_TabBase;

var automated GUIImage Stats;
var automated BTGUI_CurrencyDisplay CurrencyDisplay;
var automated GUIVertImageListBox lb_ItemsListBox;
var automated GUIButton b_Buy, b_Donate, b_RedeemKey;
var automated GUIImage i_ItemIcon;
var automated BTGUI_PreviewCanvas sb_ItemsBackground, sb_ItemBackground, sb_CategoriesBackground;
var automated GUIScrollTextBox eb_ItemDescription;
var automated BTGUI_CategoryTreeListBox CategoriesListBox;
var automated GUILabel SearchLabel, ItemsCountLabel;
var automated GUIEditBox ItemsSearchBox;

var() protected editinline BTClient_ClientReplication CRI;
var protected bool bWaitingForResponse;
var private bool bCategoriesBuilt;

var private int lastSelectedItemIndex;
var private transient int ItemsNum;

event Free()
{
    if( CRI != none )
    {
        CRI.OnStoreItemReceived = none;
        CRI.OnStoreItemsCompleted = none;
    }
    CRI = none;
    super.Free();
}

function PostInitPanel()
{
    bWaitingForResponse = false;
    ApplyButtonStyle(b_Buy);
    ApplyButtonStyle(b_Donate);
    ApplyButtonStyle(b_RedeemKey);

    class'BTClient_Interaction'.static.ApplyCompactScrollBar(
        lb_ItemsListBox.MyScrollBar,
        Controller
    );
    class'BTClient_Interaction'.static.ApplyCompactScrollBar(
        CategoriesListBox.MyScrollBar,
        Controller
    );
    class'BTClient_Interaction'.static.ApplyCompactScrollBar(
        eb_ItemDescription.MyScrollBar,
        Controller
    );
}

private function ApplyButtonStyle(GUIButton button)
{
    if (button == none) {
        return;
    }

    button.StyleName = "BTButton";
    button.Style = Controller.GetStyle("BTButton", button.FontScale);
}

function ShowPanel( bool bShow )
{
    super.ShowPanel( bShow );

    if( CRI == none )
        CRI = class'BTClient_ClientReplication'.static.GetRep( PlayerOwner() );

    if( bShow && CRI != none )
    {
        CurrencyDisplay.CRI = CRI;
        CRI.ServerRequestPlayerCurrency();

        if (!CRI.bItemsTransferComplete && !CRI.bPlayerItemsRequestStarted) {
            CRI.bPlayerItemsRequestStarted = true;
            CRI.ServerRequestPlayerItems();
        }

        lb_ItemsListBox.List.OnDrawItem = InternalOnDrawItem;
        lb_ItemsListBox.List.OnChange = InternalOnItemSelected;
        lb_ItemsListBox.List.OnDblClick = InternalOnDblClick;
        lb_ItemsListBox.List.bAllowEmptyItems = true;
        CRI.OnStoreItemReceived = InternalOnStoreItemReceived;
        CRI.OnStoreItemsCompleted = LoadComplete;
        LoadData();
        UpdateItemsCount();
    }
}

protected function LoadData()
{
    local string storeFilter;

    // No need to request the items for this category, because we've got it cached!
    storeFilter = class'BTClient_Config'.static.FindSavedData().StoreFilter;
    if( storeFilter == "" )
    {
        storeFilter = "Other";
    }

    if( LoadCachedCategory( storeFilter ) )
    {
        ItemsNum = CRI.Items.Length;
        RefreshItemsList();
        return;
    }

    if( !bWaitingForResponse )
    {
        CRI.Items.Length = 0;
        lb_ItemsListBox.List.Clear();
        ItemsNum = 0;
        UpdateItemsCount();

        bWaitingForResponse = true;
        DisableComponent( CategoriesListBox );
        CRI.ServerRequestStoreItems( storeFilter );
    }
}

function InternalOnStoreItemReceived( int index )
{
    if( CRI == none || index < 0 || index >= CRI.Items.Length )
    {
        return;
    }

    if (MatchesItemSearch(index)) {
        lb_ItemsListBox.List.Add(Texture'itemChecked', index, 0);
    }
    UpdateItemsCount();
}

protected function LoadComplete()
{
    local int i, selectedCategoryIndex;
    local string storeFilter;

    // Try again?
    if( CRI.Categories.Length == 0 )
    {
        CRI.bReceivedCategories = false;
    }

    if( !bCategoriesBuilt && CRI.Categories.Length > 0 )
    {
        selectedCategoryIndex = -1;
        storeFilter = class'BTClient_Config'.static.FindSavedData().StoreFilter;
        for( i = CRI.Categories.Length-1; i >= 0; -- i )
        {
            CategoriesListBox.List.AddItem( "   "$CRI.Categories[i].Name, CRI.Categories[i].Name,, true );
            if( CRI.Categories[i].Name ~= storeFilter )
            {
                selectedCategoryIndex = CRI.Categories.Length - 1 - i;
            }
        }
        if( selectedCategoryIndex != -1 )
        {
            CategoriesListBox.List.SetIndex( selectedCategoryIndex );
        }
        bCategoriesBuilt = true;
    }
    bWaitingForResponse = false;
    ItemsNum = CRI.Items.Length;
    RefreshItemsList();

    EnableComponent( CategoriesListBox );
}

protected function RefreshItemsList()
{
    local int i;

    if( CRI == none || lb_ItemsListBox == none || lb_ItemsListBox.List == none )
    {
        return;
    }

    lb_ItemsListBox.List.Clear();
    for( i = 0; i < CRI.Items.Length; ++ i )
    {
        // The card renderer reads the item index from the list element.
        if (MatchesItemSearch(i)) {
            lb_ItemsListBox.List.Add(Texture'itemChecked', i, 0);
        }
    }

    if (lb_ItemsListBox.List.Elements.Length > 0)
    {
        lb_ItemsListBox.List.SetIndex( 0 );
    }
    else
    {
        if (ItemsSearchBox != none && ItemsSearchBox.GetText() != "") {
            sb_ItemBackground.Caption = "NO MATCHING ITEMS";
        } else {
            sb_ItemBackground.Caption = "NO ITEMS IN THIS CATEGORY";
        }
        eb_ItemDescription.MyScrollText.SetContent( "" );
        eb_ItemDescription.MyScrollBar.AlignThumb();
        eb_ItemDescription.MyScrollBar.UpdateGripPosition( 0 );
    }

    lastSelectedItemIndex = -1;
    UpdateItemsCount();
}

private function bool MatchesItemSearch(int itemIndex)
{
    local string searchText;

    if (CRI == none || itemIndex < 0 || itemIndex >= CRI.Items.Length) {
        return false;
    }
    if (ItemsSearchBox == none) {
        return true;
    }

    searchText = Caps(ItemsSearchBox.GetText());
    return searchText == "" || InStr(Caps(CRI.Items[itemIndex].Name), searchText) != -1;
}

private function UpdateItemsCount()
{
    local int totalCount, visibleCount;

    if (CRI != none) {
        totalCount = CRI.Items.Length;
    }
    if (lb_ItemsListBox != none && lb_ItemsListBox.List != none) {
        visibleCount = lb_ItemsListBox.List.Elements.Length;
    }
    if (ItemsCountLabel != none) {
        ItemsCountLabel.Caption = string(visibleCount) @ "/" @ string(totalCount) @ "ITEMS";
    }
}

function InternalOnFilterChanged(GUIComponent sender)
{
    RefreshItemsList();
}

function bool InternalOnCategoryClicked( GUIComponent sender )
{
    local BTClient_Config options;
    local string categoryName;

    options = class'BTClient_Config'.static.FindSavedData();
    categoryName = CategoriesListBox.List.GetValue();
    if( categoryName == "" || categoryName ~= options.StoreFilter )
    {
        return true;
    }

    CacheCategory( options.StoreFilter );
    options.StoreFilter = categoryName;
    options.SaveConfig();
    LoadData();
    return true;
}

function InitComponent( GUIController MyController, GUIComponent MyOwner )
{
    super.InitComponent( MyController, MyOwner );
    ItemsSearchBox.OnChange = InternalOnFilterChanged;
    lb_ItemsListBox.ContextMenu.OnSelect = InternalOnSelect;
    lb_ItemsListBox.List.OnRightClick = InternalOnListRightClick;
    lb_ItemsListBox.List.OnDblClick = InternalOnDblClick;
    CategoriesListBox.ResolveCategoryIcon = GetCategoryIcon;
}

private function Material GetCategoryIcon(string categoryName)
{
    local int i;

    if (CRI != none) {
        for (i = 0; i < CRI.Categories.Length; ++i) {
            if (CRI.Categories[i].Name ~= categoryName && CRI.Categories[i].IconTexture != none) {
                return CRI.Categories[i].IconTexture;
            }
        }
    }

    return Texture'AchievementCategoryDefault';
}

function bool InternalOnDblClick( GUIComponent sender )
{
    return BuySelectedItem();
}

function InternalOnSelect( GUIContextMenu sender, int clickIndex )
{
    switch( clickIndex )
    {
        case 0:
            BuySelectedItem();
            break;
    }
}

function bool InternalOnListRightClick( GUIComponent sender )
{
    return false;
}

private function bool BuySelectedItem()
{
    local int i;

    i = lb_ItemsListBox.List.GetItem();
    if( CRI != none && i >= 0 && i < CRI.Items.Length )
    {
        if( !PlayerOwner().PlayerReplicationInfo.bAdmin )
        {
            // 2 = Admin, 4 = Private
            if( CRI.Items[i].Access == 2 || CRI.Items[i].Access == 4 )
            {
                if( PlayerOwner().Level.NetMode == NM_Client )
                {
                    Log( "Attempt to donate for an item in progress!" );
                    BuyItemOnline( Repl( CRI.Items[i].Name, " ", "_" ), CRI.Items[i].ID );
                    return false;
                }
            }
            else if( CRI.Items[i].Cost > CRI.BTPoints )
                return false;
        }

        PlayerOwner().ConsoleCommand( "Store Buy" @ CRI.Items[i].ID );
        return true;
    }
    return false;
}

function bool InternalOnClick( GUIComponent Sender )
{
    local BTGUI_ActivateKeyDialog keyDialog;

    if( Sender == b_Buy )
    {
        return BuySelectedItem();
    }
    else if( Sender == b_Donate )
    {
        BuyItemOnline( "ItemDonation", "ItemRequest" );
        return true;
    }
    else if( Sender == b_RedeemKey )
    {
        Controller.OpenMenu(string(class'BTGUI_ActivateKeyDialog'));
        keyDialog = BTGUI_ActivateKeyDialog(Controller.TopPage());
        if( keyDialog != none )
        {
            keyDialog.SetCompactPosition();
        }
        return true;
    }

    return false;
}

private function BuyItemOnline( string itemName, string itemID )
{
    if( !PlatformIs64Bit() )
    {
        PlayerOwner().ConsoleCommand( "Minimize" );
        PlayerOwner().ConsoleCommand( "open http://www.paypal.com/cgi-bin/webscr?cmd=_donations&business=9KT3RZU8569N6&lc=BE&item_name="$itemName$"&item_number="$itemID$"&currency_code=EUR&bn=PP%2dDonationsBF%3abtn_donate_LG%2egif%3aNonHosted" );
    }
    else
    {
        PlayerOwner().ConsoleCommand( "open http://www.paypal.com/cgi-bin/webscr?cmd=_donations&business=9KT3RZU8569N6&lc=BE&item_name="$itemName$"&item_number="$itemID$"&currency_code=EUR&bn=PP%2dDonationsBF%3abtn_donate_LG%2egif%3aNonHosted" );
        PlayerOwner().ClientMessage( "Please use CTRL+V in your browser URL bar to donate!" );
    }
}

private function bool PlayerOwnsItem(string itemId)
{
    local int i;

    if (CRI == none || !CRI.bItemsTransferComplete) {
        return false;
    }

    for( i = 0; i < CRI.PlayerItems.Length; ++ i )
    {
        if( CRI.PlayerItems[i].ID ~= itemId )
        {
            return true;
        }
    }

    return false;
}

function bool InternalOnDraw( Canvas C )
{
    local int i;

    i = lb_ItemsListBox.List.GetItem();
    if( i == -1 )
        return true;

    if( i > CRI.Items.Length-1 )
        return true;

    // Update the list length dynamically
    if( CRI.Items.Length != ItemsNum )
    {
        ItemsNum = CRI.Items.Length;
        RefreshItemsList();
        return true;
    }

    if( i != lastSelectedItemIndex || lastSelectedItemIndex == -1 )
    {
        RequestItemMeta( i );
        lastSelectedItemIndex = i;

        if( CRI.Items[i].bHasMeta )
        {
            UpdateItemDescription( i );
        }
        else
        {
            sb_ItemBackground.Caption = CRI.Items[i].Name;
            eb_ItemDescription.MyScrollText.SetContent( "Loading item details..." );
            eb_ItemDescription.MyScrollBar.AlignThumb();
            eb_ItemDescription.MyScrollBar.UpdateGripPosition( 0 );
        }
    }

    C.SetPos( i_ItemIcon.ActualLeft(), i_ItemIcon.ActualTop()-16 );
    C.DrawColor = class'HUD'.default.WhiteColor;
    C.Font = C.SmallFont;
    C.Style = 3;
    C.DrawText( CRI.Items[i].ID );

    if( CRI.Items[i].IconTexture != none )
    {
        C.SetPos( i_ItemIcon.ActualLeft(), i_ItemIcon.ActualTop() );
        C.Style = 5;
        C.DrawTileJustified( CRI.Items[i].IconTexture, 1, i_ItemIcon.ActualWidth(), i_ItemIcon.ActualHeight() );
    }

    if( CRI.Items[i].bSync )
    {
        CRI.Items[i].bSync = false;
        UpdateItemDescription( i );
    }
    return true;
}

protected function UpdateItemDescription( int itemIndex )
{
    sb_ItemBackground.Caption = CRI.Items[itemIndex].Name;
    eb_ItemDescription.MyScrollText.SetContent( CRI.Items[itemIndex].Desc );
    eb_ItemDescription.MyScrollBar.AlignThumb();
    eb_ItemDescription.MyScrollBar.UpdateGripPosition( 0 );
}

private function RequestItemMeta( int itemIndex )
{
    if(
        CRI == none
        || itemIndex < 0
        || itemIndex >= CRI.Items.Length
        || bWaitingForResponse
        || CRI.Items[itemIndex].bHasMeta
        || CRI.Items[itemIndex].bMetaRequested
    )
    {
        return;
    }

    CRI.Items[itemIndex].bMetaRequested = true;
    PlayerOwner().ConsoleCommand( "Mutate BTClient_RequestStoreItemMeta" @ CRI.Items[itemIndex].ID );
}

function InternalOnItemSelected( GUIComponent sender )
{
    lastSelectedItemIndex = -1;
}

function InternalOnDrawItem( Canvas C, int Item, float X, float Y, float W, float H, bool bSelected, bool bPending )
{
    local BTClient_ClientReplication.sStoreItemClient storeItem;
    local GUIVertImageList list;
    local float XL, YL, footerHeight, iconSize;
    local float oldClipX, oldClipY;
    local float ownedTextWidth, ownedTextHeight;
    local float ownedBadgeWidth, ownedBadgeHeight, ownedIconSize;
    local string priceText;
    local Color priceColor, rarityColor;
    local bool bOwned;

    if( CRI == none || Item < 0 || Item >= CRI.Items.Length )
    {
        return;
    }

    RequestItemMeta( Item );

    list = lb_ItemsListBox.List;
    X += int((float(Item - list.Top) % float(list.NoVisibleCols))) * (W + list.HorzBorder);
    Y += int((float(Item - list.Top) / float(list.NoVisibleCols) % float(list.NoVisibleRows))) * (H + list.VertBorder);
    W -= list.HorzBorder * list.NoVisibleCols;
    H -= list.VertBorder;

    storeItem = CRI.Items[Item];
    bOwned = PlayerOwnsItem(storeItem.ID);
    rarityColor = class'BTGUI_PlayerInventory'.default.RarityColor[Min(int(storeItem.Rarity), 6)];

    oldClipX = C.ClipX;
    oldClipY = C.ClipY;
    C.ClipX = X + W;
    C.ClipY = Y + H;
    C.Font = Font'UT2003Fonts.jFontSmallText800x600';
    C.Style = 1;

    C.OrgX = int(X);
    C.OrgY = int(Y);
    C.SetPos( 0, 0 );
    C.DrawColor = class'HUD'.default.WhiteColor;
    C.DrawColor.A = 150;
    C.DrawTileClipped( Texture'itemBackground', int(W), int(H), 0, 0, 256, 256 );

    C.StrLen( "T", XL, YL );
    footerHeight = YL * 2 + 12;
    iconSize = Max(0, Min(W - 16, H - footerHeight - 32));
    if( storeItem.IconTexture != none )
    {
        if (iconSize > 0) {
            C.OrgX = int(X);
            C.OrgY = int(Y);
            C.ClipX = W;
            C.ClipY = H;
            C.SetPos(W * 0.5 - iconSize * 0.5, 28);
            C.DrawColor = class'HUD'.default.WhiteColor;
            C.Style = 5;
            C.DrawTileClipped(
                storeItem.IconTexture,
                iconSize,
                iconSize,
                0,
                0,
                storeItem.IconTexture.MaterialUSize(),
                storeItem.IconTexture.MaterialVSize()
            );
            C.Style = 1;
        }
    }
    C.OrgX = int(X);
    C.OrgY = int(Y + H - footerHeight);
    C.ClipX = W;
    C.ClipY = footerHeight;
    C.SetPos( 0, 0 );
    C.DrawColor = rarityColor;
    C.DrawTileClipped( Texture'itemBar', int(W), int(footerHeight), 0, 0, 256, 64 );

    switch( storeItem.Access )
    {
        case 0:
            priceText = class'BTClient_Interaction'.static.Decimal( storeItem.Cost ) @ "LC";
            priceColor.R = 230;
            priceColor.G = 205;
            priceColor.B = 140;
            priceColor.A = 255;
            break;
        case 1:
            priceText = "Free";
            priceColor.R = 100;
            priceColor.G = 220;
            priceColor.B = 120;
            priceColor.A = 255;
            break;
        case 2:
            priceText = "Admin";
            priceColor.R = 235;
            priceColor.G = 125;
            priceColor.B = 125;
            priceColor.A = 255;
            break;
        case 3:
            priceText = "Premium";
            priceColor.R = 100;
            priceColor.G = 190;
            priceColor.B = 235;
            priceColor.A = 255;
            break;
        case 4:
            priceText = "Private";
            priceColor.R = 190;
            priceColor.G = 160;
            priceColor.B = 235;
            priceColor.A = 255;
            break;
        case 5:
            priceText = "Drop";
            priceColor.R = 235;
            priceColor.G = 190;
            priceColor.B = 100;
            priceColor.A = 255;
            break;
        default:
            priceText = "Unavailable";
            priceColor = class'HUD'.default.WhiteColor;
            break;
    }

    C.OrgX = int(X + 6);
    C.OrgY = int(Y + H - footerHeight);
    C.ClipX = W - 12;
    C.ClipY = footerHeight;
    C.SetPos( 0, 2 );
    C.DrawColor = class'HUD'.default.WhiteColor;
    C.DrawTextClipped( storeItem.Name );
    if (storeItem.Access == 0) {
        iconSize = FMin(16, YL + 2);
        C.SetPos(0, YL + 4 + (YL - iconSize) * 0.5);
        C.DrawColor = class'HUD'.default.WhiteColor;
        C.Style = 5;
        C.DrawTileClipped(
            class'BTClient_Resources'.default.CurrencyIcon,
            iconSize,
            iconSize,
            0,
            0,
            128,
            128
        );
        C.Style = 1;
        C.SetPos(iconSize + 4, YL + 4);
    } else {
        C.SetPos(0, YL + 4);
    }

    C.DrawColor = priceColor;
    C.DrawTextClipped( priceText );

    if (bOwned) {
        C.StrLen("OWNED", ownedTextWidth, ownedTextHeight);
        ownedIconSize = 24;
        ownedBadgeWidth = ownedTextWidth + ownedIconSize + 14;
        ownedBadgeHeight = FMax(ownedTextHeight + 8, ownedIconSize + 4);

        if (W >= ownedBadgeWidth + 8) {
            C.OrgX = int(X);
            C.OrgY = int(Y);
            C.ClipX = W;
            C.ClipY = H;
            C.SetPos(W - ownedBadgeWidth - 4, 4);
            C.DrawColor = #0x0A5C42C0;
            C.Style = 3;
            C.DrawTileClipped(Texture'itemBar', ownedBadgeWidth, ownedBadgeHeight, 0, 0, 256, 64);

            C.SetPos(W - ownedBadgeWidth + 5, 4 + (ownedBadgeHeight - ownedIconSize) * 0.5);
            C.DrawColor = class'HUD'.default.WhiteColor;
            C.Style = 5;
            C.DrawTileClipped(Texture'InventoryCheckedIcon', ownedIconSize, ownedIconSize, 0, 0, 64, 64);

            C.Style = 1;
            C.SetPos(W - ownedBadgeWidth + 5 + ownedIconSize + 4, 4 + (ownedBadgeHeight - ownedTextHeight) * 0.5);
            C.DrawColor = #0xC8FFE4FF;
            C.DrawTextClipped("OWNED");
        } else {
            C.OrgX = int(X);
            C.OrgY = int(Y);
            C.ClipX = W;
            C.ClipY = H;
            C.SetPos(W - ownedIconSize - 6, 4);
            C.DrawColor = class'HUD'.default.WhiteColor;
            C.Style = 5;
            C.DrawTileClipped(Texture'InventoryCheckedIcon', ownedIconSize, ownedIconSize, 0, 0, 64, 64);
            C.Style = 1;
        }
    }

    C.OrgX = int(X - 1);
    C.OrgY = int(Y - 1);
    C.ClipX = W + 2;
    C.ClipY = H + 2;
    C.SetPos( 0, 0 );
    if( bSelected || bPending )
    {
        C.DrawColor.R = 255;
        C.DrawColor.G = 205;
        C.DrawColor.B = 50;
        C.DrawColor.A = 255;
    }
    else if (bOwned)
    {
        C.DrawColor = #0x2D8D6BFF;
    }
    else
    {
        C.DrawColor.R = 20;
        C.DrawColor.G = 30;
        C.DrawColor.B = 40;
        C.DrawColor.A = 255;
    }
    C.DrawBox( C, W, H );

    C.OrgX = 0;
    C.OrgY = 0;
    C.ClipX = oldClipX;
    C.ClipY = oldClipY;
}

private function CacheCategory( string categoryName )
{
    local int i;

    for( i = 0; i < CRI.Categories.Length; ++ i )
    {
        if( CRI.Categories[i].Name ~= categoryName )
        {
            CRI.Categories[i].CachedItems = CRI.Items;
            break;
        }
    }
}

private function bool LoadCachedCategory( string categoryName )
{
    local int i;

    for( i = 0; i < CRI.Categories.Length; ++ i )
    {
        if( CRI.Categories[i].Name ~= categoryName )
        {
            if( CRI.Categories[i].CachedItems.Length == 0 )
                return false;

            CRI.Items = CRI.Categories[i].CachedItems;
            return true;
        }
    }
    return false;
}

#include classes/BTColorHashUtil.uci

defaultproperties
{
    WinWidth=0.600000
    WinHeight=1.000000
    WinLeft=0.100000
    WinTop=0.100000

    lastSelectedItemIndex=-1

    Begin Object class=GUIImage name=oStats
        bScaleToParent=True
        bBoundToParent=True
        WinWidth=0.7
        WinHeight=0.025
        WinLeft=0.0
        WinTop=0.01
        ImageColor=(R=255,G=255,B=255,A=128)
        ImageRenderStyle=MSTY_Alpha
        ImageStyle=ISTY_Stretched
    End object
    Stats=oStats

    Begin Object class=BTGUI_CurrencyDisplay name=oCurrencyDisplay
        WinWidth=0.20
        WinHeight=0.045
        WinLeft=0.535
        WinTop=0.90
        bAlignRight=true
    End Object
    CurrencyDisplay=oCurrencyDisplay

    Begin Object class=BTGUI_PreviewCanvas name=oItemsBackground
        Caption="EXCHANGE ITEMS"
        WinWidth=0.52
        WinHeight=0.94
        WinLeft=0.23
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.05
    End Object
    sb_ItemsBackground=oItemsBackground

    begin object class=BTStore_ItemsImageListBox name=oItemsListBox
        WinWidth=0.49
        WinHeight=0.765
        WinLeft=0.245
        WinTop=0.125
        bVisibleWhenEmpty=true
        bScaleToParent=true
        bBoundToParent=true
        CellStyle=Cell_FixedCount
        NoVisibleCols=3
        NoVisibleRows=4
        HorzBorder=4
        VertBorder=5
    end object
    lb_ItemsListBox=oitemsListBox

    Begin Object Class=GUILabel Name=oSearchLabel
        Caption="Search"
        TextColor=(R=218,G=231,B=244,A=255)
        TextFont="UT2SmallFont"
        WinWidth=0.060
        WinHeight=0.045
        WinLeft=0.245
        WinTop=0.065
        bBoundToParent=true
        bScaleToParent=true
    End Object
    SearchLabel=oSearchLabel

    Begin Object Class=GUIEditBox Name=oItemsSearchBox
        StyleName="BTEditBox"
        BorderOffsets(0)=8
        BorderOffsets(1)=3
        BorderOffsets(2)=6
        BorderOffsets(3)=3
        Hint="Search exchange items by name"
        WinWidth=0.425
        WinHeight=0.045
        WinLeft=0.310
        WinTop=0.065
        bBoundToParent=true
        bScaleToParent=true
    End Object
    ItemsSearchBox=oItemsSearchBox

    Begin Object Class=GUILabel Name=oItemsCountLabel
        Caption="0 / 0 ITEMS"
        TextColor=(R=218,G=231,B=244,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Left
        WinWidth=0.36
        WinHeight=0.045
        WinLeft=0.245
        WinTop=0.90
        bBoundToParent=true
        bScaleToParent=true
    End Object
    ItemsCountLabel=oItemsCountLabel

    Begin Object class=BTGUI_PreviewCanvas name=oCategoriesBackground
        Caption="CATEGORIES"
        WinHeight=0.94
        WinLeft=0.0
        WinTop=0.01
        WinWidth=0.22
        bBoundToParent=true
        bScaleToParent=true
    End Object
    sb_CategoriesBackground=oCategoriesBackground

    Begin Object class=BTGUI_CategoryTreeListBox name=oCategoriesListBox
        WinWidth=0.20
        WinHeight=0.80
        WinLeft=0.01
        WinTop=0.07
        OnClick=InternalOnCategoryClicked
    End Object
    CategoriesListBox=oCategoriesListBox

    Begin Object class=BTGUI_PreviewCanvas name=render
        Caption="ITEM DETAILS"
        WinHeight=0.94
        WinLeft=0.76
        WinTop=0.01
        WinWidth=0.23
        bBoundToParent=true
        bScaleToParent=true
    End Object
    sb_ItemBackground=render

    Begin Object class=GUIImage name=oItemImage
        bScaleToParent=True
        bBoundToParent=True
        WinHeight=0.23
        WinLeft=0.78
        WinTop=0.09
        WinWidth=0.19
        ImageColor=(R=255,G=255,B=255,A=128)
        ImageRenderStyle=MSTY_Alpha
        ImageStyle=ISTY_Stretched
        OnDraw=InternalOnDraw
    End Object
    i_ItemIcon=oItemImage

    Begin Object Class=GUIScrollTextBox Name=Desc
        WinHeight=0.42
        WinLeft=0.775
        WinTop=0.35
        WinWidth=0.20
        bBoundToParent=true
        bScaleToParent=true
        bNoTeletype=true
        bVisibleWhenEmpty=true
    End Object
    eb_ItemDescription=Desc

    Begin Object Class=GUIButton Name=oRedeemKey
        Caption="Redeem a Key"
        StyleName="BTButton"
        WinLeft=0.77
        WinTop=0.78
        WinWidth=0.21
        WinHeight=0.055
        OnClick=InternalOnClick
        Hint="Redeem a BestTimes key"
    End Object
    b_RedeemKey=oRedeemKey

    begin object Class=GUIButton Name=oDonate
        Caption="Donate"
        StyleName="BTButton"
        WinLeft=0.88
        WinTop=0.855
        WinWidth=0.10
        WinHeight=0.06
        OnClick=InternalOnClick
        Hint="Here you can donate to the admins who are working vigorously to update and add new things to the store to show appreciation for all the new things the server has. You can also make requests for personal items if you have made a donation. ÿIf you want to donate make sure you ALERT an admin who can verify it."
    end object
    b_Donate=oDonate

    begin object Class=GUIButton Name=oBuy
        Caption="Buy"
        StyleName="BTButton"
        WinLeft=0.77
        WinTop=0.855
        WinWidth=0.10
        WinHeight=0.06
        OnClick=InternalOnClick
        Hint="Buy the selected item"
    end object
    b_Buy=oBuy
}

