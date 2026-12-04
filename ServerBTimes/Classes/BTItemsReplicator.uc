// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.
class BTItemsReplicator extends Info;

var protected BTClient_ClientReplication CR;
var protected MutBestTimes BT;

var array<int> IndexedItems;
var int CurrentItemIndex;
var int MaxItemsPerTick;

final function Initialize( BTClient_ClientReplication client, string selector, bool selectAdminItems )
{
    local int i, j;

    if (client == none || client.bSendingStoreItems) {
        Destroy();
        return;
    }

    BT = MutBestTimes(Owner);
    CR = client;
    CR.bSendingStoreItems = true;

    for( i = 0; i < BT.Store.Items.Length; ++ i )
    {
        if (BT.Store.Items[i].Access == Vaulted) {
            continue;
        }
        if( selector ~= "Premium" )
        {
            if( BT.Store.Items[i].Access != Premium )
            {
                continue;
            }
        }
        else if( selector ~= "Admin" && selectAdminItems )
        {
            if( BT.Store.Items[i].Access < Admin || BT.Store.Items[i].Access == Premium )
            {
                continue;
            }
        }
        else
        {
            if (InStr(BT.Store.Items[i].CachedCategory$"&", "&"$selector$"&") == -1)
            {
                continue;
            }

            // Doesn't own special item?
            // Players can now view their inventory, displaying acquired private items are no longer neccessary.
            if( BT.Store.Items[i].Access > Free && (!selectAdminItems) )
            {
                continue;
            }
        }

        j = IndexedItems.Length;
        IndexedItems.Length = j + 1;
        IndexedItems[j] = i;
    }

    CR.ClientBeginStoreItems(IndexedItems.Length);
    if( IndexedItems.Length == 0 )
    {
        CR.ClientSendStoreItemsCompleted();
        Destroy();
        return;
    }

    MaxItemsPerTick = Max(1, BT.MaxItemsToReplicatePerTick);
    if (Level.NetMode == NM_Standalone) {
        MaxItemsPerTick = IndexedItems.Length;
    }
}

final private function SendRepData( int index )
{
    local byte flags;

    flags = byte(int(BT.Store.Items[index].Access) | ((BT.Store.Items[index].Rarity & 0x07) << 4));
    if (CR.myPlayerSlot >= 0 && CR.myPlayerSlot < BT.PDat.Player.Length
        && BT.PDat.HasItem(CR.myPlayerSlot, BT.Store.Items[index].ID)) {
        flags = flags | 0x80;
    }
    CR.ClientSendItem(
        BT.Store.Items[index].Name,
        BT.Store.Items[index].ID,
        BT.Store.Items[index].Cost,
        flags,
        BT.Store.Items[index].CachedIMG
    );
}

event Tick( float deltaTime )
{
    local int i;

    if( CR == none || CR.bDeleteMe )
    {
        Destroy();
        return;
    }

    for( i = 0; i < MaxItemsPerTick; ++ i )
    {
        SendRepData( IndexedItems[CurrentItemIndex] );
        ++ CurrentItemIndex;
        if( CurrentItemIndex == IndexedItems.Length )
        {
            CR.ClientSendStoreItemsCompleted();
            Destroy();
            return;
        }
    }
}

event Destroyed()
{
    if (CR != none) {
        CR.bSendingStoreItems = false;
    }
    super.Destroyed();
}
