# Restoring player profiles and Supreme maps

Deploy the Trials backend before replacing ServerBTimes.u. No migration or client package update is required. Use the existing server-specific credentials and enable record submission.

* For a fresh server, let the scheduled pull finish or run `mutate BTRecordSync pull`.
* For a server that already imported plain names, run `mutate BTRecordSync profiles` once as an administrator. This requests a full replay of the group change feed, so allow time for large groups. It applies ordinary record updates and deletions too. It does not force a medal upload or submit historical times as new scores.
* Wait for `Pull complete.` in the server log. Leave the local player and record saves in place.

Colors and country codes come from the metadata on current personal bests. A replay can fill missing information even if the time is unchanged. Names learned from a local login retain their formatting. Records without color or country data cannot supply it.

The voting catalogue refreshes after each saved import window. At the end of the pull, the server checks group hub relationships against installed package names and MD5 hashes. A matching hub can appear before anyone plays it. The loaded map keeps its own objectives. The ranked and difficulty overrides still require `bSyncMapSettings`. Hub discovery works independently.

If a hub is missing, check the installed package version and whether any group server has published its links. Run `mutate BTRecordSync versions` on a server with verified saved links, or load that version once on a publishing server. Then pull again on the receiving server. Each sublevel has its own best time.
