# BTPlayerRepresentationVX

This is the versioned implementation of the player representation framework. `VX` is the source package placeholder. The Windows and Linux build scripts compile that source package and rename the resulting `.u` to `BTPlayerRepresentationV<suffix>.u`, using this package's own `PackageVersion.txt`. It is versioned independently from ClientBTimes.

The package depends on the permanent `BTPlayerRepresentationContract` package and has no dependency on BestTimes, TrialGroup or TrialGame. Maps and other long-lived consumers should compile against Contract only. Mods that register delegates or use the advanced layout API must compile against the matching versioned implementation package.

## Runtime activation

Install both the Contract package and the versioned implementation package. Set this in the client's `UT2004.ini`, replacing `V1a` with the installed representation package suffix:

```ini
[BTPlayerRepresentationContract.BTPlayerRepresentation]
ProviderClassName=BTPlayerRepresentationV1a.BTPlayerRepresentationProvider
```

The first Contract request discovers or spawns one local provider owned by the viewport's PlayerController. It is local-only, has no replication role and is destroyed with its level. When the setting is empty or the provider package cannot be loaded, the Contract renders the ordinary player name.

## Composition model

`BTPlayerRenderTypes` defines the versioned context, measurement, bounds and arranged-layout structures. Context tags are `name` values, so unknown tags remain usable and contributors can choose their own tags. Presentation style and context are separate fields. Capabilities and hover/selection/focus flags are available to contributors.

`BTRenderDelegate` is the reusable callback container. Its owner is required so a mod can unregister all callbacks during teardown. The callback flags make support, measurement and rendering independently optional.

`BTPlayerRepresentationProvider` exposes `Register`, `Replace`, `Unregister`, `UnregisterOwner`, `RestoreDefaultPlayerName`, `GetContributorCount`, `SetElementSpacing`, `MeasureContext`, `Arrange` and `RenderArranged`. The default `PlayerName` contribution is registered during provider initialization.

- Identifiers are unique. A duplicate `Register` returns false; `Replace` only replaces an existing identifier with a delegate using the same identifier.
- Mutations during measurement or rendering return false (or zero removals). Apply registration and spacing changes outside those callbacks.
- Contributors are sorted only after registry changes by layer and then render priority. Equal priorities preserve registration order.
- Background padding uses the maximum requested inset on each edge. Backgrounds receive the final outer bounds.
- Horizontal contributors share a row within their render layer. Absolute sizing elements receive their measured bounds; non-sizing absolute overlays receive the content bounds.
- Overlays render last and do not enlarge the representation unless `bAffectsDesiredSize` is true.
- When constrained, optional contributors with the lowest `LayoutPriority` are removed first. Remaining horizontal content is constrained; the standard player name receives the remaining width and is clipped by Canvas while preserving its full UnrealScript color-coded string.
- Callbacks are invoked with Canvas state captured and restored. Measurement callbacks are also isolated from Canvas side effects.

`Arrange` returns a reusable `sPlayerRenderLayout`; `RenderArranged` rejects layouts made against an older registry revision. The Contract facade uses these methods internally and provides simpler `MeasurePlayerPresentation` and `RenderPlayerPresentation` calls.

## Example registration

`BTPlayerRepresentationExampleExtension` is compiled into this implementation package as a concrete example. It registers a context-gated scoreboard badge, a padded background, and a non-sizing overlay. Its optional name replacement shows that a contribution can replace the built-in name element without replacing the compositor. A consuming mod creates one extension object, calls `Install(Provider)`, and calls `Cleanup()` before releasing that owner; cleanup restores the built-in name contributor when the example replaced it.

Country flag assets remain consumer-owned. BestTimes keeps drawing its flag from its own country flag resources, then calls the Contract to render the colored player name into the remaining width. This keeps the standalone implementation independent of Trials data packages.

## Build and verification

Build the two packages independently from the MutBestTimes build:

- Run `BTPlayerRepresentationContract\Make.bat` to build the permanent Contract package.
- Run `BTPlayerRepresentationVX\Make.bat` to build the versioned provider after Contract.
- Run `BTPlayerRepresentationVX\publish.bat` (or `sh BTPlayerRepresentationVX/publish.sh`) to build both packages and prepare the separate release under `out/BTPresentation/System/`.

The repository root `Make` and `publish` scripts do not build, version or bundle these packages. ClientBTimes still requires the Contract package to be present in the UT2004 `System` directory when compiling and running; the versioned provider is optional and is loaded through the Contract setting. The current implementation has compiled with Windows UCC. Live provider discovery, Canvas clipping and map travel should still be exercised in game before declaring the shared contract frozen.
