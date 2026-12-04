class BTPlayersDataManager extends BTDataManagerBase
    dependson(BTServer_PlayersData);

var private BTServer_PlayersData PDat;
var private MutBestTimes BT;

final function BTServer_PlayersData Init()
{
    BT = MutBestTimes(Owner);
    PDat = Level.Game.LoadDataObject( class'BTServer_PlayersData', DataFileName, DataFileName );
    if( PDat == none )
    {
        PDat = Level.Game.CreateDataObject( class'BTServer_PlayersData', DataFileName, DataFileName );
    }
    if (PDat.Init(BT)) {
        MarkDirty();
    }
    return PDat;
}

final function GiveItem( BTClient_ClientReplication CRI, string itemId )
{
    local int invIndex, itemIndex, playerSlot;
    local BTClient_ClientReplication.sPlayerItemClient item;

    playerSlot = CRI.myPlayerSlot;
    itemIndex = BT.Store.FindItemByID(itemId);
    if (playerSlot < 0 || playerSlot >= PDat.Player.Length || itemIndex < 0 || BT.Store.Items[itemIndex].Access == Vaulted) {
        return;
    }

    // TODO: Support stackable items.
    invIndex = PDat.Player[playerSlot].Inventory.BoughtItems.Length;
    PDat.Player[playerSlot].Inventory.BoughtItems.Length = invIndex + 1;
    PDat.Player[playerSlot].Inventory.BoughtItems[invIndex].ID = itemId;
    ++ PDat.TotalItemsBought;

    BT.Store.OnItemAcquired( CRI, itemId );

    // Notify our player that an item has been added to his inventory, to give UIs a chance to reflect changes.
    item.Id = BT.Store.Items[itemIndex].ID;
    BT.Store.GetPlayerItemMetadata(itemIndex, item);
    CRI.ClientSendPlayerItem( item );
}

final function ToggleItem(BTClient_ClientReplication client, string itemId)
{
    local int playerSlot, i, itemSlot;

    playerSlot = client.myPlayerSlot;
    if (playerSlot < 0 || playerSlot >= PDat.Player.Length) {
        return;
    }

    if (itemId ~= "all") {
        for (i = 0; i < PDat.Player[playerSlot].Inventory.BoughtItems.Length; ++i) {
            if (SetItemEnabled(client, i, false)) {
                client.ClientNotifyItemUpdated(PDat.Player[playerSlot].Inventory.BoughtItems[i].ID, false, 0);
            }
        }
        return;
    }

    if (PDat.HasItem(playerSlot, itemId, itemSlot)) {
        SetItemEquipped(client, itemId, !PDat.Player[playerSlot].Inventory.BoughtItems[itemSlot].bEnabled);
    }
}

final function SetItemEquipped(BTClient_ClientReplication client, string itemId, bool bEquip)
{
    local int playerSlot, itemSlot, itemIndex, otherIndex, i;
    local string itemType, otherId;

    playerSlot = client.myPlayerSlot;
    if (playerSlot < 0 || playerSlot >= PDat.Player.Length || !PDat.HasItem(playerSlot, itemId, itemSlot)) {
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
        for (i = 0; i < PDat.Player[playerSlot].Inventory.BoughtItems.Length; ++i) {
            if (i == itemSlot || !PDat.Player[playerSlot].Inventory.BoughtItems[i].bEnabled) {
                continue;
            }
            otherId = PDat.Player[playerSlot].Inventory.BoughtItems[i].ID;
            otherIndex = BT.Store.FindItemByID(otherId);
            if (otherIndex >= 0 && BT.Store.Items[otherIndex].Type ~= itemType) {
                // A duplicate inventory entry for the selected item shares its effect and client row.
                if (bEquip && otherIndex == itemIndex) {
                    PDat.Player[playerSlot].Inventory.BoughtItems[i].bEnabled = false;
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
    local int playerSlot;

    playerSlot = client.myPlayerSlot;
    if (PDat.Player[playerSlot].Inventory.BoughtItems[itemSlot].bEnabled == bEnabled) {
        return false;
    }

    PDat.Player[playerSlot].Inventory.BoughtItems[itemSlot].bEnabled = bEnabled;
    MarkDirty();
    BT.Store.ItemToggled(playerSlot, PDat.Player[playerSlot].Inventory.BoughtItems[itemSlot].ID, bEnabled);
    return true;
}

final function ClearVaultedEquipment(int playerSlot)
{
    local int i, itemIndex;

    for (i = 0; i < PDat.Player[playerSlot].Inventory.BoughtItems.Length; ++i) {
        if (!PDat.Player[playerSlot].Inventory.BoughtItems[i].bEnabled) {
            continue;
        }
        itemIndex = BT.Store.FindItemByID(PDat.Player[playerSlot].Inventory.BoughtItems[i].ID);
        if (itemIndex >= 0 && BT.Store.Items[itemIndex].Access == Vaulted) {
            PDat.Player[playerSlot].Inventory.BoughtItems[i].bEnabled = false;
            MarkDirty();
        }
    }
}

final function SilentRemoveItem( int playerSlot, string itemId )
{
    PDat.SilentRemoveItem( BT, playerSlot, itemId );
}

final function RemoveItem( BTClient_ClientReplication CRI, string itemId )
{
    if (PDat.HasItem(CRI.myPlayerSlot, itemId)) {
        PDat.RemoveItem(BT, CRI, itemId);
        MarkDirty();
    }
}

final function ProgressAchievementByID( int playerSlot, name achievementId, optional int count )
{
    local int achSlot;//, oldProgress, req;

    if( playerSlot == -1 )
        return;

    achSlot = PDat.FindAchievementStatusByID( playerSlot, achievementId );
    if( achSlot == -1 )
    {
        achSlot = PDat.CreateAchievementStatus( playerSlot, achievementId );
        MarkDirty();
    }

    ProgressAchievementBySlot( playerSlot, achSlot, count );
}

final function ProgressAchievementByType( int playerSlot, name type, optional int count )
{
    local int i, slot;
    local BTAchievements achManager;

    if( playerSlot == -1 )
        return;

    achManager = BT.AchievementsManager;

    // Make sure that this player has an slot for all those possible achievement types!
    for( i = 0; i < achManager.Achievements.Length; ++ i )
    {
        if( achManager.Achievements[i].Type == type )
        {
            slot = PDat.FindAchievementStatusByID( playerSlot, achManager.Achievements[i].ID );
            if( slot != -1 )
                continue;

            PDat.CreateAchievementStatus( playerSlot, achManager.Achievements[i].ID );
        }
    }

    for( i = 0; i < PDat.Player[playerSlot].Achievements.Length; ++ i )
    {
        slot = achManager.FindAchievementByID( PDat.Player[playerSlot].Achievements[i].ID );
        if( slot == -1 ) // Retired?
            continue; // This is an achievement track for a no-longer-existing achievement.

        if( achManager.Achievements[slot].Type == type )
        {
            ProgressAchievementBySlot( playerSlot, i, count );
        }
    }
}

private function ProgressAchievementBySlot( int playerSlot, int achSlot, optional int count )
{
    local int req;
    local int preProgress, postProgress;
    local name achievementId;

    if( playerSlot == -1 || achSlot == -1 )
        return;

    achievementId = PDat.Player[playerSlot].Achievements[achSlot].ID;
    req = BT.AchievementsManager.GetCountForAchievement( achievementId );
    if( req == 0 )
    {
        if( PDat.Player[playerSlot].Achievements[achSlot].Progress != -1 ) // -1 == completed
        {
            PDat.Player[playerSlot].Achievements[achSlot].Progress = -1;
            BT.AchievementEarned( playerSlot, achievementId );
        }
    }
    else
    {
        preProgress = PDat.Player[playerSlot].Achievements[achSlot].Progress;
        PDat.Player[playerSlot].Achievements[achSlot].Progress += count;
        postProgress = preProgress + count;

        /// Notify BT about this achievement completion, so that it can broadcast the achievement!
        if( postProgress >= req && preProgress < req ) // Make sure that it wasn't previously earned!
        {
            BT.AchievementEarned( playerSlot, achievementId );
        }
        else if( postProgress < req )
        {
            BT.AchievementProgressed( playerSlot, achievementId );
        }
    }

    MarkDirty();
}

defaultproperties
{
    DataFileName="BestTimes_PlayersData"
}
