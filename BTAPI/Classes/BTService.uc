// Server-only contract. Keep this package independent of both BestTimes implementations.
class BTService extends Info abstract;

static final function BTService Find(Actor context)
{
    local BTService service;

    if (context == none || context.Level.NetMode == NM_Client)
        return none;

    foreach context.DynamicActors(class'BTService', service)
        if (!service.bDeleteMe && service.Owner != none && !service.Owner.bDeleteMe)
            return service;
    return none;
}

// Item IDs are case insensitive. EquippedOnly excludes owned but inactive items.
delegate bool HasItem(PlayerController player, string itemId, optional bool equippedOnly);

// Returns -1 while the player account is unavailable.
delegate int GetCredits(PlayerController player);

// One synchronous check and debit. Only grant the purchase on success.
delegate bool TrySpendCredits(PlayerController player, int amount);

defaultproperties
{
    RemoteRole=ROLE_None
    bAlwaysRelevant=false
}
