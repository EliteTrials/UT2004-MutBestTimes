// Compile with only Core, Engine and BTAPI. No BestTimes implementation imports.
class BTAPIConsumer extends Mutator;

function bool TryPurchase(PlayerController buyer, string requiredItem, int price)
{
    local BTService service;

    service = class'BTService'.static.Find(self);
    return service != none && service.HasItem(buyer, requiredItem)
        && service.GetCredits(buyer) >= price && service.TrySpendCredits(buyer, price);
}
