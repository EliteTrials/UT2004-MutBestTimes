# Centralized Trials playtime

Implementation plan for MutBestTimes, the CakePHP Trials plugin and the shared BestTimes frontend. All proposed classes, fields and commands below are new unless identified as existing.

## What we have today

| Existing path | Meaning and constraint |
| --- | --- |
| MutBestTimes.ServerTraveling → RDat.Rec[UsedSlot].PlayHours | Loaded map time in floating-point hours from Level.TimeSeconds, including empty time. A crash can miss the final increment. |
| BTLevelActivityTracker.PlayerChangedLevel / FlushActive | Adds simulated hours while a distinct sublevel has an active player. Skips UsedSlot. Parallel sublevels can overlap. |
| ProcessPlayerLogout → PDat.Player[].PlayHours | Login-to-logout game time across maps. Used by player displays and achievements. Cannot reconstruct time by map or exclude spectators retrospectively. |
| BTRecordSync → RecordIngestion → RecordsController → MapsPage.vue | Version sync overwrites trials_boards.play_centihours with truncated hundredths of an hour. Discovery sums these across member boards. This is a changing board total, not a series of per-version samples. |
| BTPlayerIdentityLink → PlayerIdentity.resolve | The authenticated server and one-based local player ID identify a row in trials_player_identities. Its player_id leads to a canonical player. The GUID detects reuse and helps find legacy records. |
| BTRecordOutbox → BTDiscordRecordNotifier | Persists form bodies by host and server key, limits them to 2,048 characters and retries asynchronously. A rejected head can pause the entire record queue. |

Keep all six paths working. Add a separate playtime service over the existing authenticated transport. Do not trigger records, medals, Discord jobs, rating refreshes or changes to trials_player_activity. No separate daemon, historical player-map save or new fields on persistent player objects.

## Counting rules

The unit of collection is **one loaded map on one authenticated server**. Start once when the physical board is initialized, even if empty. Travel, reload and revote each start a new session. A round restart, run completion or level change does not.

| Metric | Definition |
| --- | --- |
| Server time | Real elapsed time from initialization through the last measured sample, once per loaded map. |
| Occupied time | Union of intervals with at least one eligible participant. |
| Player time | Sum of each eligible local identity's participation intervals. Count simultaneous connections for one identity on the same server once. |
| Visits | One per identity per loaded session with participation. Reconnecting or returning from spectating resumes it. A new loaded session counts again. |
| First and last played | Earliest start and latest measured end for a map. For a player use actual participation boundaries. Keep last occupied separate from last loaded. |

Count fully logged-in humans in normal and practice play, including checkpoints, death, respawn delays and temporary inactivity. Exclude bots, downloads, incomplete logins and spectators. No AFK threshold. Latch active participation on entry to play. On Windows 3374, bOnlySpectator identified deliberate spectating even while bIsSpectator was false. Wait through the briefing and PlayerWaiting on re-entry. Keep the latch across ordinary death and checkpoint restoration. PlayingLevel can be empty on a single map.

**Hub example.** STR-DustHub runs for 60 minutes. Two players spend the same 20 minutes in STR-Dust-03 and STR-Dust-04. The hub gets 60 server minutes, 20 occupied minutes, 40 player minutes and one session. Each child gets 20 occupied minutes and 20 player minutes, with one visit. A child has no independent server uptime. Show child activity as a breakdown and never add it back into the parent. Count one child visit per participating identity per child per session. A board loaded directly in a later version is a physical map for that session.

## 1. Establish identity, time and version boundaries

- Capture the same positive local ID used by BTPlayerIdentityLink in NotifyPostLogin. Never transmit a zero-based array index, display name as key, Discord ID or legacy leaderboard ID as the participant.
- The identity response already includes identity_id but the client currently retains only CanonicalId. Retain the identity reference transiently. Verify its server and local ID on ingestion. For offline joins retain the local ID and GUID evidence needed to resolve later through the existing identity checks. Allow unlinked competitors. Quarantine fingerprint conflicts for audited repair without assigning old playtime to a reused slot. Avoid updating display names or last-seen timestamps from stale retries.
- Bind each session to the physical board name, mode and package MD5 obtained through the existing map version path. Share RecordIngestion's board, hash redirect and version resolution. Resolve children through trials_map_sublevels for that parent version. An unknown hash or unresolved link stays pending for repair. Never guess the latest version or create a synthetic record.
- Use GetCurrentTimestamp / BTUnixTime.FromLevelClock for UTC anchors after checking TimestampUTCOffsetMinutes. Measure intervals separately. [Windows 3374 probe results](../Tests/Playtime/README.md) show that the calendar followed real elapsed time through dilation and a stall, but it can jump. All 54 native Clock/UnClock samples were invalid. Expose a monotonic sample through the existing BTNativeHttps package and verify it on Windows and Linux 3374. Do not substitute Level.TimeSeconds, the configured timer period or differences between wall-clock dates. Carry fractional remainders with bounded integer arithmetic and send cumulative whole seconds. Detect resets and log gaps without inventing time.

## 2. Define the backend contract first

Use the existing game record operation with a new kind=playtime. In DiscordController require a server-specific source from ServerCredentials, reject mismatched server_key and dispatch to a dedicated PlaytimeIngestion service before RecordIngestion. Use BTOnlineService encoding and the existing notifier write callback. Do not allow the shared game key alone.

Each form carries a random 128-bit session ID generated once per load, sequence, part index/count, immutable map descriptor and start timestamp, cumulative elapsed and occupied seconds, and a final flag. Entries carry scope (physical or child), identity reference, cumulative participation seconds, visit flag and first/last offsets. Include child occupancy separately. Encode compact ASCII entries and split by actual encoded length including headers, at most 2,048 characters per request. Never split a row. Reject oversized single rows visibly.

**Changed participants only.** Each sequence includes all scopes and identities changed since the last committed sequence, including disconnected players. Omission never means zero. Send an empty opening snapshot and periodic map totals even with no players. Freeze a sequence before sending. Later changes accumulate separately. Allow only one outstanding sequence per session and coalesce unsent changes.

1. Stage bounded parts durably by session, sequence and part number. Verify consistent headers, unique rows and content hashes. Acknowledge a partial receipt as staged, never committed.
2. Commit only a complete next sequence. Return the committed session and sequence after the transaction succeeds. A lost response must be safe to retry. An identical replay returns its acknowledgement. Reject conflicting duplicates, gaps and regressions without mutation. Tell the sender which sequence is needed.
3. The final sequence closes the session. Reject later writes except replay. Mark stale sessions interrupted after a documented grace period using backend receipt time. Never accrue time during silence. Accept a delayed contiguous final or backlog for that exact interrupted session within the retry window, without advancing another session or reopening a finalized one.

## 3. Persist and aggregate in Trials

Add a plugin migration with foreign keys, unique keys and indexed reverse lookups. Use BIGINT seconds for totals. Keep server provenance even if group membership changes.

| Proposed table | Key and purpose |
| --- | --- |
| trials_play_sessions | Unique session token, immutable server and physical map_version_id, start, last measured offset, last receipt, committed sequence, digest and status. |
| trials_play_parts | Unique session, sequence and part. Temporary staging for incomplete submissions. |
| trials_play_scopes | Session, version and scope type. Cumulative occupied time and boundaries for the physical map and participating children. |
| trials_play_participants | Scope and identity_id. Last cumulative seconds, visit and first/last offsets for delta calculation. |
| trials_server_map_play_stats | Server, version and scope type. Elapsed for physical maps, occupied and player seconds, sessions with that scope and boundaries. |
| trials_server_player_map_play_stats | Server, version, scope type and identity_id. Player seconds, visits and boundaries. Index identity-first profile queries and version-first top players. |

Use the plugin's DiscordDatabase transactional conventions. Serialize commits per session, including competing first inserts. Apply aggregate increments atomically in deterministic key order across sessions. Keep network calls outside transactions. Benchmark contention with record sync before expanding the existing global lock.

Validate nonnegative counters, ordered offsets, consistent origins and versions, occupied ≤ elapsed, each participant ≤ occupied, child activity within its parent, and plausible interval growth. Combined player time may exceed elapsed. Apply only differences from committed values. Increment session and visit counts once. Merge first/last timestamps with minimum/maximum, never arrival order. Roll back the entire commit on failure.

Keep aggregates keyed to originating identity rows. Resolve canonical roots through PlayerIdentity and superseded_by at read time. Group by canonical competitor before ranking or counting unique players. Use existing legacy_player_id mappings for legacy profile routes and handle ambiguous mappings explicitly. Linking, merges and audited corrections must change attribution without copying totals. Sum concurrent time on different servers as server participation, not unique wall-clock time.

## 4. Collect and deliver on the game server

Add BTPlaytimeTracker beside BTLevelActivityTracker. Sample before eligibility, membership or level changes. Integrate with NotifyPostLogin, player level changes, spectator transitions, ProcessPlayerLogout and ServerTraveling before teardown. Use an occasional connected-controller reconciliation for missed transitions. Never scan PDat history per tick. Track current-session counters only, including compact reconnect state. Release controllers immediately on logout.

Add an independent PlaytimeIntervalSeconds in BTOnlineService. Default to disabled during rollout, enable at 60 seconds per server. Keep SyncIntervalSeconds and record submission semantics unchanged. Reuse outbox persistence, destination checks, notifier retries and scheduling with a separate bounded playtime queue. Give gameplay writes priority. A bad telemetry request must never pause records or ghosts.

Persist pending data before sending. Remove only after a matching commit acknowledgement. Save the final measured snapshot locally before travel and drain on the next map without waiting for HTTP. Retry timeouts, 429 and server errors with capped backoff. Isolate permanent errors. Never auto-retarget pending submissions. Cap pending bytes, sessions, parts and retries. Reserve finalization space and alert before saturation. If exhausted, preserve accepted pending work, mark coverage incomplete and report the gap. A hard crash can lose unsaved intervals. Never extrapolate to restart time.

## 5. Read APIs and presentation

Use existing Trials API conventions, ServerGroup membership and server filters. Aggregate by logical board through existing group board matching and explicit map lineage, with an exact-version drill-down. Keep physical and child scopes distinct. Ownership changes never move facts. Use paginated aggregate queries and batch joins for discovery. Invalidate affected playtime summaries after commit, merge or lineage correction. Keep ranking caches independent.

- MapsPage.vue and mapTable.ts — keep legacy Hours sortable and clearly labeled. Offer tracked hours separately with coverage dates.
- MapProfile.vue — show server, occupied and player durations, sessions, distinct competitors, last activity, top players and server/version breakdowns. Hide inapplicable child uptime.
- PlayerProfile.vue — show group participation, visits, most played maps and last played with optional server filtering. Separate child detail from totals.
- ServersPage.vue — show occupied time, session count and most played physical maps after mapping the directory entry to an authoritative Trials server. Avoid matching by display name.

Share components between launcher and website. Format long durations without wrapping at 24 hours. Distinguish missing coverage from measured zero. Respect HistoryPage caching by refreshing stale summaries on activation without resetting filters, tabs, expanded rows or scroll.

**Historical decision.** Keep the existing play_centihours stream separate. One unit represents 36 simulated seconds. Neither an exact version split nor real occupancy can be recovered. Do not add it to tracked totals. If a frozen baseline is wanted, capture once per server and board at a documented cutover, preserve original units and provenance, and enforce uniqueness. Exclude later version rescans from that baseline.

## 6. Release gates

1. Prove the clock, eligibility transitions and hub example on 3374. Test empty servers, ten players for one hour (1 server, 1 occupied, 10 player hours), practice, checkpoints, death, spectating, reconnects and same-map travel.
2. Test authenticated multipart ingestion in the existing PHP harness and concurrent MariaDB connections. Cover duplicate and reordered parts, lost acknowledgements, regressing counters, wrong servers, interrupted commits, late finals, identity conflicts, merges, corrections and changed hub relationships.
3. Rehearse outage, restart, queue saturation and destination changes. Confirm record submissions, medals, ghost transfers, rankings, activity dates and legacy hours remain unaffected. Measure request sizes, save latency, queue depth and API timings during bulk sync.
4. Define retention for raw parts, participant rows and replay markers before enabling collection. Retain enough deduplication state to reject expired replays. Review privacy, deletion, backup and recovery procedures. Keep GUIDs and credentials out of public responses and logs.
5. Deploy migrations and backend first. Enable one test server, reconcile measured and stored totals, then enable a second group member. Validate profiles and navigation on both frontend builds. Publish coverage dates per server. To roll back, stop collection, preserve pending snapshots and keep the receiving endpoint available for draining.
