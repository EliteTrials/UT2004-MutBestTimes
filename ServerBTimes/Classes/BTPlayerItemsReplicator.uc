// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTPlayerItemsReplicator extends Info;

var protected BTClient_ClientReplication CR;
var protected MutBestTimes BT;

var int CurrentItemIndex;
var int MaxItemsPerTick;
var int NumItems;

final function Initialize( BTClient_ClientReplication client, string selector )
{
    local int i, total;

    if( client == none )
    {
        Destroy();
        return;
    }

    BT = MutBestTimes(Owner);
    CR = client;

    NumItems = BT.PDat.Player[CR.myPlayerSlot].Inventory.BoughtItems.Length;
    for (i = 0; i < NumItems; ++i) {
        if (BT.Store.FindItemByID(BT.PDat.Player[CR.myPlayerSlot].Inventory.BoughtItems[i].ID) >= 0) {
            ++total;
        }
    }
    CR.ClientBeginPlayerItems(total);
    if( NumItems == 0 )
    {
        CR.ClientSendItemsCompleted();
        Destroy();
        return;
    }

    MaxItemsPerTick = Max(Clamp(BT.MaxItemsToReplicatePerTick, 1, NumItems), NumItems*float(Level.NetMode == NM_Standalone));
}

final private function SendPlayerItem( int index )
{
    local BTClient_ClientReplication.sPlayerItemClient item;
    local int itemIndex;

    item.Id = BT.PDat.Player[CR.myPlayerSlot].Inventory.BoughtItems[index].ID;
    item.bEnabled = BT.PDat.Player[CR.myPlayerSlot].Inventory.BoughtItems[index].bEnabled;

    itemIndex = BT.Store.FindItemByID( item.Id );
    if (itemIndex == -1) // Can happen if a player has an item that is longer available in the store.
    {
        return;
    }

    item.Name = BT.Store.Items[itemIndex].Name;
    item.ItemClass = BT.Store.Items[itemIndex].ItemClass;
    item.Rarity = BT.Store.Items[itemIndex].Rarity;
    item.IconTexture = BT.Store.Items[itemIndex].CachedIMG;
    CR.ClientSendPlayerItem(item);
}

event Tick( float deltaTime )
{
    local int i;

    if( CR == none )
    {
        Destroy();
        return;
    }

    for( i = 0; i < MaxItemsPerTick; ++ i )
    {
        SendPlayerItem( CurrentItemIndex ++ );
        if( CurrentItemIndex == NumItems )
        {
            CR.ClientSendItemsCompleted();
            Destroy();
            return;
        }
    }
}
