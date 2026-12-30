# BTPlayerRepresentationContract

`BTPlayerRepresentationContract` is the permanent, implementation-neutral API for measuring and drawing a player name. Maps and other long-lived consumers should reference this package only.

The contract depends on Core and Engine. It has no compile-time reference to `BTPlayerRepresentationVX` or any Trials mod.

## Public API

Call `BTPlayerRepresentation.MeasurePlayerPresentation` or `RenderPlayerPresentation` with a Canvas, optional PRI, explicit player name, font, color, scale, available dimensions, and a `name` context identifier. A non-empty explicit name takes precedence over `PRI.PlayerName`; a missing explicit name falls back to the PRI name. `MaxWidth` and `MaxHeight` use `-1` for unconstrained and `0` for no available space. Invalid negative values below `-1` are treated as zero.

Both functions return `true` when the request contained a usable player name and was handled, including by the built-in plain-name fallback. They return `false` when Canvas or player name is unavailable. Width and height outputs are clamped to the supplied limits. `RenderPlayerPresentation` preserves the Canvas drawing state.

An optional `BTPlayerRepresentationProviderContract` can be passed by callers that cache a provider for repeated calls. Otherwise, `FindProvider` searches actors owned by the Canvas viewport's local PlayerController and picks the provider with the lexicographically smallest actor name. It falls back to `PRI.Owner` only when there is no viewport PlayerController. If no provider exists and `ProviderClassName` is configured, the facade dynamically loads and spawns that provider class for the local player. This setting is a soft class path, not a package import; leave it empty to use only the built-in fallback. A missing or unavailable provider always uses the built-in text rendering path.

For HUD or scoreboard loops, resolve the provider once and pass it to each call. Pass the final optional `bProviderLookupCompleted=true` argument when the cached lookup returned none so the facade does not search again on every row. If a cached provider was destroyed, resolve it again; invalidate the lookup on level travel. To enable the optional versioned implementation, set `ProviderClassName` in the `BTPlayerRepresentationContract.BTPlayerRepresentation` section of `UT2004.ini` to the installed `BTPlayerRepresentationV<suffix>.BTPlayerRepresentationProvider` class path.

## Build

Run `Make.bat` from this folder on Windows. The script stages source under the UT2004 install and compiles with its `System\ucc.exe`.

This package is published alongside the optional versioned provider by `BTPlayerRepresentationVX\publish.bat`. It is also a compile-time and runtime dependency of ClientBTimes, so build or install it before building or running the main MutBestTimes packages.

The contract currently compiles and a separate consumer package that imports only this package also compiles with the native UCC toolchain. Provider spawning and Canvas rendering still need in-game verification before treating a distributed binary as frozen.
