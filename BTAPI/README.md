# BTAPI for UT2004 mods

Install `BTAPI.u` in the server's `System` directory. Add `EditPackages=BTAPI` before your own package in the compiler configuration. Your mod imports only the API. It can run with ServerBTimes disabled as long as BTAPI.u remains installed.

Keep the integration in a server-only package. If clients load your consumer package, its static imports also need to be available to them. Never accept prices or purchase authorization from a client.

## Example

```uc
function bool BuyUpgrade(PlayerController buyer)
{
    local BTService service;

    service = class'BTService'.static.Find(self);
    if (service == none || !service.HasItem(buyer, "required_item_id"))
        return false;

    return service.TrySpendCredits(buyer, 25);
}
```

Look up the service at use time. It returns `none` on clients, before the mutator initializes or when BestTimes is disabled. Pass the player's current controller. A disconnected player or pending login cannot spend.

| Delegate | Result |
| --- | --- |
| `HasItem(player, itemId)` | Checks ownership by case-insensitive store ID, including inactive items. |
| `HasItem(player, itemId, true)` | Requires ownership and the enabled flag. |
| `GetCredits(player)` | Current Liandri credits, or -1 if unavailable. |
| `TrySpendCredits(player, amount)` | Checks a positive price and sufficient balance, then debits once and returns true. Failure leaves the balance unchanged. |

Grant the upgrade only on success. Each successful call charges the account. Guard repeated requests in your own mod. The balance updates immediately and uses the normal player database save cycle. Treat the delegates as callable methods owned by the service provider.

## Building BestTimes

The server build stages BTAPI before ServerBTimes. Both publish scripts include BTAPI.u. Deploy the two server packages together. No extra mutator entry is needed.

[Example consumer](../Tests/UnrealScript/BTAPIConsumer.uc) compiles with Core, Engine and BTAPI alone.
