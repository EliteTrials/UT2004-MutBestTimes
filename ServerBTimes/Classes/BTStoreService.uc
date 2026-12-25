// Adapt the public BTAPI contract to this server's current player database.
class BTStoreService extends BTService;

var private MutBestTimes BT;

event PostBeginPlay()
{
    Super.PostBeginPlay();
    BT = MutBestTimes(Owner);
    if (BT == none || Level.NetMode == NM_Client) {
        Destroy();
        return;
    }
    HasItem = OwnsStoreItem;
    GetCredits = ReadCredits;
    TrySpendCredits = DebitCredits;
}

private function int AccountIndex(PlayerController player)
{
    local BTClient_ClientReplication client;

    if (BT == none || BT.bDeleteMe || BT.PDat == none || player == none || player.bDeleteMe
        || player.Level != Level || player.PlayerReplicationInfo == none || player.PlayerReplicationInfo.bDeleteMe)
        return -1;

    client = BT.GetRep(player);
    if (client == none || client.bDeleteMe || client.PlayerIndex < 0
        || client.PlayerIndex >= BT.PDat.Player.Length || client.PlayerId != client.PlayerIndex + 1)
        return -1;
    return client.PlayerIndex;
}

private function bool OwnsStoreItem(PlayerController player, string itemId, optional bool equippedOnly)
{
    local int index, slot;

    index = AccountIndex(player);
    if (index < 0 || itemId == "" || !BT.PDat.HasItem(index, itemId, slot))
        return false;
    return !equippedOnly || BT.PDat.Player[index].Inventory.BoughtItems[slot].bEnabled;
}

private function int ReadCredits(PlayerController player)
{
    local int index;

    index = AccountIndex(player);
    if (index < 0)
        return -1;
    return BT.PDat.Player[index].LevelData.BTPoints;
}

private function bool DebitCredits(PlayerController player, int amount)
{
    local int index;

    index = AccountIndex(player);
    if (index < 0 || amount <= 0 || BT.PDatManager == none || !BT.PDat.HasCurrencyPoints(index, amount))
        return false;

    BT.PDat.SpendCurrencyPoints(BT, index, amount);
    BT.PDatManager.MarkDirty();
    return true;
}
