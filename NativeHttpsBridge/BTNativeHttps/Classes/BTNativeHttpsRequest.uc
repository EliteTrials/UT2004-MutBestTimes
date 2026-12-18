// Loaded dynamically by MutBestTimes when native HTTPS is enabled.
// Only the functions are bound to the platform library.
class BTNativeHttpsRequest extends ServerBTimes.BTHttpsBridge;

native function int BeginRequest(string Url, string Body, string GameKey);
native function string PollRequest(int Handle);
native function CancelRequest(int Handle);
