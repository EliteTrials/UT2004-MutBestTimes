# Playtime validation on UT2004 3374

## Windows dedicated server results

Tested build 3374 (128.29) with a real loopback client, MutBestTimes and STR-TechChallenge-01-C. The separate probe package compiled with zero errors and warnings. The client logged some HUD and asset warnings in the disposable install. This check covers server state, not rendering. The trace contains only probe events.

| Time dilation | Level calendar (s) | External stopwatch (s) | Level.TimeSeconds delta (s) |
| --- | ---: | ---: | ---: |
| 1.10 | 1.010 | 1.003 | 1.110 |
| 0.50 | 2.517 | 2.525 | 1.250 |
| 2.00 | 2.501 | 2.507 | 5.000 |
| 1.00 | 19.059 | 19.044 | 19.060 |

These are intervals between samples at stable speed. The observer uses Python perf_counter and polls a flushed log every 20 ms, so small differences include scheduling and log latency. A deliberate stall measured 200 ms on both clocks. All 54 Clock/UnClock intervals on the first load returned an implausible value around 1.84e15.

Use the calendar for UTC anchors after offset validation. It can change when system time changes. For elapsed time expose a process-relative monotonic sample via BTNativeHttps, e.g. steady_clock in milliseconds with an explicit rollover contract. Keep arithmetic in bounded integers. Do not convert large millisecond counters to floats or use UnrealScript float remainder. Verify the new source against this probe on Windows and Linux before rollout. This run does not cover clock corrections, midnight, long uptime or Linux.

## Participation decisions from the trace

- During login the local slot went from -1 to 0 while the player was still waiting at the briefing. Require a fully initialized human identity and latch entry on actual play. Slot 0 is valid. PlayingLevel remained None on this single map.
- Two checkpoint saves succeeded, restoring checkpoint 1 entered practice, and the same slot remained in practice through death and respawn. Maintain participation through these changes even when Pawn is absent.
- Deliberate spectator mode had bOnlySpectator=True and bIsSpectator=False. Return to active status first passed through PlayerWaiting with bOnlySpectator=False and bIsSpectator=True. Stop on explicit spectator entry and resume on actual re-entry. Never gate every sample on pawn presence or either flag alone.
- Reconnect emitted logout, then unresolved slot, resolved slot 0, briefing and active play. Close that interval and resume the same identity's current visit. A new controller does not mean a new visit.
- The ServerTraveling callback preceded logout by 3.996 seconds. Freeze once there before save/teardown. Ignore subsequent departing callbacks. The same map loaded with a fresh mutator instance and login. Start a new session.
- These are observed signals. Visit deduplication, simultaneous players, bots, downloads, sublevel routing, actual run completions, persistence and delivery still need collector tests.

## Reproduction

Run the saved trace check from MutBestTimes with Python 3.

    python Tests/Playtime/check.py Tests/Playtime/windows-3374.txt

For a fresh run use only a disposable dedicated server and client. The fixture changes speed, stalls the game thread, controls the connected player, changes checkpoints, reconnects and travels. Never install on a public server. Use fresh saves, no production credentials, no uplink, no online submissions and local package paths. Keep map assets read-only.

1. Copy the BTPlayProbe directory alongside System in the test root. Add EditPackages=BTPlayProbe after the matching client and server packages in the test build INI. Compile with UCC editor.MakeCommandlet using that INI. Include the matching client package in ServerPackages. The probe stays server-side.
2. Start the observer before UCC with fresh paths. The trace file is created exclusively.

       python Tests/Playtime/check.py new-trace.txt --observe PATH_TO_TEST_SYSTEM/probeRun.log

3. In the disposable System directory launch the dedicated server.

       ucc.exe server "STR-TechChallenge-01-C?game=UT04TrialGame.UT04Trial_SoloGameInfo?Mutator=ServerBTimes.MutBestTimes,BTPlayProbe.BTPlayProbe?ProbeOnly=1?NumBots=0?NoBots=1?QuickStart=1" -port=19784 -multihome=127.0.0.1 -lanplay -nohomedir -forcelogflush -log=probeRun.log

4. Connect one fresh client as soon as the server starts sampling. Use separate client INIs. Let the probe drive the game without input. The first map travels at 23.5 seconds.

       UT2004.exe "127.0.0.1:19784?Name=Playprobe?SpectatorOnly=0" -windowed -nosound -nosplash -nullrender -nohomedir -userini=ProbeUser.ini -ini=ProbeClient.ini -log=probeClient.log

5. Close the test processes after the observer reports. On a faster machine adjust the bounded stall loop if the measured delay is under 50 ms. Repeat with the Linux 3374 dedicated binary and a local client on the same host before accepting Linux timing.
