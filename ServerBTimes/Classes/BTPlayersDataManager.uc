// Copyright 2014-2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTPlayersDataManager extends BTDataManagerBase
    dependson(BTServer_PlayersData);

var private BTServer_PlayersData PDat;
var private MutBestTimes BT;

final function bool TryLoad(string suffix)
{
    DataFileName = default.DataFileName $ suffix;
    PDat = Level.Game.LoadDataObject(class'BTServer_PlayersData', DataFileName, DataFileName);
    if (PDat == none) {
        if (!PackageExists(Level.Game, DataFileName)) {
            return true;
        }
        Warn("Cannot read existing package" @ DataFileName);
        return false;
    }
    if (!PDat.IsCompatible()) {
        Warn("Incompatible package" @ DataFileName @ "version" @ PDat.SavedDataVersion @ "signature" @ PDat.SavedSignature);
        return false;
    }
    return true;
}

final function BTServer_PlayersData Init()
{
    BT = MutBestTimes(Owner);
    if (PDat == none) {
        PDat = Level.Game.CreateDataObject(class'BTServer_PlayersData', DataFileName, DataFileName);
    }
    if (PDat.Init(BT)) {
        MarkDirty();
    }
    return PDat;
}

final function GiveItem( BTClient_ClientReplication CRI, string itemId )
{
    local int invIndex, itemIndex, playerIndex;
    local BTClient_ClientReplication.sPlayerItemClient item;

    playerIndex = CRI.PlayerIndex;
    itemIndex = BT.Store.FindItemByID(itemId);
    if (playerIndex < 0 || playerIndex >= PDat.Player.Length || itemIndex < 0 || BT.Store.Items[itemIndex].Access == Vaulted) {
        return;
    }

    // TODO: Support stackable items.
    invIndex = PDat.Player[playerIndex].Inventory.BoughtItems.Length;
    PDat.Player[playerIndex].Inventory.BoughtItems.Length = invIndex + 1;
    PDat.Player[playerIndex].Inventory.BoughtItems[invIndex].ID = itemId;
    ++ PDat.TotalItemsBought;

    BT.Store.OnItemAcquired( CRI, itemId );

    // Notify our player that an item has been added to his inventory, to give UIs a chance to reflect changes.
    item.Id = BT.Store.Items[itemIndex].ID;
    BT.Store.GetPlayerItemMetadata(itemIndex, item);
    CRI.ClientSendPlayerItem( item );
}

final function ToggleItem(BTClient_ClientReplication client, string itemId)
{
    local int playerIndex, i, itemSlot;

    playerIndex = client.PlayerIndex;
    if (playerIndex < 0 || playerIndex >= PDat.Player.Length) {
        return;
    }

    if (itemId ~= "all") {
        for (i = 0; i < PDat.Player[playerIndex].Inventory.BoughtItems.Length; ++i) {
            if (SetItemEnabled(client, i, false)) {
                client.ClientNotifyItemUpdated(PDat.Player[playerIndex].Inventory.BoughtItems[i].ID, false, 0);
            }
        }
        return;
    }

    if (PDat.HasItem(playerIndex, itemId, itemSlot)) {
        SetItemEquipped(client, itemId, !PDat.Player[playerIndex].Inventory.BoughtItems[itemSlot].bEnabled);
    }
}

final function UnequipAllItems(BTClient_ClientReplication client)
{
    ToggleItem(client, "all");
}

final function SetItemEquipped(BTClient_ClientReplication client, string itemId, bool bEquip)
{
    local int playerIndex, itemSlot, itemIndex, otherIndex, i;
    local string itemType, otherId;

    playerIndex = client.PlayerIndex;
    if (playerIndex < 0 || playerIndex >= PDat.Player.Length || !PDat.HasItem(playerIndex, itemId, itemSlot)) {
        return;
    }
    itemIndex = BT.Store.FindItemByID(itemId);
    if (itemIndex == -1) {
        return;
    }

    if (BT.Store.Items[itemIndex].Access == Vaulted) {
        return;
    }

    itemId = BT.Store.Items[itemIndex].ID;
    itemType = BT.Store.Items[itemIndex].Type;
    if (itemType != "") {
        for (i = 0; i < PDat.Player[playerIndex].Inventory.BoughtItems.Length; ++i) {
            if (i == itemSlot || !PDat.Player[playerIndex].Inventory.BoughtItems[i].bEnabled) {
                continue;
            }
            otherId = PDat.Player[playerIndex].Inventory.BoughtItems[i].ID;
            otherIndex = BT.Store.FindItemByID(otherId);
            if (otherIndex >= 0 && BT.Store.Items[otherIndex].Type ~= itemType) {
                // A duplicate inventory entry for the selected item shares its effect and client row.
                if (bEquip && otherIndex == itemIndex) {
                    PDat.Player[playerIndex].Inventory.BoughtItems[i].bEnabled = false;
                    MarkDirty();
                } else if (SetItemEnabled(client, i, false)) {
                    client.ClientNotifyItemUpdated(BT.Store.Items[otherIndex].ID, false, 0);
                }
            }
        }
    }

    SetItemEnabled(client, itemSlot, bEquip);
    client.ClientNotifyItemUpdated(itemId, bEquip, 0);
}

private function bool SetItemEnabled(BTClient_ClientReplication client, int itemSlot, bool bEnabled)
{
    local int playerIndex;

    playerIndex = client.PlayerIndex;
    if (PDat.Player[playerIndex].Inventory.BoughtItems[itemSlot].bEnabled == bEnabled) {
        return false;
    }

    PDat.Player[playerIndex].Inventory.BoughtItems[itemSlot].bEnabled = bEnabled;
    MarkDirty();
    BT.Store.ItemToggled(playerIndex, PDat.Player[playerIndex].Inventory.BoughtItems[itemSlot].ID, bEnabled);
    return true;
}

final function ClearVaultedEquipment(int playerIndex)
{
    local int i, itemIndex;

    for (i = 0; i < PDat.Player[playerIndex].Inventory.BoughtItems.Length; ++i) {
        if (!PDat.Player[playerIndex].Inventory.BoughtItems[i].bEnabled) {
            continue;
        }
        itemIndex = BT.Store.FindItemByID(PDat.Player[playerIndex].Inventory.BoughtItems[i].ID);
        if (itemIndex >= 0 && BT.Store.Items[itemIndex].Access == Vaulted) {
            PDat.Player[playerIndex].Inventory.BoughtItems[i].bEnabled = false;
            MarkDirty();
        }
    }
}

final function SilentRemoveItem( int playerIndex, string itemId )
{
    PDat.SilentRemoveItem( BT, playerIndex, itemId );
}

final function RemoveItem( BTClient_ClientReplication CRI, string itemId )
{
    if (PDat.HasItem(CRI.PlayerIndex, itemId)) {
        PDat.RemoveItem(BT, CRI, itemId);
        MarkDirty();
    }
}

final function ProgressAchievementByID( int playerIndex, name achievementId, optional int count )
{
    local int achSlot, achievementIndex;//, oldProgress, req;

    if (playerIndex == -1) {
        return;
    }

    achievementIndex = BT.AchievementsManager.FindAchievementByID(achievementId);
    if (achievementIndex == -1) {
        return;
    }

    achSlot = PDat.FindAchievementStatusByID( playerIndex, achievementId );
    if( achSlot == -1 )
    {
        achSlot = PDat.CreateAchievementStatus( playerIndex, achievementId );
        PDat.TrackNewAchievementStatus(playerIndex, BT.AchievementsManager.Achievements[achievementIndex].Count);
        MarkDirty();
    }

    ProgressAchievementBySlot(playerIndex, achSlot, achievementIndex, count);
}

final function ProgressAchievementByType( int playerIndex, name type, optional int count )
{
    local int i, slot;
    local BTAchievements achManager;

    if( playerIndex == -1 )
        return;

    achManager = BT.AchievementsManager;

    // Make sure that this player has an slot for all those possible achievement types!
    for( i = 0; i < achManager.Achievements.Length; ++ i )
    {
        if( achManager.Achievements[i].Type == type )
        {
            slot = PDat.FindAchievementStatusByID( playerIndex, achManager.Achievements[i].ID );
            if( slot != -1 )
                continue;

            PDat.CreateAchievementStatus( playerIndex, achManager.Achievements[i].ID );
            PDat.TrackNewAchievementStatus(playerIndex, achManager.Achievements[i].Count);
        }
    }

    // Visit only definitions of this type instead of resolving every saved status ID.
    for (i = 0; i < achManager.Achievements.Length; ++i)
    {
        if (achManager.Achievements[i].Type == type) {
            slot = PDat.FindAchievementStatusByID(playerIndex, achManager.Achievements[i].ID);
            if (slot != -1) {
                ProgressAchievementBySlot(playerIndex, slot, i, count);
            }
        }
    }
}

private function ProgressAchievementBySlot(int playerIndex, int achSlot, int achievementIndex, optional int count)
{
    local int req;
    local int preProgress, postProgress;
    local name achievementId;

    if( playerIndex == -1 || achSlot == -1 )
        return;

    if( PDat.Player[playerIndex].Achievements[achSlot].Progress < 0 )
        return;

    achievementId = PDat.Player[playerIndex].Achievements[achSlot].ID;
    req = BT.AchievementsManager.Achievements[achievementIndex].Count;
    if( req == 0 )
    {
        if( PDat.Player[playerIndex].Achievements[achSlot].Progress != -1 ) // -1 == completed
        {
            PDat.Player[playerIndex].Achievements[achSlot].Progress = -1;
            BT.AchievementEarned( playerIndex, achievementId );
        }
    }
    else
    {
        preProgress = PDat.Player[playerIndex].Achievements[achSlot].Progress;
        PDat.Player[playerIndex].Achievements[achSlot].Progress += count;
        postProgress = preProgress + count;

        /// Notify BT about this achievement completion, so that it can broadcast the achievement!
        if( postProgress >= req && preProgress < req ) // Make sure that it wasn't previously earned!
        {
            PDat.IncrementCompletedAchievementCount(playerIndex);
            BT.AchievementEarned( playerIndex, achievementId );
        }
        else if( postProgress < req )
        {
            BT.AchievementProgressed( playerIndex, achievementId );
        }
    }

    MarkDirty();
}

defaultproperties
{
    DataFileName="BestTimes_PlayersData"
}
