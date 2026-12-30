//=============================================================================
// Copyright 2011-2026 Eliot Van Uytfanghe. All Rights Reserved.
//=============================================================================
class BTGUI_PlayerInventory extends BTGUI_StatsTab
    dependson(BTClient_ClientReplication)
    dependson(BTGUI_ItemCard);

#exec texture import name=itemBackground file="Resources/itemBg.tga" mips=off DXT=1 LODSet=5
#exec texture import name=itemBar file="Resources/itemBar.tga" mips=off DXT=1 LODSet=5
#exec texture import name=itemUnChecked file="Resources/itemUnChecked.tga" mips=off DXT=1 LODSet=5
#exec texture import name=itemChecked file="Resources/itemChecked.tga" mips=off DXT=1 LODSet=5
#exec texture import name=InventoryCheckedIcon file="Resources/InventoryCheckedIcon.tga" mips=off DXT=5 LODSet=5 ALPHA=1
#exec texture import name=InventoryInactiveIcon file="Resources/InventoryInactiveIcon.tga" mips=off DXT=5 LODSet=5 ALPHA=1

struct LockerSlot
{
    var string Key, Caption;
    var int EquippedItem, OwnedCount;
};

var automated BTGUI_SectionPanel ItemsBackground, PreviewCanvas;
var automated BTGUI_PlayerItemsListBox ItemsListBox;
var automated BTGUI_PawnPreviewComponent PawnPreview;
var automated BTGUI_PreferredColorButton b_ColorDialog;
var automated BTGUI_PreferredColorDisplay PreferredColorDisplay;
var automated BTGUI_CurrencyDisplay CurrencyDisplay;
var automated GUILabel ItemsCountLabel;
var automated GUIEditBox ItemsSearchBox;

var private automated GUIButton LockerButton, AllItemsButton, UnequipButton, TransferCreditsButton;
var private automated GUILabel EmptyItemsLabel, PreviewTitle;
var private automated BTGUI_WrappedScrollTextBox PreviewDetails;
var private automated GUIImage PreviewIcon;
var private array<LockerSlot> Slots;
var private int HoveredItemId;
var private float InventoryHoverStartedAt;
var private bool bShowingLocker, bRowsDirty, bRebuildingRows, bPreviewingLoadout, bOpeningItemMenu;
var private string BrowseSlotKey, SelectedSlotKey, PreviewItemId;

var() const Color RarityColor[7];
var() const name RarityTitle[7];

function InitComponent(GUIController inController, GUIComponent inOwner)
{
    super.InitComponent(inController, inOwner);
    ItemsListBox.List.OnDrawItem = InternalOnDrawItem;
    ItemsListBox.List.OnClick = InternalOnListClick;
    ItemsListBox.OnRightClick = InternalOnItemRightClick;
    ItemsListBox.List.OnRightClick = InternalOnItemRightClick;
    ItemsListBox.List.OnKeyEvent = InternalOnListKeyEvent;
    ItemsListBox.List.OnChange = InternalOnListChange;
    ItemsListBox.List.OnTrack = InternalOnListTrack;
    ItemsListBox.List.bHotTrack = true;
    ItemsListBox.List.bDrawSelectionBorder = false;
    ItemsListBox.ContextMenu.OnOpen = InternalOnOpenItemMenu;
    ItemsListBox.ContextMenu.OnSelect = InternalOnSelect;
    ItemsSearchBox.OnChange = InternalOnFilterChanged;
    HoveredItemId = -1;
    class'BTStaticUtils'.static.ApplyCompactScrollBars(ItemsListBox, inController);
    PreviewDetails.MyScrollText.bNoTeletype = true;
}

function ShowPanel(bool bShow)
{
    super.ShowPanel(bShow);

    if (bShow) {
        PawnPreview.InitPawn3D();
        OpenPage(true);
        if (CRI != none) {
            CurrencyDisplay.CRI = CRI;
            CRI.ServerRequestPlayerCurrency();

            CRI.OnPlayerItemReceived = OnItemChanged;
            CRI.OnPlayerItemRemoved = OnItemChanged;
            CRI.OnPlayerItemUpdated = OnItemChanged;
            CRI.OnPlayerItemsTransferChanged = OnTransferChanged;

            if (!CRI.bItemsTransferComplete && !CRI.bPlayerItemsRequestStarted) {
                CRI.bPlayerItemsRequestStarted = true;
                CRI.ServerRequestPlayerItems();
            }
        }
    } else {
        ReleaseInventoryPanel();
    }
}

event Free()
{
    ReleaseInventoryPanel();
    super.Free();
}

private function ReleaseInventoryPanel()
{
    if (CRI != none) {
        CRI.OnPlayerItemReceived = none;
        CRI.OnPlayerItemRemoved = none;
        CRI.OnPlayerItemUpdated = none;
        CRI.OnPlayerItemsTransferChanged = none;
    }
    PreviewItemId = "";
    if (PawnPreview != none) {
        PawnPreview.DestroyPawn3D();
    }
}

private function OnItemChanged(int index)
{
    // Removal is announced before the replication class shifts its array.
    bRowsDirty = true;
}

private function OnTransferChanged()
{
    bRowsDirty = true;
}

private function bool InternalOnPreDraw(Canvas C)
{
    local GUIVertImageList list;
    local int hoverPosition, hoveredItem;

    if (bRowsDirty) {
        RebuildRows();
    }
    LayoutInventorySections(C);
    list = ItemsListBox.List;
    hoveredItem = -1;
    if (list.IsInClientBounds() && list.ItemsPerPage > 0) {
        hoverPosition = list.CalculateIndex(true);
        if (hoverPosition >= 0 && hoverPosition < list.Elements.Length) {
            hoveredItem = list.Elements[hoverPosition].Item;
        }
    }
    if (hoveredItem != HoveredItemId) {
        HoveredItemId = hoveredItem;
        InventoryHoverStartedAt = PlayerOwner().Level.TimeSeconds;
    }
    if (bShowingLocker) {
        UpdateLockerPreview();
    }
    return false;
}

private function bool LayoutInventorySections(Canvas C)
{
    local float x, y, width, height, gap, listTop, listBottom, rowTop, countHeight;
    local float listInsetX, listInsetY, buttonHeight, buttonWidth, lockerWidth, transferWidth;
    local float searchLeft, searchWidth, unequipHeight, iconWidth, iconHeight, previewBottom;

    gap = 6.0;
    ItemsBackground.ContentBounds(x, y, width, height);
    buttonHeight = AllItemsButton.ActualHeight();
    buttonWidth = AllItemsButton.ActualWidth();
    lockerWidth = LockerButton.ActualWidth();
    transferWidth = TransferCreditsButton.ActualWidth();
    if (bShowingLocker) {
        AllItemsButton.SetPosition(x, y, buttonWidth, buttonHeight, true);
        TransferCreditsButton.SetPosition(x + width - transferWidth, y, transferWidth, buttonHeight, true);
    } else {
        LockerButton.SetPosition(x, y, lockerWidth, buttonHeight, true);
        if (BrowseSlotKey != "") {
            AllItemsButton.SetPosition(x + lockerWidth + gap, y, buttonWidth, buttonHeight, true);
            searchLeft = x + lockerWidth + buttonWidth + 2.0*gap;
            searchWidth = FMax(0.0, x + width - searchLeft);
        } else {
            searchLeft = x + lockerWidth + gap;
            searchWidth = FMax(0.0, x + width - transferWidth - gap - searchLeft);
            TransferCreditsButton.SetPosition(x + width - transferWidth, y, transferWidth, buttonHeight, true);
        }
        ItemsSearchBox.SetPosition(searchLeft, y, searchWidth, ItemsSearchBox.ActualHeight(), true);
    }

    countHeight = ItemsCountLabel.ActualHeight();
    unequipHeight = UnequipButton.ActualHeight();
    previewBottom = y + height;
    UnequipButton.SetPosition(x + (width - UnequipButton.ActualWidth())*0.5,
        previewBottom - unequipHeight, UnequipButton.ActualWidth(), unequipHeight, true);
    rowTop = previewBottom - unequipHeight - gap - countHeight;
    ItemsCountLabel.SetPosition(x, rowTop, width*0.55, countHeight, true);
    CurrencyDisplay.SetPosition(x + width*0.55, rowTop, width*0.45, countHeight, true);
    listTop = y + buttonHeight + gap;
    listBottom = rowTop - gap;
    listInsetX = ItemsListBox.HorzBorder * 0.5;
    listInsetY = ItemsListBox.VertBorder * 0.5;
    ItemsListBox.SetPosition(x - listInsetX, listTop - listInsetY,
        width + 2.0*listInsetX, FMax(0.0, listBottom - listTop) + 2.0*listInsetY, true);
    EmptyItemsLabel.SetPosition(x, listTop, width, FMax(0.0, listBottom - listTop), true);

    PreviewCanvas.ContentBounds(x, y, width, height);
    iconWidth = PreviewIcon.ActualWidth();
    iconHeight = PreviewIcon.ActualHeight();
    PawnPreview.SetPosition(x, y, width, FMin(PawnPreview.ActualHeight(), height), true);
    PreviewIcon.SetPosition(x + (width - iconWidth)*0.5, PreviewIcon.ActualTop(), iconWidth, iconHeight, true);
    PreviewTitle.SetPosition(x, PreviewTitle.ActualTop(), width, PreviewTitle.ActualHeight(), true);
    PreviewDetails.SetPosition(x, PreviewDetails.ActualTop(), width, PreviewDetails.ActualHeight(), true);
    PreferredColorDisplay.SetPosition(x, PreferredColorDisplay.ActualTop(), width,
        PreferredColorDisplay.ActualHeight(), true);
    b_ColorDialog.SetPosition(x, y + height - b_ColorDialog.ActualHeight(), width,
        b_ColorDialog.ActualHeight(), true);
    return false;
}

private function string GetSlotKey(BTClient_ClientReplication.sPlayerItemClient item)
{
    if (item.ItemType == "") {
        return "item:" $ item.Id;
    }
    return "type:" $ item.ItemType;
}

private function string GetSlotCaption(BTClient_ClientReplication.sPlayerItemClient item)
{
    switch (Locs(item.ItemType)) {
        case "":
            return item.Name;
        case "feettrailer":
            return "Foot Trails";
        case "trailer":
            return "Trails";
        case "skin":
            return "Skins";
        case "mod":
            return "Character Mods";
        case "up_mnaf":
            return "MNAF Access";
        case "up_expbonus":
            return "Experience Boosts";
        case "up_curbonus":
            return "Credit Boosts";
        case "up_dropbonus":
            return "Drop Chance Boosts";
        case "perk_dodge":
            return "Dodge Perks";
        case "perk_press":
            return "Objective Perks";
    }
    return item.ItemType;
}

private function int FindSlot(string key)
{
    local int i;

    for (i = 0; i < Slots.Length; ++i) {
        if (Slots[i].Key ~= key) {
            return i;
        }
    }
    return -1;
}

private function BuildSlots()
{
    local int i, slotIndex;
    local string key;

    Slots.Length = 0;
    for (i = 0; i < CRI.PlayerItems.Length; ++i) {
        if (class'BTClient_ClientReplication'.static.IsVaultedItem(CRI.PlayerItems[i].Access)) {
            continue;
        }
        key = GetSlotKey(CRI.PlayerItems[i]);
        slotIndex = FindSlot(key);
        if (slotIndex < 0) {
            slotIndex = Slots.Length;
            Slots.Length = slotIndex + 1;
            Slots[slotIndex].Key = key;
            Slots[slotIndex].Caption = GetSlotCaption(CRI.PlayerItems[i]);
            Slots[slotIndex].EquippedItem = -1;
        }
        ++Slots[slotIndex].OwnedCount;
        if (CRI.PlayerItems[i].bEnabled && Slots[slotIndex].EquippedItem == -1) {
            Slots[slotIndex].EquippedItem = i;
        }
    }
}

private function OpenPage(bool bLocker, optional string slotKey)
{
    bShowingLocker = bLocker;
    BrowseSlotKey = slotKey;
    ItemsListBox.List.bHotTrack = bLocker || slotKey != "";
    bRebuildingRows = true;
    ItemsListBox.List.SetIndex(-1);
    ItemsListBox.List.SetTopItem(0);
    ItemsSearchBox.SetText("");
    bRebuildingRows = false;
    LockerButton.SetVisibility(!bLocker);
    AllItemsButton.SetVisibility(bLocker || slotKey != "");
    AllItemsButton.WinLeft = 0.325;
    if (!bLocker) {
        AllItemsButton.WinLeft = 0.485;
    }
    ItemsSearchBox.SetVisibility(!bLocker);
    TransferCreditsButton.SetVisibility(bLocker || slotKey == "");
    if (slotKey == "") {
        ItemsSearchBox.WinLeft = 0.485;
        ItemsSearchBox.WinWidth = 0.28;
    } else {
        ItemsSearchBox.WinLeft = 0.605;
        ItemsSearchBox.WinWidth = 0.38;
    }
    UnequipButton.SetVisibility(true);
    PreviewItemId = "";
    RebuildRows();
}

private function RebuildRows()
{
    local GUIVertImageList list;
    local int i, row, selectedRow, oldTop, total, equippedSlots, slotIndex;
    local string search;

    if (bRebuildingRows) {
        return;
    }
    bRowsDirty = false;
    bPreviewingLoadout = false;
    bRebuildingRows = true;
    list = ItemsListBox.List;
    oldTop = list.Top;
    selectedRow = -1;
    list.Clear();
    if (CRI != none) {
        BuildSlots();
        if (bShowingLocker) {
            ItemsBackground.Caption = "LOCKER";
            for (i = 0; i < Slots.Length; ++i) {
                list.Add(Texture'itemChecked', i);
                if (Slots[i].Key ~= SelectedSlotKey) {
                    selectedRow = i;
                }
                if (Slots[i].EquippedItem >= 0) {
                    ++equippedSlots;
                }
            }
            ItemsCountLabel.Caption = equippedSlots @ "/" @ Slots.Length @ "SLOTS EQUIPPED";
        } else {
            slotIndex = FindSlot(BrowseSlotKey);
            ItemsBackground.Caption = "ALL ITEMS";
            if (slotIndex >= 0) {
                ItemsBackground.Caption = Caps(Slots[slotIndex].Caption);
            }
            search = Caps(ItemsSearchBox.GetText());
            for (i = 0; i < CRI.PlayerItems.Length; ++i) {
                if (BrowseSlotKey != "" && (class'BTClient_ClientReplication'.static.IsVaultedItem(CRI.PlayerItems[i].Access)
                    || !(GetSlotKey(CRI.PlayerItems[i]) ~= BrowseSlotKey))) {
                    continue;
                }
                ++total;
                if (search == "" || InStr(Caps(CRI.PlayerItems[i].Name), search) >= 0) {
                    row = list.Elements.Length;
                    list.Add(Texture'itemChecked', i);
                    if (CRI.PlayerItems[i].Id ~= PreviewItemId) {
                        selectedRow = row;
                    }
                }
            }
            ItemsCountLabel.Caption = list.Elements.Length @ "/" @ total @ "ITEMS";
        }
    }

    EmptyItemsLabel.SetVisibility(list.Elements.Length == 0);
    if (CRI == none) {
        EmptyItemsLabel.Caption = "Inventory unavailable.";
    } else if (!CRI.bItemsTransferComplete) {
        ItemsCountLabel.Caption = "LOADING INVENTORY";
        if (CRI.PlayerItemsTotal > 0) {
            ItemsCountLabel.Caption = "LOADING" @ CRI.PlayerItems.Length @ "/" @ CRI.PlayerItemsTotal @ "ITEMS";
        }
        EmptyItemsLabel.Caption = "Loading your inventory...";
    } else if (search != "") {
        EmptyItemsLabel.Caption = "No items match your search.";
    } else {
        EmptyItemsLabel.Caption = "No owned items.";
    }

    if (list.Elements.Length > 0) {
        list.SetTopItem(oldTop);
        list.SetIndex(Max(0, selectedRow));
    }
    bRebuildingRows = false;
    InternalOnListChange(list);
}

private function int GetSelectedItem()
{
    return ResolveItem(ItemsListBox.List.GetItem());
}

private function int ResolveItem(int row)
{
    if (CRI == none || row < 0) {
        return -1;
    }
    if (bShowingLocker) {
        if (row >= Slots.Length) {
            return -1;
        }
        row = Slots[row].EquippedItem;
    }
    if (row < 0 || row >= CRI.PlayerItems.Length) {
        return -1;
    }
    return row;
}

private function int GetUnequipItem()
{
    local int index, slotIndex;

    if (!bShowingLocker && BrowseSlotKey != "") {
        slotIndex = FindSlot(BrowseSlotKey);
        if (slotIndex >= 0) {
            return Slots[slotIndex].EquippedItem;
        }
        return -1;
    }
    index = GetSelectedItem();
    if (index >= 0 && CRI.PlayerItems[index].bEnabled && !class'BTClient_ClientReplication'.static.IsVaultedItem(CRI.PlayerItems[index].Access)) {
        return index;
    }
    return -1;
}

private function bool HasEquippedItems()
{
    local int i;

    if (CRI == none) {
        return false;
    }
    for (i = 0; i < CRI.PlayerItems.Length; ++i) {
        if (CRI.PlayerItems[i].bEnabled) {
            return true;
        }
    }
    return false;
}

private function UpdateUnequipButton()
{
    local int itemIndex;

    if (bShowingLocker) {
        UnequipButton.Caption = "Unequip All";
        if (HasEquippedItems()) {
            UnequipButton.EnableMe();
        } else {
            UnequipButton.DisableMe();
        }
        return;
    }

    if (BrowseSlotKey == "") {
        itemIndex = GetSelectedItem();
        if (itemIndex >= 0 && !class'BTClient_ClientReplication'.static.IsVaultedItem(CRI.PlayerItems[itemIndex].Access)) {
            UnequipButton.Caption = Eval(CRI.PlayerItems[itemIndex].bEnabled, "Unequip", "Equip");
            UnequipButton.EnableMe();
        } else {
            UnequipButton.Caption = "Equip";
            UnequipButton.DisableMe();
        }
        return;
    }

    UnequipButton.Caption = "Unequip";
    if (GetUnequipItem() >= 0) {
        UnequipButton.EnableMe();
    } else {
        UnequipButton.DisableMe();
    }
}

private function InternalOnListChange(GUIComponent sender)
{
    if (bRebuildingRows || bRowsDirty) {
        return;
    }
    UpdateUnequipButton();
    if (bShowingLocker) {
        return;
    }

    ShowItemPreview(GetSelectedItem());
}

private function ShowItemPreview(int index)
{
    local string id, description;
    local bool bHasModel;

    bPreviewingLoadout = false;
    if (index < 0) {
        PreviewItemId = "";
        PawnPreview.ClearPlayerItem();
        PawnPreview.SetVisibility(true);
        PreviewIcon.SetVisibility(false);
        PreviewTitle.Caption = "";
        PreviewDetails.SetContent("");
        return;
    }

    id = CRI.PlayerItems[index].Id;
    if (id == PreviewItemId) {
        return;
    }
    PreviewItemId = id;
    bHasModel = PawnPreview.ApplyPlayerItem(CRI.PlayerItems[index]);
    PreviewIcon.Image = CRI.PlayerItems[index].IconTexture;
    PreviewIcon.SetVisibility(!bHasModel && PreviewIcon.Image != none);
    PawnPreview.SetVisibility(!PreviewIcon.bVisible);
    PreviewTitle.Caption = CRI.PlayerItems[index].Name;
    description = CRI.PlayerItems[index].Desc;
    if (!bHasModel && description == "") {
        description = "No 3D preview available.";
    }
    PreviewDetails.SetContent(description);
}

private function UpdateLockerPreview()
{
    local GUIVertImageList list;
    local int row, slotIndex, itemIndex, i;
    local string equipped;

    list = ItemsListBox.List;
    if (CRI != none && Controller.ActivePage == PageOwner && list.ItemsPerPage > 0 && list.IsInClientBounds()) {
        row = list.CalculateIndex(true);
        if (row >= 0 && row < list.Elements.Length) {
            slotIndex = list.Elements[row].Item;
            if (slotIndex >= 0 && slotIndex < Slots.Length) {
                itemIndex = Slots[slotIndex].EquippedItem;
                if (itemIndex >= 0 && itemIndex < CRI.PlayerItems.Length) {
                    ShowItemPreview(itemIndex);
                    return;
                }
            }
        }
    }

    if (bPreviewingLoadout) {
        return;
    }
    bPreviewingLoadout = true;
    PreviewItemId = "";
    PreviewIcon.SetVisibility(false);
    PawnPreview.SetVisibility(true);
    PreviewTitle.Caption = "Equipped Loadout";
    if (CRI != none) {
        PawnPreview.ApplyLoadout(CRI.PlayerItems);
        for (i = 0; i < CRI.PlayerItems.Length; ++i) {
            if (CRI.PlayerItems[i].bEnabled && !class'BTClient_ClientReplication'.static.IsVaultedItem(CRI.PlayerItems[i].Access)) {
                if (equipped != "") {
                    equipped $= "|";
                }
                equipped $= CRI.PlayerItems[i].Name;
            }
        }
    } else {
        PawnPreview.ClearPlayerItem();
    }
    if (equipped == "") {
        equipped = "No items equipped.";
        if (CRI != none && !CRI.bItemsTransferComplete) {
            equipped = "Loading equipped items...";
        }
    }
    PreviewDetails.SetContent(equipped);
}


private function InternalOnListTrack(GUIComponent sender, int previousIndex)
{
    InternalOnListChange(sender);
}

private function InternalOnFilterChanged(GUIComponent sender)
{
    if (!bShowingLocker && !bRebuildingRows) {
        RebuildRows();
    }
}

private function bool InternalOnItemRightClick(GUIComponent sender)
{
    // UE2 dispatches the normal click callback before opening a context menu.
    bOpeningItemMenu = true;
    return sender.ContextMenu != none;
}

private function bool InternalOnListClick(GUIComponent sender)
{
    if (!ItemsListBox.List.InternalOnClick(sender)) {
        return false;
    }
    if (Controller.ShiftPressed && !bOpeningItemMenu) {
        PingSelection(ItemsListBox.List);
        return true;
    }
    return bOpeningItemMenu || ActivateRow();
}

private function bool InternalOnListKeyEvent(out byte key, out byte state, float delta)
{
    if (key == 13 && state == 1) {
        return ActivateRow();
    }
    return ItemsListBox.List.InternalOnKeyEvent(key, state, delta);
}

private function bool ActivateRow()
{
    local int slotIndex;

    if (bRowsDirty) {
        return false;
    }
    if (bShowingLocker) {
        slotIndex = ItemsListBox.List.GetItem();
        if (slotIndex < 0 || slotIndex >= Slots.Length) {
            return false;
        }
        SelectedSlotKey = Slots[slotIndex].Key;
        OpenPage(false, SelectedSlotKey);
        return true;
    }
    if (BrowseSlotKey == "") {
        return true;
    }
    return ChangeEquipment(GetSelectedItem(), true);
}

private function bool ChangeEquipment(int index, bool bEquip, optional bool bStayOnPage)
{
    if (bRowsDirty || CRI == none || index < 0 || index >= CRI.PlayerItems.Length) {
        return false;
    }

    if (class'BTClient_ClientReplication'.static.IsVaultedItem(CRI.PlayerItems[index].Access)) {
        ShowItemPreview(index);
        return true;
    }

    SelectedSlotKey = GetSlotKey(CRI.PlayerItems[index]);
    CRI.ServerSetItemEquipped(CRI.PlayerItems[index].Id, bEquip);
    if (!bStayOnPage) {
        OpenPage(true);
    }
    return true;
}

private function bool InternalOnOpenItemMenu(GUIContextMenu sender)
{
    local int index;

    bOpeningItemMenu = false;

    if (bRowsDirty) {
        return false;
    }
    if (bShowingLocker) {
        sender.ContextItems.Length = 1;
        sender.ContextItems[0] = "Ping in Chat";
        return GetSelectedItem() >= 0;
    }
    index = GetSelectedItem();
    if (index < 0) {
        return false;
    }
    if (class'BTClient_ClientReplication'.static.IsVaultedItem(CRI.PlayerItems[index].Access)) {
        sender.ContextItems.Length = 1;
        sender.ContextItems[0] = "Destroy Item";
        sender.AddItem("Ping in Chat");
        return true;
    }
    sender.ContextItems.Length = 0;
    sender.AddItem(Eval(CRI.PlayerItems[index].bEnabled, "Unequip Item", "Equip Item"));
    if (class'BTClient_Interaction'.static.CanEditItem(CRI.PlayerItems[index].Id, PlayerOwner())) {
        sender.AddItem("Edit Item");
    }
    sender.AddItem("Sell Item to Vendor");
    sender.AddItem("Destroy Item");
    sender.AddItem("Ping in Chat");
    return true;
}

private function InternalOnSelect(GUIContextMenu sender, int clickIndex)
{
    local int index;

    index = GetSelectedItem();
    if (!bRowsDirty && clickIndex >= 0 && clickIndex < sender.ContextItems.Length && sender.ContextItems[clickIndex] == "Ping in Chat") {
        PingSelection(ItemsListBox.List);
        return;
    }
    if (bShowingLocker || bRowsDirty || index < 0) {
        return;
    }
    if (class'BTClient_ClientReplication'.static.IsVaultedItem(CRI.PlayerItems[index].Access)) {
        if (clickIndex == 0) {
            CRI.ServerDestroyItem(CRI.PlayerItems[index].Id);
        }
        return;
    }
    switch (sender.ContextItems[clickIndex]) {
        case "Equip Item":
        case "Unequip Item":
            ChangeEquipment(index, !CRI.PlayerItems[index].bEnabled);
            break;
        case "Edit Item":
            PlayerOwner().ConsoleCommand("Store Edit" @ CRI.PlayerItems[index].Id);
            break;
        case "Sell Item to Vendor":
            CRI.ServerSellItem(CRI.PlayerItems[index].Id);
            break;
        case "Destroy Item":
            CRI.ServerDestroyItem(CRI.PlayerItems[index].Id);
            break;
    }
}

function InternalOnDrawItem(Canvas C, int item, float X, float Y, float W, float H, bool bSelected, bool bPending)
{
    local BTGUI_ItemCard.ItemCardContent card;
    local GUIVertImageList list;
    local int row, itemIndex, rarity;
    local bool bHovered;
    local float hoverAge;

    list = ItemsListBox.List;
    if (bRowsDirty || CRI == none || item < 0 || item >= list.Elements.Length) {
        return;
    }
    row = list.Elements[item].Item;
    bHovered = (row == HoveredItemId);
    hoverAge = PlayerOwner().Level.TimeSeconds - InventoryHoverStartedAt;
    if (bShowingLocker) {
        if (row < 0 || row >= Slots.Length) {
            return;
        }
        card.Title = Slots[row].Caption;
        itemIndex = Slots[row].EquippedItem;
        card.Subtitle = "Empty";
        card.Status = Slots[row].OwnedCount @ "owned";
    } else {
        itemIndex = row;
    }
    if (itemIndex >= 0 && itemIndex < CRI.PlayerItems.Length) {
        card.Icon = CRI.PlayerItems[itemIndex].IconTexture;
        card.bMarked = CRI.PlayerItems[itemIndex].bEnabled && !class'BTClient_ClientReplication'.static.IsVaultedItem(CRI.PlayerItems[itemIndex].Access);
        if (bShowingLocker) {
            card.Subtitle = CRI.PlayerItems[itemIndex].Name;
        } else {
            card.Title = CRI.PlayerItems[itemIndex].Name;
            rarity = Clamp(CRI.PlayerItems[itemIndex].Rarity, 0, ArrayCount(RarityTitle) - 1);
            card.Subtitle = string(RarityTitle[rarity]);
            card.SubtitleTint = RarityColor[rarity];
            if (class'BTClient_ClientReplication'.static.IsVaultedItem(CRI.PlayerItems[itemIndex].Access)) {
                card.Status = "Vaulted";
            }
        }
    }
    if (card.bMarked) {
        card.Status = "Equipped";
        card.StatusTint = #0x82E9BCFF;
    }

    class'BTGUI_ItemCard'.static.Draw(C, list, item, X, Y, W, H,
        bSelected || (bPending && (bShowingLocker || BrowseSlotKey != "")), card, bHovered, hoverAge);
}

function bool InternalOnClick(GUIComponent sender)
{
    local int itemIndex;

    if (sender == LockerButton) {
        OpenPage(true);
    } else if (sender == AllItemsButton) {
        OpenPage(false);
    } else if (sender == UnequipButton) {
        if (bShowingLocker) {
            if (CRI == none || !HasEquippedItems()) {
                return false;
            }
            CRI.ServerUnequipAllPlayerItems();
        } else if (BrowseSlotKey == "") {
            itemIndex = GetSelectedItem();
            if (itemIndex < 0 || class'BTClient_ClientReplication'.static.IsVaultedItem(CRI.PlayerItems[itemIndex].Access)) {
                return false;
            }
            return ChangeEquipment(itemIndex, !CRI.PlayerItems[itemIndex].bEnabled, true);
        } else {
            return ChangeEquipment(GetUnequipItem(), false);
        }
    } else if (sender == b_ColorDialog) {
        PlayerOwner().ConsoleCommand("PreferedColorDialog");
    } else if (sender == TransferCreditsButton) {
        return Controller.OpenMenu(string(class'BTGUI_CreditTransferDialog'));
    } else {
        return false;
    }
    return true;
}

#include classes/BTColorHashUtil.uci

function string GetChatPing(GUIComponent target, int index)
{
    if (target != ItemsListBox.List) {
        return "";
    }
    index = ResolveItem(index);
    if (index >= 0) {
        return "[Locker]" @ CRI.PlayerItems[index].Name;
    }
    return "";
}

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

    OnPreDraw=InternalOnPreDraw
    OnKeyEvent=OnKeyEvent

    begin object class=BTGUI_SectionPanel name=oPreviewCanvas
        WinWidth=0.300000
        WinHeight=0.983
        WinLeft=0.0
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
        Caption="PREVIEW"
    end object
    PreviewCanvas=oPreviewCanvas

    begin object class=BTGUI_PawnPreviewComponent name=oPawnPreview
        WinWidth=0.300000
        WinHeight=0.59
        WinLeft=0.0
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
    end object
    PawnPreview=oPawnPreview

    Begin Object class=BTGUI_SectionPanel name=oItemsBackground
        Caption="LOCKER"
        WinWidth=0.690000
        WinHeight=0.983
        WinLeft=0.310000
        WinTop=0.01
        bBoundToParent=true
        bScaleToParent=true
        RenderWeight=0.05
    End Object
    ItemsBackground=oItemsBackground

    begin object class=BTGUI_PlayerItemsListBox name=oItemsListBox
        WinHeight=0.695000
        WinLeft=0.325000
        WinTop=0.125000
        WinWidth=0.660000
        bBoundToParent=true
        bScaleToParent=true

        StyleName="NoBackground"
        CellStyle=Cell_FixedCount
        NoVisibleCols=3
        NoVisibleRows=3
        TabOrder=0

        VertBorder=2
        HorzBorder=1
    end object
    ItemsListBox=oItemsListBox

    Begin Object Class=GUIButton Name=oLockerButton
        Caption="Back to Locker"
        StyleName="BTButton"
        WinLeft=0.325
        WinTop=0.065
        WinWidth=0.150
        WinHeight=0.045
        bBoundToParent=true
        bScaleToParent=true
        OnClick=InternalOnClick
    End Object
    LockerButton=oLockerButton

    Begin Object Class=GUIButton Name=oAllItemsButton
        Caption="All Items"
        StyleName="BTButton"
        WinLeft=0.325
        WinTop=0.065
        WinWidth=0.110
        WinHeight=0.045
        bBoundToParent=true
        bScaleToParent=true
        OnClick=InternalOnClick
    End Object
    AllItemsButton=oAllItemsButton

    Begin Object Class=GUIButton Name=oUnequipButton
        Caption="Unequip All"
        StyleName="BTSecondaryButton"
        WinLeft=0.555
        WinTop=0.910
        WinWidth=0.200
        WinHeight=0.043
        bBoundToParent=true
        bScaleToParent=true
        OnClick=InternalOnClick
    End Object
    UnequipButton=oUnequipButton

    Begin Object Class=GUIButton Name=oTransferCredits
        Caption="Transfer Credits"
        StyleName="BTSecondaryButton"
        WinLeft=0.780
        WinTop=0.065
        WinWidth=0.205
        WinHeight=0.045
        bBoundToParent=true
        bScaleToParent=true
        OnClick=InternalOnClick
        Hint="Send Liandri Credits to another player."
    End Object
    TransferCreditsButton=oTransferCredits

    Begin Object Class=GUILabel Name=oEmptyItemsLabel
        TextColor=(R=174,G=198,B=218,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Center
        WinLeft=0.325
        WinTop=0.450
        WinWidth=0.660
        WinHeight=0.05
        bBoundToParent=true
        bScaleToParent=true
        bAcceptsInput=false
    End Object
    EmptyItemsLabel=oEmptyItemsLabel

    Begin Object Class=GUIImage Name=oPreviewIcon
        WinLeft=0.092
        WinTop=0.170
        WinWidth=0.116
        WinHeight=0.26
        bBoundToParent=true
        bScaleToParent=true
        ImageStyle=ISTY_Scaled
        ImageRenderStyle=MSTY_Alpha
        bAcceptsInput=false
    End Object
    PreviewIcon=oPreviewIcon

    Begin Object Class=GUILabel Name=oPreviewTitle
        TextColor=(R=237,G=245,B=252,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Left
        WinLeft=0.015
        WinTop=0.610
        WinWidth=0.270
        WinHeight=0.040
        bBoundToParent=true
        bScaleToParent=true
        bAcceptsInput=false
    End Object
    PreviewTitle=oPreviewTitle

    Begin Object Class=BTGUI_WrappedScrollTextBox Name=oPreviewDetails
        StyleName="NoBackground"
        WinLeft=0.015
        WinTop=0.657
        WinWidth=0.270
        WinHeight=0.110
        bBoundToParent=true
        bScaleToParent=true
        bNoTeletype=true
    End Object
    PreviewDetails=oPreviewDetails

    Begin Object Class=GUILabel Name=oItemsCountLabel
        Caption="0 / 0 SLOTS EQUIPPED"
        TextColor=(R=218,G=231,B=244,A=255)
        TextFont="UT2SmallFont"
        TextAlign=TXTA_Left
        WinWidth=0.360000
        WinHeight=0.045000
        WinLeft=0.325000
        WinTop=0.85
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
        Hint="Search these items by name"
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
        WinTop=0.85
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
