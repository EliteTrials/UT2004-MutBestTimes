//=============================================================================
// Copyright 2011-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_Store extends BTGUI_TabBase
    dependson(BTGUI_ItemCard);

var automated BTGUI_CurrencyDisplay CurrencyDisplay;
var automated GUIVertImageListBox lb_ItemsListBox;
var automated GUIButton b_Buy, b_RedeemKey;
var automated GUIImage i_ItemIcon;
var automated BTGUI_SectionPanel sb_ItemsBackground, sb_ItemBackground, sb_CategoriesBackground;
var automated BTGUI_WrappedScrollTextBox eb_ItemDescription;
var automated BTGUI_CategoryTreeListBox CategoriesListBox;
var automated GUILabel ItemsCountLabel;
var automated GUIEditBox ItemsSearchBox;

var() protected editinline BTClient_ClientReplication CRI;

var private automated BTGUI_PawnPreviewComponent PawnPreview;
var private automated GUILabel EmptyItemsLabel, PreviewTitle;
var private int PreviewItemIndex, HoveredStoreItemIndex;
var private float PreviewRequestAt, StoreHoverStartedAt;

event Free()
{
    ReleaseStorePanel();
    super.Free();
}

private function ReleaseStorePanel()
{
    if (CRI != none) {
        CRI.OnStoreItemReceived = none;
        CRI.OnStoreItemsCompleted = none;
        CRI.OnStoreCategoriesCompleted = none;
        CRI.OnStoreItemsStarted = none;
    }
    if (PawnPreview != none) {
        PawnPreview.DestroyPawn3D();
    }
    PreviewItemIndex = -1;
    CRI = none;
}

function PostInitPanel()
{
    ApplyButtonStyle(b_Buy);
    ApplyButtonStyle(b_RedeemKey);

    class'BTStaticUtils'.static.ApplyCompactScrollBar(
        lb_ItemsListBox.MyScrollBar,
        Controller
    );
    class'BTStaticUtils'.static.ApplyCompactScrollBar(
        CategoriesListBox.MyScrollBar,
        Controller
    );
    class'BTStaticUtils'.static.ApplyCompactScrollBar(
        eb_ItemDescription.MyScrollBar,
        Controller
    );
}

private function ApplyButtonStyle(GUIButton button)
{
    button.Style = Controller.GetStyle(button.StyleName, button.FontScale);
}

function ShowPanel(bool bShow)
{
    super.ShowPanel(bShow);

    if (!bShow) {
        ReleaseStorePanel();
        return;
    }
    if (CRI == none) {
        CRI = class'BTClient_ClientReplication'.static.GetRep(PlayerOwner());
        if (CRI == none) {
            return;
        }
    }

    PawnPreview.InitPawn3D();
    CurrencyDisplay.CRI = CRI;
    CRI.ServerRequestPlayerCurrency();

    CRI.OnStoreItemReceived = InternalOnStoreItemReceived;
    CRI.OnStoreItemsCompleted = LoadComplete;
    CRI.OnStoreCategoriesCompleted = BuildCategoriesList;
    CRI.OnStoreItemsStarted = UpdateItemsCount;
    BuildCategoriesList();
    LoadData();
}

protected function LoadData()
{
    local string storeFilter;

    storeFilter = class'BTClient_Config'.static.FindSavedData().StoreFilter;
    if (storeFilter == "") {
        storeFilter = "Other";
    }

    if (!CRI.bStoreItemsPending && !(CRI.StoreItemsCategory ~= storeFilter)) {
        lb_ItemsListBox.List.Clear();
        PreviewItemIndex = -1;
    }

    CRI.SelectStoreCategory(storeFilter);
    RefreshItemsList();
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

private function BuildCategoriesList()
{
    local int i, selectedCategoryIndex;

    if (!CRI.bReceivedCategories || CategoriesListBox.List.Elements.Length > 0) {
        return;
    }

    for (i = CRI.Categories.Length - 1; i >= 0; --i) {
        CategoriesListBox.List.AddItem("   "$CRI.Categories[i].Name, CRI.Categories[i].Name,, true);
    }
    selectedCategoryIndex = CategoriesListBox.List.FindIndexByValue(CRI.StoreItemsCategory, true);
    if (selectedCategoryIndex >= 0) {
        CategoriesListBox.List.SetIndex(selectedCategoryIndex);
    }
}

protected function LoadComplete()
{
    local GUIVertImageList list;

    list = lb_ItemsListBox.List;
    if (list.ItemCount == 0) {
        ShowEmptyItemDetails();
    } else if (list.GetItem() < 0) {
        list.SetIndex(0);
    }
    UpdateItemsCount();
}

protected function RefreshItemsList()
{
    local int i, selectedItem;
    local GUIVertImageList list;

    list = lb_ItemsListBox.List;
    selectedItem = list.GetItem();
    list.Clear();
    for (i = 0; i < CRI.Items.Length; ++i) {
        if (MatchesItemSearch(i)) {
            list.Add(Texture'itemChecked', i, 0);
        }
    }

    if (list.ItemCount > 0) {
        list.SetIndex(Max(0, list.FindItem(selectedItem)));
        PreviewItemIndex = -1;
    } else {
        ShowEmptyItemDetails();
    }
    UpdateItemsCount();
}

private function ShowEmptyItemDetails()
{
    PreviewItemIndex = -1;
    PawnPreview.ClearPlayerItem();
    PawnPreview.SetVisibility(true);
    i_ItemIcon.SetVisibility(false);
    PreviewTitle.Caption = "";
    eb_ItemDescription.SetContent("");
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
    local int visibleCount;

    visibleCount = lb_ItemsListBox.List.ItemCount;
    EmptyItemsLabel.SetVisibility(visibleCount == 0);
    if (CRI.bStoreItemsPending) {
        EmptyItemsLabel.Caption = "Loading exchange items...";
        if (CRI.StoreItemsTotal > 0) {
            ItemsCountLabel.Caption = "LOADING" @ CRI.Items.Length @ "/" @ CRI.StoreItemsTotal @ "ITEMS";
        } else {
            ItemsCountLabel.Caption = "LOADING ITEMS...";
        }
    } else {
        ItemsCountLabel.Caption = visibleCount @ "/" @ CRI.StoreItemsTotal @ "ITEMS";
        if (ItemsSearchBox.GetText() != "") {
            EmptyItemsLabel.Caption = "No items match your search.";
        } else {
            EmptyItemsLabel.Caption = "No items in this category.";
        }
    }
}

function InternalOnFilterChanged(GUIComponent sender)
{
    if (CRI != none) {
        RefreshItemsList();
    }
}

function bool InternalOnCategoryClicked( GUIComponent sender )
{
    local BTClient_Config options;
    local string categoryName;

    if (CRI == none) {
        return true;
    }
    if (CRI.bStoreItemsPending) {
        CategoriesListBox.SelectCategory(CRI.StoreItemsCategory);
        return true;
    }
    options = class'BTClient_Config'.static.FindSavedData();
    categoryName = CategoriesListBox.List.GetValue();
    if (categoryName == "" || categoryName ~= CRI.StoreItemsCategory)
    {
        return true;
    }

    options.StoreFilter = categoryName;
    options.SaveConfig();
    LoadData();
    return true;
}

function InitComponent( GUIController MyController, GUIComponent MyOwner )
{
    super.InitComponent( MyController, MyOwner );
    HoveredStoreItemIndex = -1;
    ItemsSearchBox.OnChange = InternalOnFilterChanged;
    lb_ItemsListBox.ContextMenu.OnSelect = InternalOnSelect;
    lb_ItemsListBox.List.OnClick = OnPingListClick;
    lb_ItemsListBox.List.OnDrawItem = InternalOnDrawItem;
    lb_ItemsListBox.List.OnRightClick = InternalOnListRightClick;
    lb_ItemsListBox.List.bAllowEmptyItems = true;
    lb_ItemsListBox.List.bDrawSelectionBorder = false;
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
    return Controller.ShiftPressed || BuySelectedItem();
}

function InternalOnSelect( GUIContextMenu sender, int clickIndex )
{
    switch( clickIndex )
    {
        case 0:
            BuySelectedItem();
            break;
        case 1:
            PingSelection(lb_ItemsListBox.List);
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
                return false;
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
        return Controller.ShiftPressed || BuySelectedItem();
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

private function int GetPreviewItemIndex()
{
    local GUIVertImageList list;
    local int row;

    list = lb_ItemsListBox.List;
    if (Controller.ActivePage == PageOwner && list.ItemWidth > 0.0 && list.ItemHeight > 0.0
        && list.IsInClientBounds()) {
        row = list.CalculateIndex(true);
        if (row >= 0 && row < list.Elements.Length) {
            return list.Elements[row].Item;
        }
    }

    return list.GetItem();
}

private function bool LayoutStoreSections(Canvas C)
{
    local float x, y, width, height, gap, searchHeight, footerTop, listBottom;
    local float listInsetX, listInsetY, countHeight, currencyWidth, currencyLeft;
    local float previewBottom, buyHeight, redeemHeight, iconWidth, iconHeight;

    gap = 6.0;
    sb_CategoriesBackground.ContentBounds(x, y, width, height);
    CategoriesListBox.SetPosition(x, y, width, height, true);

    sb_ItemsBackground.ContentBounds(x, y, width, height);
    searchHeight = ItemsSearchBox.ActualHeight();
    countHeight = ItemsCountLabel.ActualHeight();
    ItemsSearchBox.SetPosition(x, y, width, searchHeight, true);
    footerTop = y + height - countHeight;
    listBottom = FMin(y + height, footerTop - gap);
    listInsetX = lb_ItemsListBox.HorzBorder * 0.5;
    listInsetY = lb_ItemsListBox.VertBorder * 0.5;
    lb_ItemsListBox.SetPosition(x - listInsetX, y + searchHeight + gap - listInsetY,
        width + 2.0*listInsetX,
        FMax(0.0, listBottom - y - searchHeight - gap) + 2.0*listInsetY, true);
    EmptyItemsLabel.SetPosition(x, y + searchHeight + gap, width,
        FMax(0.0, listBottom - y - searchHeight - gap), true);

    currencyWidth = CurrencyDisplay.ActualWidth();
    currencyLeft = x + width - currencyWidth;
    ItemsCountLabel.SetPosition(x, footerTop, FMax(0.0, currencyLeft - gap - x), countHeight, true);
    CurrencyDisplay.SetPosition(currencyLeft, footerTop, currencyWidth, countHeight, true);

    sb_ItemBackground.ContentBounds(x, y, width, height);
    iconWidth = i_ItemIcon.ActualWidth();
    iconHeight = i_ItemIcon.ActualHeight();
    PawnPreview.SetPosition(x, y, width, FMin(PawnPreview.ActualHeight(), height), true);
    i_ItemIcon.SetPosition(x + (width - iconWidth)*0.5, i_ItemIcon.ActualTop(), iconWidth, iconHeight, true);
    PreviewTitle.SetPosition(x, PreviewTitle.ActualTop(), width, PreviewTitle.ActualHeight(), true);
    eb_ItemDescription.SetPosition(x, eb_ItemDescription.ActualTop(), width, eb_ItemDescription.ActualHeight(), true);

    buyHeight = b_Buy.ActualHeight();
    redeemHeight = b_RedeemKey.ActualHeight();
    previewBottom = y + height;
    b_RedeemKey.SetPosition(x, previewBottom - redeemHeight, width, redeemHeight, true);
    b_Buy.SetPosition(x, previewBottom - redeemHeight - gap - buyHeight, width, buyHeight, true);
    return false;
}

private function bool InternalOnPreviewPreDraw(Canvas C)
{
    local GUIVertImageList list;
    local int itemIndex;
    local int hoverPosition, hoveredItem;
    local float now;

    LayoutStoreSections(C);
    if (CRI == none || !bVisible) {
        return false;
    }
    list = lb_ItemsListBox.List;
    hoveredItem = -1;
    if (list.IsInClientBounds() && list.ItemsPerPage > 0) {
        hoverPosition = list.CalculateIndex(true);
        if (hoverPosition >= 0 && hoverPosition < list.Elements.Length) {
            hoveredItem = list.Elements[hoverPosition].Item;
        }
    }
    if (hoveredItem != HoveredStoreItemIndex) {
        HoveredStoreItemIndex = hoveredItem;
        StoreHoverStartedAt = PlayerOwner().Level.TimeSeconds;
    }
    itemIndex = GetPreviewItemIndex();
    if (itemIndex < 0 || itemIndex >= CRI.Items.Length) {
        if (PreviewItemIndex != -1) {
            ShowEmptyItemDetails();
        }
        return false;
    }

    now = PlayerOwner().Level.TimeSeconds;
    if (PreviewItemIndex != itemIndex) {
        PreviewItemIndex = itemIndex;
        PreviewRequestAt = now + 0.15;
        UpdateItemPreview(itemIndex);
    } else if (CRI.Items[itemIndex].bSync) {
        UpdateItemPreview(itemIndex);
    }

    if (now >= PreviewRequestAt && !CRI.Items[itemIndex].bHasMeta && !CRI.Items[itemIndex].bMetaRequested) {
        RequestItemMeta(itemIndex);
    }
    return false;
}

private function UpdateItemPreview(int itemIndex)
{
    local BTClient_ClientReplication.sPlayerItemClient previewItem;
    local bool bHasModel;
    local string description;

    CRI.Items[itemIndex].bSync = false;
    PreviewTitle.Caption = CRI.Items[itemIndex].Name;
    i_ItemIcon.Image = CRI.Items[itemIndex].IconTexture;

    if (CRI.Items[itemIndex].bHasMeta) {
        previewItem.Id = CRI.Items[itemIndex].Id;
        previewItem.Name = CRI.Items[itemIndex].Name;
        previewItem.IconTexture = CRI.Items[itemIndex].IconTexture;
        previewItem.ItemClass = CRI.Items[itemIndex].ItemClass;
        previewItem.ItemType = CRI.Items[itemIndex].ItemType;
        previewItem.PreviewOverlay = CRI.Items[itemIndex].PreviewOverlay;
        bHasModel = PawnPreview.ApplyPlayerItem(previewItem);
        description = CRI.Items[itemIndex].Desc;
    } else {
        PawnPreview.ClearPlayerItem();
        description = "Loading item details...";
    }

    i_ItemIcon.SetVisibility(!bHasModel && i_ItemIcon.Image != none);
    PawnPreview.SetVisibility(!i_ItemIcon.bVisible);
    eb_ItemDescription.SetContent(description);
}

private function RequestItemMeta(int itemIndex)
{
    CRI.Items[itemIndex].bMetaRequested = true;
    PlayerOwner().ConsoleCommand("Mutate BTClient_RequestStoreItemMeta" @ CRI.Items[itemIndex].ID);
}

function InternalOnDrawItem(Canvas C, int item, float X, float Y, float W, float H, bool bSelected, bool bPending)
{
    local BTGUI_ItemCard.ItemCardContent card;
    local BTClient_ClientReplication.sStoreItemClient storeItem;
    local GUIVertImageList list;
    local int itemIndex, rarity;
    local bool bHovered;
    local float hoverAge;

    list = lb_ItemsListBox.List;
    if (CRI == none || item < 0 || item >= list.Elements.Length) {
        return;
    }
    itemIndex = list.Elements[item].Item;
    if (itemIndex < 0 || itemIndex >= CRI.Items.Length) {
        return;
    }
    bHovered = (itemIndex == HoveredStoreItemIndex);
    hoverAge = PlayerOwner().Level.TimeSeconds - StoreHoverStartedAt;

    storeItem = CRI.Items[itemIndex];
    rarity = Clamp(storeItem.Rarity, 0, 6);
    card.Title = storeItem.Name;
    card.Icon = storeItem.IconTexture;
    card.Subtitle = string(class'BTGUI_PlayerInventory'.default.RarityTitle[rarity]);
    card.SubtitleTint = class'BTGUI_PlayerInventory'.default.RarityColor[rarity];
    card.bMarked = storeItem.bOwned;
    if (card.bMarked) {
        card.Status = "Owned";
        card.StatusTint = #0x82E9BCFF;
    } else {
        switch (storeItem.Access) {
            case 0:
                card.Status = class'BTClient_Interaction'.static.Decimal(storeItem.Cost) @ "LC";
                card.StatusTint = #0xE6CD8CFF;
                break;
            case 1:
                card.Status = "Free";
                card.StatusTint = #0x82E9BCFF;
                break;
            case 2:
                card.Status = "Admin";
                break;
            case 3:
                card.Status = "Premium";
                break;
            case 4:
                card.Status = "Private";
                break;
            case 5:
                card.Status = "Vaulted";
                break;
            case 6:
                card.Status = "Drop";
                break;
            default:
                card.Status = "Unavailable";
                break;
        }
    }

    class'BTGUI_ItemCard'.static.Draw(C, list, item, X, Y, W, H, bSelected || bPending, card, bHovered, hoverAge);
}

#include classes/BTColorHashUtil.uci

function string GetChatPing(GUIComponent target, int index)
{
    if (target == lb_ItemsListBox.List && CRI != none && index >= 0 && index < CRI.Items.Length) {
        return "[Liandri Exchange]" @ CRI.Items[index].Name @ "-" @ CRI.Items[index].Cost @ "LC";
    }
    return "";
}

defaultproperties
{
    WinWidth=0.700000
    WinHeight=1.000000
    WinLeft=0.100000
    WinTop=0.100000
    PreviewItemIndex=-1
    OnPreDraw=InternalOnPreviewPreDraw

    Begin Object Class=BTGUI_SectionPanel Name=oCategoriesBackground
        Caption="CATEGORIES"
        WinHeight=0.983
        WinLeft=0.0
        WinTop=0.01
        WinWidth=0.18
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.05
    End Object
    sb_CategoriesBackground=oCategoriesBackground

    Begin Object Class=BTGUI_CategoryTreeListBox Name=oCategoriesListBox
        WinWidth=0.16
        WinHeight=0.825
        WinLeft=0.01
        WinTop=0.065
        bBoundToParent=true
        bScaleToParent=true
        OnClick=InternalOnCategoryClicked
    End Object
    CategoriesListBox=oCategoriesListBox

    Begin Object Class=BTGUI_SectionPanel Name=oItemsBackground
        Caption="EXCHANGE ITEMS"
        WinWidth=0.505
        WinHeight=0.983
        WinLeft=0.19
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.05
    End Object
    sb_ItemsBackground=oItemsBackground

    Begin Object Class=BTStore_ItemsImageListBox Name=oItemsListBox
        WinWidth=0.475
        WinHeight=0.745
        WinLeft=0.205
        WinTop=0.125
        bScaleToParent=true
        bBoundToParent=true
        StyleName="NoBackground"
        CellStyle=Cell_FixedCount
        NoVisibleCols=3
        NoVisibleRows=3
        HorzBorder=1
        VertBorder=2
    End Object
    lb_ItemsListBox=oItemsListBox

    Begin Object Class=BTGUI_SearchEditBox Name=oItemsSearchBox
        StyleName="BTEditBox"
        BorderOffsets(0)=8
        BorderOffsets(1)=3
        BorderOffsets(2)=6
        BorderOffsets(3)=3
        Hint="Search items in this category"
        WinWidth=0.475
        WinHeight=0.045
        WinLeft=0.205
        WinTop=0.065
        bBoundToParent=true
        bScaleToParent=true
    End Object
    ItemsSearchBox=oItemsSearchBox

    Begin Object Class=GUILabel Name=oEmptyItemsLabel
        TextColor=(R=174,G=198,B=218,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Center
        WinLeft=0.205
        WinTop=0.450
        WinWidth=0.475
        WinHeight=0.05
        bBoundToParent=true
        bScaleToParent=true
        bAcceptsInput=false
    End Object
    EmptyItemsLabel=oEmptyItemsLabel

    Begin Object Class=GUILabel Name=oItemsCountLabel
        Caption="0 / 0 ITEMS"
        TextColor=(R=218,G=231,B=244,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Left
        WinWidth=0.275
        WinHeight=0.045
        WinLeft=0.205
        WinTop=0.90
        bBoundToParent=true
        bScaleToParent=true
    End Object
    ItemsCountLabel=oItemsCountLabel

    Begin Object Class=BTGUI_CurrencyDisplay Name=oCurrencyDisplay
        WinWidth=0.195
        WinHeight=0.045
        WinLeft=0.485
        WinTop=0.90
        bBoundToParent=true
        bScaleToParent=true
        bAlignRight=true
    End Object
    CurrencyDisplay=oCurrencyDisplay

    Begin Object Class=BTGUI_SectionPanel Name=oItemBackground
        Caption="PREVIEW"
        WinHeight=0.983
        WinLeft=0.705
        WinTop=0.01
        WinWidth=0.295
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.05
    End Object
    sb_ItemBackground=oItemBackground

    Begin Object Class=BTGUI_PawnPreviewComponent Name=oPawnPreview
        WinWidth=0.295
        WinHeight=0.535
        WinLeft=0.705
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
        bAcceptsInput=false
    End Object
    PawnPreview=oPawnPreview

    Begin Object Class=GUIImage Name=oItemImage
        WinLeft=0.795
        WinTop=0.155
        WinWidth=0.115
        WinHeight=0.25
        bBoundToParent=true
        bScaleToParent=true
        ImageStyle=ISTY_Scaled
        ImageRenderStyle=MSTY_Alpha
        bAcceptsInput=false
    End Object
    i_ItemIcon=oItemImage

    Begin Object Class=GUILabel Name=oPreviewTitle
        TextColor=(R=237,G=245,B=252,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Left
        WinLeft=0.720
        WinTop=0.550
        WinWidth=0.265
        WinHeight=0.040
        bBoundToParent=true
        bScaleToParent=true
        bAcceptsInput=false
    End Object
    PreviewTitle=oPreviewTitle

    Begin Object Class=BTGUI_WrappedScrollTextBox Name=oItemDescription
        StyleName="NoBackground"
        WinHeight=0.19
        WinLeft=0.720
        WinTop=0.594
        WinWidth=0.265
        bBoundToParent=true
        bScaleToParent=true
        bNoTeletype=true
    End Object
    eb_ItemDescription=oItemDescription

    Begin Object Class=GUIButton Name=oBuy
        Caption="Buy"
        StyleName="BTSecondaryButton"
        WinLeft=0.720
        WinTop=0.828
        WinWidth=0.265
        WinHeight=0.047
        bBoundToParent=true
        bScaleToParent=true
        OnClick=InternalOnClick
        Hint="Buy the selected item"
    End Object
    b_Buy=oBuy

    Begin Object Class=GUIButton Name=oRedeemKey
        Caption="Redeem a Key"
        StyleName="BTButton"
        WinLeft=0.720
        WinTop=0.887
        WinWidth=0.265
        WinHeight=0.047
        bBoundToParent=true
        bScaleToParent=true
        OnClick=InternalOnClick
        Hint="Redeem a BestTimes key"
    End Object
    b_RedeemKey=oRedeemKey
}
