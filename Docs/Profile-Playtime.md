# Profile playtime

Apply the Trials migrations before updating servers. Use server-specific credentials and enable record submission in BTOnlineService. Run these as a game administrator, waiting for each scan to finish.

```text
mutate BTRecordSync versions
mutate BTRecordSync activity
```

Versions publishes the game database's cumulative board hours, including known sublevels. Activity imports cumulative player hours for dated players and for undated players with at least 0.01 hours. Undated rows never create a login or change ranking eligibility. This works even if a live login already supplied a newer date. Login and logout refresh player totals. Repeat versions to refresh map totals. Totals sum each origin in the selected group. If two installations started with copies of the same historical counters, their shared history can be counted twice.

## Time on map

Expanded records show the competitor's cumulative participation on that board across the group, including later visits. Historical totals cannot reconstruct how long a player spent on a particular course. Missing data displays as “Not tracked”.

BTOnlineService.PlaytimeIntervalSeconds defaults to 60. Set it to 0 to disable participation uploads or to at least 10 to choose an interval. Restart the map after changes. The server samples human players twice per game second, starts on a playable spawn, includes death and practice, and pauses for spectators. It credits the active sublevel when present. Durations use calendar milliseconds with midnight rollover and discard backward jumps and gaps over one minute. Clock adjustments and long stalls can affect accuracy.

The server checkpoints on the interval, logout and travel. Each checkpoint reports cumulative seconds per player, map version and map load. Replays use the highest value. A crash can lose time since the last checkpoint. The separate BTPlaytimeOutbox.ini contains player identifiers and should be kept private. The queue holds up to 512 batches. If delivery fails, resolve the configuration or identity conflict and use `mutate BTRecordSync retry`. A full queue can lose unreported time on travel.
