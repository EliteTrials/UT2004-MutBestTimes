# Restoring player profiles and Supreme maps

Deploy the Trials backend and run `php bin/cake.php migrations migrate -p Trials` followed by `php bin/cake.php rebuild_ratings` before replacing ServerBTimes.u. No client package update is required. Use the existing server-specific credentials and enable record submission.

* For a fresh server, let the scheduled pull finish or run `mutate BTRecordSync pull`.
* For a server partway through a legacy replay, a restored save, or missing player profiles, run `mutate BTRecordSync snapshot` once as an administrator. Stop a running pull first. The command starts a new snapshot even if one is already saved on the backend.
* After an interruption use `mutate BTRecordSync pull` to resume. If you used `stop`, use `mutate BTRecordSync resume` to restore scheduling.
* Wait for `Pull complete.` in the server log. Leave the local player and record saves in place.

## Snapshot and incremental changes

Deploy the Trials migration `20270118000000_AddRecordSnapshots` before updating the game server. Use a unique RecordServerKey for each peer. The backend remembers each peer's progress. Existing synchronized servers continue with incremental changes.

The first snapshot reconciles deletions, then sends one fastest current PB per player GUID, map and mode across the group. Existing faster local times are preserved. The server saves both data packages before confirming each window of up to 64 pages. The log reports snapshot positions separately from change IDs. Once the snapshot is saved the same pull applies changes made since the snapshot began. No historical run or ghost is removed from the backend.

With group rankings enabled, the first pull after startup or map travel fetches rating samples and player activity first. The server applies samples as pages arrive and saves samples for boards that the snapshot has yet to create. The first upgraded pull rechecks older samples once. The normal settings check at the end catches changes made during the pull.

Medal uploads run independently after calibration. `mutate BTRecordSync profiles` requests a new snapshot. `mutate BTRecordSync medals` schedules a background re-upload without resetting record progress. See [medal sync](Medal-Sync.md).

## Group ratings

Use the same setting on every server in the group. It defaults to enabled for servers configured for record sync.

```ini
[ServerBTimes.BTOnlineService]
bUseGroupRankings=True
```

Run `mutate BTRecordSync pull` or wait for the scheduled pull. The first pull downloads calibration samples and the active player list. Changes take effect as the server finishes refreshing players in batches. Keep pulls enabled. Standings can differ while records or activity changes are pending.

* Overall, yearly and monthly rankings count qualifying group boards even when the map is absent locally. Historical boards remain eligible without an installation report. Voting still requires an installed map.
* The backend uses the latest live login across the group, falling back to imported activity. `TRIALS_INACTIVE_DAYS` defaults to 30. Set it to 0 to include everyone. The server saves group activity separately from local login dates.
* Equal scores use player GUID order so local player IDs cannot break ties differently.
* Set `bUseGroupRankings=False` to use local eligibility, rating samples and activity. Medal target sync and `bSyncMapSettings` remain independent.

## Profiles and hubs

Colors and country codes come from the metadata on current personal bests. A replay can fill missing information even if the time is unchanged. Names learned from a local login retain their formatting. Records without color or country data cannot supply it.

The voting catalogue refreshes after each saved import window. At the end of the pull, the server checks group hub relationships against installed package names and MD5 hashes. A matching hub can appear before anyone plays it. The loaded map keeps its own objectives. The ranked and difficulty overrides still require `bSyncMapSettings`. Hub discovery works independently.

If a hub is missing, check the installed package version and whether any group server has published its links. Run `mutate BTRecordSync versions` on a server with verified saved links, or load that version once on a publishing server. Then pull again on the receiving server. Each sublevel has its own best time.
