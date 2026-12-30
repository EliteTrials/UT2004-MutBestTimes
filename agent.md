# MutBestTimes: codebase analysis and agent rules

The source notes in this guide were last inspected on 2026-10-21. Treat paths and subsystem descriptions as leads, then verify the current implementation before changing a subsystem. Paths below are relative to the repository root.

## Project and source boundaries

MutBestTimes is an Unreal Tournament 2004 mod written primarily in Unreal Engine 2 UnrealScript. It implements competitive trials, records, rankings, ghosts, progression, inventory, achievements, and GUI integration. An optional Python process provides Discord integration.

| Area | Source and responsibility |
| --- | --- |
| Gameplay integration | `ServerBTimes/Classes/MutBestTimes.uc`: mutator lifecycle, player hooks, mode selection, accepted times, rewards, and subsystem coordination. |
| Game modes | `ServerBTimes/Classes/BTServer_Mode.uc` and its derivatives: Regular, Solo/Supreme, Group, Bunny, and Invasion behavior. These are objects `within MutBestTimes`, not independent actors. |
| Persistent data | `BTServer_PlayersData.uc`, `BTServer_RecordsData.uc`, `BTPlayersDataManager.uc`, and `BTRecordsDataManager.uc` under `ServerBTimes/Classes/`. |
| Rankings and queries | `BTRanks.uc`, `BTRanksList.uc`, and the server `*Replicator.uc` classes; matching client query actors live in `ClientBTimes/Classes/Scoreboards/`. |
| Ghosts | Server `BTGhostManager.uc`, `BTGhostRecorder.uc`, `BTGhostSaver.uc`, `BTGhostPlayback.uc`, and `BTGhostData.uc`; visual pawns and markers in `ClientBTimes/Classes/Ghost/`. |
| Client state | `BTClient_MutatorReplicationInfo.uc`, `BTClient_LevelReplication.uc`, and `BTClient_ClientReplication.uc` under `ClientBTimes/Classes/`. The latter inherits from `BTClient_DiscordLinkReplication.uc`. |
| Client presentation | `ClientBTimes/Classes/UI/`, `Scoreboards/`, and `MapVoting/`; GUI components, HUD/scoreboard drawing, and client settings. |
| Discord game integration | Server `BTDiscordUtils.uc` supplies static integration functions; `BTDiscordAuth.uc` owns one connection's authentication state; `BTDiscordRecordNotifier.uc` transports record events independently. |
| Discord service | The Python Discord service is outside this checkout. Locate its current companion repository and instructions before changing or testing it. |
| Third-party mod API | `BTAPI/Classes/BTService.uc` provides the optional server-side API for other UT2004 mods; see `BTAPI/README.md`. |
| Native HTTPS bridge | `NativeHttpsBridge/` contains the optional native server module and its build notes. The loopback relay remains the default path. |
| Build and distribution | Root and package `Make.bat`/`Make.sh`, `Scripts/Install-dev.*`, and `publish.*`. `Assets/Brand/` contains supplied artwork rather than automatically imported game textures. |

## How to analyze and change code

- Trace an affected feature from the server event or client command through its data changes, replication/delegates, and UI. Inspect actual callers before changing a signature or public accessor.
- Prefer the existing mode, manager, replicator, or utility boundary. Do not add another feature's implementation to `MutBestTimes` when a dedicated subsystem can own it. Keep mutator hooks as coordination and forwarding calls where practical.
- Treat initialized core references such as `MutBestTimes`, `PDat`, `PDatManager`, and `RDat` as required invariants in normal record and achievement flows. Do not add defensive `none` checks for these guaranteed objects; keep null guards for genuinely optional dependencies and nullable external inputs.
- Do not add index bounds checks for internal arguments when the caller guarantees the index is valid. Keep bounds checks where they protect external or otherwise untrusted indices, and inspect callers before deciding.
- Stateless Discord integration belongs in `BTDiscordUtils` static functions with an explicit mutator argument. Keep timers, sockets, and per-player mutable state in the dedicated actors. Preserve the small login delegate adapter and public auth accessors unless deliberately changing their API.
- Preserve mode inheritance and `Outer` ownership. `BTServer_Mode.NewInstance` creates the mode with the mutator as its outer and initializes it. Detection uses the ordered `TrialModes` list; reordering can change which mode wins.
- Use UE2 UnrealScript syntax and existing engine facilities. Do not introduce UE3/UE4/UE5 APIs or assume modern UnrealScript container, networking, or language features.
- Avoid unnecessary local allocations and per-call work in hot-path events such as `Render`, `PreRender`, `PostRender`, `Tick`, `KeyPress`, and `KeyEvent`.
  UnrealScript does not inline functions, so guard optional or configuration-dependent work before calling the helper (for example, `if (bEnabled) { RenderFoo(); }`) instead of calling it every frame and checking inside the helper.
- Follow the surrounding file's formatting and naming. Preserve `defaultproperties`, `config`/`globalconfig`, `dependson`, `within`, asset imports, and custom operators when moving code. In particular, operators defined in `MutBestTimes` are not automatically available to an `Object` utility.
- Keep unrelated working-tree changes intact. An analysis or documentation task should not silently fix gameplay, migrate saves, install dependencies, or rewrite build scripts. Record observed limitations separately from proposed changes.

## UnrealScript formatting rules

These rules use `ClientBTimes/Classes/Scoreboards/*.uc` as the style reference, particularly `BTGUI_QueryDataPanel.uc`, `BTGUI_RecordRankingsMultiColumnList.uc`, `BTGUI_RecordRankingsScoreboard.uc`, and `BTGUI_PlayerRankingsReplicationInfo.uc`. The examples below define the preferred formatting where those files have legacy variations. Use it for new or rewritten code; preserve surrounding style in untouched code and avoid unrelated formatting changes.

### Layout and declarations

- Start with the class declaration unless the file already has a header or required directives. Use `class ClassName extends BaseClass;`. Put additional class specifiers such as `abstract` on indented continuation lines, with the semicolon on the last declaration line.
- Put function, struct, enum, `replication`, and `defaultproperties` braces on separate lines. Put a control-flow opening brace on the condition line, for example `if (integer == 0) {`; its closing brace occupies its own line. Close structs/enums with `};`, but do not add a semicolon after a function or `defaultproperties` block. Preserve existing inline struct declarations rather than expanding them incidentally.
- Use four spaces per indentation level for new and modified code; do not add tabs. Existing source may contain tabs, but do not reformat untouched code solely to normalize indentation.
- Keep declarations, delegates, replication rules, function bodies, and `defaultproperties` separated by blank lines. Leave one blank line between functions and between meaningful statement groups, including after a function's local declarations and before a distinct return or other exit action. In a block, keep a state-changing statement and its following return as separate groups when both need emphasis. Do not insert blank lines between every statement.
- Declare locals at the start of the function, before executable statements. Group closely related variables of the same type, for example `local float xl, yl;`, rather than combining unrelated declarations just to save lines.
- Keep variable specifiers with the declaration: `var private automated GUIButton QueryButton;`. For a related multiline declaration, put the type on the first line and indent each variable below it; separate names with commas and finish the last with a semicolon.
- Preserve the file's existing line endings; the reference files use CRLF. Do not add trailing whitespace, and keep a final newline.

### Names, parentheses, and expressions

- Use PascalCase for class/function/delegate names and generally for member variables; use lower camelCase for new descriptive locals and parameters. Keep the `b` prefix on booleans. Preserve established abbreviations (`CRI`, `PRI`, `C`, `X`, `Y`, `W`, `H`) and names required by existing APIs instead of renaming them for consistency.
- Name new BestTimes classes with the `BT` prefix and a descriptive PascalCase role (for example, `BTRoundStartListener`). `BTServer_` is a dated legacy prefix; retain it for existing classes, but do not use it for new classes.
- Do not pad function declaration or call parentheses: `function ApplyData(BTQueryDataReplicationInfo queryRI)`, `super.ApplyData(queryRI);`, `Free()`, and `super.Free();`.
- Put one space between a control-flow keyword and its opening parenthesis, with no padding inside: `if (CRI == none) {`, `switch (column) {`, `while (condition) {`, and `for (i = 0; i < count; ++i) {`.
- Keep casts compact, as in `BTPlayerProfileReplicationInfo(queryRI)`, `string(i)`, and `float(value)`. Keep array subscripts and member access tight: `Ranks[i].PlayerId`.
- Put a space after argument/declaration commas and around assignment, comparison, and boolean operators in ordinary code. Use `none`, `true`, and `false` in new code, while preserving existing literal casing in untouched lines.
- Arithmetic and string concatenation have compact legacy forms in the reference files, such as `H*0.5`, `CellWidth-4`, and `int(value)$"h"`. Match the nearby expression style; do not mechanically respread every operator. Preserve the distinct meanings of `$` and `@`.
- Match numeric literal types to the intended arithmetic: use `x.0` or `xf` for floats and plain `x` for integers. UnrealScript does not optimize numeric constants to the operation's type, so a bare integer in float arithmetic can compile with an explicit conversion (for example, `1.0 * 1` becomes `1.0 * float(1)`). Avoid float literals in integer arithmetic for the same reason.
- Keep class/asset references tight: `class'BTClient_Interaction'.static.FormatTimeCompact(value)`, `Texture'BTScoreBoardBG'`, and `ColorModifier'Star'`. Preserve existing custom color notation such as `#0xFFFFFFFF` only where its operator/include is available.

### Blocks, wrapping, and comments

- Keep function declarations on one line when they fit comfortably. When a declaration needs wrapping, end its first line with the opening parenthesis. Put each parameter on its own line, indented by four spaces, and put the closing parenthesis immediately after the last parameter.
- Put `else` and `else if` on the same line as the preceding closing brace: `} else {` and `} else if (condition) {`. Use braces for multi-statement bodies. A short single-statement guard may omit braces when matching the surrounding code, but place its statement on the next indented line, not beside the condition.
- Indent `case`/`default` labels one level inside `switch`, and their statements another level. Separate substantial case bodies with blank lines. Keep `break;` or an intentional `return` explicit.
- Wrap long calls or conditions at meaningful boundaries with one additional indentation level. Boolean continuation lines begin with `&&` or `||`. Long calls may group related arguments on a continuation line or place arguments on separate lines; a fully expanded call's closing `);` aligns with the call's starting line.
- Do not invent a fixed line-length limit from this folder: it contains long property tuples and strings. Wrap for readability without changing string contents, expression precedence, or GUI bindings.
- Use `// ` for explanatory comments and place them immediately above the relevant statements. Keep short end-of-line notes where useful. Preserve existing documentation and inline flag annotations such as `/**RFLAG_CP*/`; do not add decorative headers or commented-out alternatives to imitate historical leftovers.

### Replication and GUI defaults

- Format `replication` as a separate brace-delimited block. Indent `reliable if (condition)` once and its replicated member/RPC list another level. Multiline lists use commas between entries and a semicolon on the final entry.
- Put `defaultproperties` after the functions, apart from required trailing directives already present in a file. Unlike executable assignments, defaults use compact `Name=value` syntax without semicolons.
- Use compact indexed and struct defaults: `DataRows(0)=(Caption="Time",Bind=Time,Format=F_Time)`. Default-property array indices use parentheses; executable array access uses brackets. Do not apply ordinary expression-spacing rules inside property tuples.
- Indent a `Begin Object Class=GUIButton Name=oQueryButton` declaration one level inside `defaultproperties`, its assignments another level, and `End Object` back to the declaration's indentation. Prefer this capitalization for new blocks while retaining existing variants in edited blocks.
- Bind a named GUI subobject immediately after `End Object`, for example `QueryButton=oQueryButton`. Separate different component definitions and related property groups with blank lines. Preserve callback/property names and component declaration order.

Example combining the preferred layout and spacing (illustrative formatting, not a request to add this class):

```uc
class BTGUI_ExamplePanel extends GUIPanel;

var private automated GUIButton QueryButton;

delegate OnQueryPlayer( coerce string playerId );

function ApplyData(BTQueryDataReplicationInfo queryRI)
{
    local BTPlayerProfileReplicationInfo playerRI;

    playerRI = BTPlayerProfileReplicationInfo(queryRI);
    if (playerRI == none) {
        return;
    }

    QueryButton.Caption = playerRI.PlayerId;
}

defaultproperties
{
    Begin Object Class=GUIButton Name=oQueryButton
        WinWidth=0.48
        WinHeight=0.09
        Caption="View Player"
    End Object
    QueryButton=oQueryButton
}
```

## Records, identity, and save compatibility

- Distinguish array indices, player IDs, and displayed ranks explicitly. `FindPlayerByID` returns a zero-based array index or `-1`; `CreatePlayer` returns an index plus one. Record `sSoloRecord.PLs` stores the index plus one, with zero meaning no player. Validate before subtracting or indexing.
- `Rec[mapIndex].PSRL` is the time-ordered per-map leaderboard. Use its insertion/search helpers and preserve the ordering and index conversions. A record's current array position is not a durable identity.
- Follow `SubmitPlayerTime` and `SetSoloRecordTime` when changing acceptance or record side effects. Preserve the distinction between first completion, improvement, tie, and slower finish. Completion rewards and accepted-record rewards have different hooks.
- Keep the measured elapsed time when saving records and use the stored float for rankings, ties, and medal eligibility. The three-decimal record and two-decimal live timer formats are presentation rules.
- Use named record flags and preserve their meanings: checkpoint `0x01`, replication-only unranked/star/requester-has-record `0x02`/`0x04`/`0x10`, and ghost `0x08`. The requester-has-record bit is per-request and must never be persisted. Do not repurpose bits or persist presentation-only flags without tracing their consumers.
- Players and records are Unreal data objects loaded/created and saved through the data managers and `Level.Game.SavePackage`. Treat struct layouts, object/package names, versions, and conversion functions as compatibility-sensitive. Schema changes need an explicit migration strategy and validation against copied legacy data.
- Prefer separate GUID-keyed metadata for independent features instead of expanding the legacy player struct unnecessarily. Discord uses `DiscordAccounts` alongside `Player`; preserve that independence and case-insensitive GUID lookup.
- Never use live players-data, records, ghost packages, or the bot database as disposable test fixtures. Use temporary objects, temporary databases, or copies. Do not renumber or remove saved identities as incidental cleanup.

## Client/server and lifecycle rules

- Keep times, records, rewards, inventory changes, permissions, and authentication authoritative on the server. Derive the requesting player from the owning connection; do not trust a client-supplied player identity or GUID.
- Review each replication condition and RPC direction. Public scoreboard/profile fields and private owner UI state are different audiences. Preserve ownership restrictions and local-player checks for clipboard and travel actions.
- Client package classes contain shared presentation/data definitions, but server packages must not become client runtime dependencies. A new client-visible field or RPC requires reviewing both package sides and the client version references.
- Preserve delegate signatures and setup order. Updating an actor's fields alone may not deliver a UI update: inspect the appropriate RPC, callback, or `NetUpdateTime` handling.
- Check nullable actors, PRI/pawn availability, destruction, logout, and map travel in asynchronous code. Stop or release owned timers/sockets and avoid an old request clearing a newer connection's state.
- Keep expensive work bounded. Record queries are paginated and sent incrementally; ghost saving uses a queue processed over ticks. Do not replace these with unbounded work or blocking network/file operations in a gameplay tick.
- Preserve ghost sampling, frame/rotation encoding, map/sublevel identity, package naming, dirty tracking, and old-format conversion. Test loading and playback as well as recording when changing ghost persistence.

## Discord-specific invariants

- Keep the authenticated HTTP bridge on loopback. The UnrealScript side uses LibHTTP; the Python process handles Discord's modern network transport. Do not expose the bridge or put Discord bot credentials into client code or compiled defaults.
- `ApiKey`/`api_key` is a private shared secret, separate from the Discord bot token. Keep matching values in private runtime configuration. Application IDs and Discord public keys are not substitutes for either secret.
- Treat configuration as potentially sensitive wherever it lives. Verify the current path and Git tracking/ignore status before reading or staging it. Never dump complete private configs, log tokens, or blanket-stage credentials.
- A persisted GUID/account link is not proof that the current connection is authenticated. Preserve server-side challenge binding, expiry, confirmation/redemption, periodic verification, unlink revocation, and reconnect restoration. Consume the `BTDiscord` travel option once and clear it from subsequent URLs.
- Keep the public profile and private codes/session/return tokens separate. Public embeds must not reveal GUIDs or authentication data. Sanitize game names and escape Discord formatting/mentions.
- Preserve the bridge's form encoding and response protocol, including empty profile fields, CRLF-terminated replies, explicit connection closure, and response-line processing for the legacy HTTP socket. Update both endpoints and tests together if changing the protocol.
- Capture the previous record holder before inserting/reordering records. Only a faster first-place takeover sends the previous holder a lost-record DM; beating one's own record sends only the success DM. Resolve disconnected holders by saved GUID, not player-controller availability.
- Keep public channel posts independent of account linking and private DM preferences. A takeover creates one public announcement; the previous holder's notification stays private. A blocked DM must not prevent channel delivery or gameplay.
- Preserve stable event IDs across retries, persistent queues, recipient/preference rechecks, queue limits, and suppression of uncertain sends on restart. Do not promise exactly-once network delivery or blindly replay a send with an unknown outcome.
- Use mocked Discord clients/sends in automated tests. Do not start the real bot or publish test notifications merely to validate local code.

## Build and packaging rules

The checkout is expected at `<UT2004Root>/MutBestTimes`, beside the installation's `System/` and asset folders. The build writes staging sources and outputs outside the checkout into that installation; it is not a self-contained modern SDK build.

Run from the repository root:

| Task | Windows | Linux |
| --- | --- | --- |
| Install development texture | `Scripts\Install-dev.bat` | `sh Scripts/Install-dev.sh` |
| Build BTPresentation separately | `BTPlayerRepresentationVX\publish.bat` | `sh BTPlayerRepresentationVX/publish.sh` |
| Validate installation and build client, then server | `Make.bat` | `sh Make.sh` |
| Build and assemble MutBestTimes distribution | `publish.bat` | `sh publish.sh` |

- Required tooling is the native UT2004 `System/ucc.exe` or executable `System/ucc-bin`, with engine packages and `TrialGroup.u`. The client and server use their own `make.ini` dependency lists. Do not substitute a modern Unreal compiler.
- The client compiles under `ClientBTimesVX` and is renamed to the release filename. Keep `VX` unchanged. `ClientBTimes/PackageVersion.txt` is the client package suffix; ordinary `Make.*` builds must not change it. `BTPlayerRepresentationVX/PackageVersion.txt` independently controls the provider package suffix. Both use `V<number><a-z>` values and have separate version histories. `publish.*` in `BTPlayerRepresentationVX` advances only the provider version and emits Contract plus provider under `out/BTPresentation`; root `publish.*` advances only the client version and emits the MutBestTimes distribution. Root `Make.*` requires the Contract package to be installed in `System` but does not build either presentation package. Client and server Make scripts increment `BTClientBuildRevision` in `BTClient_Interaction` and `BTServerBuildRevision` in `MutBestTimes` respectively. The server version constant remains unchanged during ordinary builds; server version strings append `+BTServerBuildRevision`. Staged server sources resolve `@CLIENT_PACKAGE_VERSION@` from the active client package suffix.
- Package builds flatten `.uc`/`.uci` files into staging `Classes/` directories. Keep basenames unique across each package's source subfolders. Edit repository sources, not the generated installation copies.
- Client `Resources`/`Textures` staging is initialized only when the staged `Resources` directory is absent. Asset changes require checking that staging contains the new files; a source-only rebuild may reuse old assets.
- A running game or server can lock package files. The Windows server script does not explicitly fail when deleting an old `.u` fails, so a successful command exit alone can leave stale compiled output. Check compiler analysis/export messages and output freshness. Report a lock or use an isolated build; do not terminate the user's game/server without task authorization.
- Keep `.bat` and POSIX `.sh` behavior aligned. Quote paths, preserve case-sensitive filenames on Linux, and propagate failures. Windows-only validation is not evidence of Linux runtime testing.
- `publish.*` assembles `out/System`, `out/Textures`, and `out/Web`; it does not deploy a server. Preserve the explicit distribution allowlist. Do not add private server configs, bot configs/databases, logs, or save packages to release output.

## Verification and reporting

- Documentation-only changes need reference/path review and `git diff --check`, not a game rebuild or a real Discord connection.
- Compile affected UnrealScript packages after code changes; compile client before server when shared classes, replication, or versioned client references change. Confirm that new code was actually compiled rather than an existing package reused.
- For persistence, index conversion, or record-owner changes, use focused native commandlet checks with temporary data where practical. Compilation alone does not establish multiplayer behavior.
- The Python Discord service source and its test suite are outside this checkout. Do not use stale `DiscordBot` paths here. Locate the companion repository and follow its current dependency and test instructions. Use mocked clients and sends, and do not start the real bot or publish test notifications for local validation.
- Select relevant in-game checks: dedicated server plus a client for RPC/UI behavior, another client for public/private replication, reconnect/map travel for sessions, affected modes for time acceptance, and record/replay for ghosts. Use copied saves for migrations.
- Inspect the specific local launch script before using it. Available scripts can contain machine-specific maps, mods, credentials, and launch settings, so do not treat them as portable fixtures or copy their values into shared documentation.
- Report what changed, which checks actually ran, and what remains unverified. Distinguish compilation, mocked bot tests, Linux shell review, and live multiplayer/Discord tests. Never describe a staged package as installed or a local code change as a restarted service.

For modes and build usage, read `README.md`. For Discord service work, use the documentation in its current companion repository. Update these instructions when code changes invalidate an invariant or workflow.
