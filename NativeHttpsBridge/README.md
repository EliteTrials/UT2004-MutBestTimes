# Native HTTPS bridge

The optional server-side package sends the existing Trials Discord requests directly to the CakePHP HTTPS endpoint. It uses libcurl for TLS and runs network requests off the game thread. The existing loopback relay remains the default.

## Build the native library

Install CMake, a C++17 compiler and the libcurl development package with HTTPS support. Build for the **same architecture and ABI as the dedicated server**. Check the actual server executable with `file` on Linux.

~~~sh
cmake -S NativeHttpsBridge -B build/native-https -DBUILD_UNREAL_BRIDGE=ON -DBUILD_TESTING=ON
cmake --build build/native-https --config Release
ctest --test-dir build/native-https -C Release --output-on-failure
~~~

For OldUnreal 3374 Linux x86-64, select the matching ABI explicitly.

~~~sh
cmake -S NativeHttpsBridge -B build/native-https-3374 \
  -DBUILD_UNREAL_BRIDGE=ON -DBT_UT_LINUX_3374=ON
cmake --build build/native-https-3374 --config Release
~~~

The Linux 3374 ABI uses 32-bit `wchar_t` and dispatches through the exported
`GNatives` table. Do not enable this option for Windows or 3369. The resulting
`BTNativeHttps.so` requires the system `libcurl.so.4` with HTTPS support.

For Windows, select the matching Visual Studio architecture and supply the matching engine Core import library with `-DUT2004_CORE_LIBRARY=path/to/Core.lib`. For a 32-bit server, configure with `-A Win32`. On Linux the module normally resolves Core symbols from the running engine. If the target requires explicit linking, pass `UT2004_CORE_LIBRARY` with the matching library. Ensure the libcurl runtime and its TLS dependencies are available to the server process.

The default build uses the narrow declarations in `src/UnrealBridgeAbi.h`, based on the UT2004 3369 Core headers. They assume a Unicode engine with 16-bit `TCHAR` and the target compiler's native member-pointer ABI. Verify them against the exact server build. The optional `BT_USE_FULL_CORE_HEADERS=ON` and `UT2004_CORE_INCLUDE_DIR` use a compatible Core header installation instead. `UT2004_COMPILE_DEFINITIONS` and `UT2004_COMPILE_OPTIONS` allow target-specific ABI flags. No engine C++ build is required.

The local Windows x64 3374 preview exposes an additional unused argument on `FFrame::Step`. For that build, configure the narrow header with `-DBT_UT_FRAME_STEP_EXTRA=ON` and use its matching Core import library. Leave this option off for the 3369 signature.

## Build and install the UnrealScript package

1. Build the normal ServerBTimes package with the new `BTHttpsBridge` class using the project's usual mod build.
2. In a separate UT2004 build directory, put `BTNativeHttps/Classes` from this folder alongside `System` and put the newly built `ServerBTimes.u` and its dependencies in `System`. Run the matching UnrealScript compiler from `System` with `-ini` pointing to `NativeHttpsBridge/make.ini`. For example on Windows:

   ~~~powershell
   .\UCC.exe editor.MakeCommandlet -SILENTBUILD -AUTO -NOBIND -NOCONFORM "-ini=C:\path\to\NativeHttpsBridge\make.ini"
   ~~~

   The build directory must not contain source for ServerBTimes unless you intend to rebuild it. The package source must be in `../BTNativeHttps/Classes`. `-NOBIND` permits compiling the script before the native library is installed.
3. Install `BTNativeHttps.u` and `BTNativeHttps.so` on Linux, or `BTNativeHttps.dll` on Windows, into the server's `System` directory alongside `ServerBTimes.u`. Keep the library's exact package name and case. This is a server-only package. Do not put it in `ServerPackages`.
4. Verify the library loads on the target server. On Linux, inspect dependencies with `ldd` and exports with `nm -D`. The library must export the three `intUBTNativeHttpsRequestexec*` variables. The Linux 3374 build resolves `GNatives` and `FArray::Realloc` from the running Core library. A missing dependency or mismatched ABI can prevent the package from loading or crash the server.

## Enable

In `System/MutBestTimes.ini` set the following under `[ServerBTimes.BTDiscordAuth]`.

~~~ini
bEnabled=True
bUseNativeHttps=True
bNotifyRecords=True
Host=https://eliotvu.com/besttimes/api/v1/game
ApiKey=YOUR_64_HEX_CHARACTER_GAME_KEY
~~~

The key must match the configured game API key on the web host. Keep it private. Set `Host` to the game API base URL without a trailing slash. The bridge appends the requested operation and accepts any valid HTTPS host and base path. It verifies the certificate and hostname, refuses redirects and does not use proxies. If the server's libcurl cannot locate its CA certificates, set `BT_HTTPS_CA_BUNDLE` to a trusted PEM bundle in the game server's environment.

Restart the server, link an account from the Competitor Dossier, confirm in Discord, and verify the link and a record notification. To return to the relay, set `bUseNativeHttps=False` and restore the loopback `Host`.

## Tests and verification

`ctest` runs offline validation and cancellation tests. For a local TLS integration test, run `python NativeHttpsBridge/tests/local_tls_test.py path/to/https_client_tests` with OpenSSL on PATH. This checks trusted certificates, rejection of untrusted certificates and hostname mismatches, authorization, and redirect handling.

The native ABI and package loading still require a smoke test inside each target UT2004 server build. Test on a staging server first.

## Ghost archive

Update ServerBTimes.u, BTNativeHttps.u and the native library together. Linux 3374 x86-64
requires libcurl.so.4 and libcrypto.so.3 or libcrypto.so.1.1 at runtime. Windows x64 uses
BCrypt and libcurl-x64.dll. The server process must see the saves at ../Saves relative to its working directory.
Use the normal System working directory and a filesystem supporting hard links for restores.

Set bUseNativeHttps=True, Host=https://eliotvu.com/besttimes/api/v1/game, RecordServerKey
and the matching server-specific ApiKey in [ServerBTimes.BTOnlineService].
Configure TRIALS_GHOST_ROOT and TRIALS_RECORD_KEYS on the backend, then sync records first.

### Automatic uploads

Deploy the Trials backend with live event support before updating the game server.
With native HTTPS, server-specific credentials, bSubmitRecords=True and bUploadGhosts=True
(the default), every newly saved record ghost queues automatically. No initial scan is needed.
For local CakePHP testing, the rebuilt bridge also accepts the ghost endpoint at
`http://127.0.0.1:<port>/besttimes/api/v1/game` with `bUseNativeHttps=False`.
Cleartext remains restricted to that loopback ghost endpoint. Install the updated native
library and `ServerBTimes.u` together, then restart the game server.
Set bUploadGhosts=False in [ServerBTimes.BTOnlineService] to keep uploads manual.

The saver preserves the UVX as a hidden .bt-run-*.pending file using a hard link, falling back
to a copy. BTGhostSync.ini tracks the queue across travel and restarts. Keep both when moving
a server. The worker waits for the corresponding record acknowledgement and retries transient
failures independently of record submissions. Success removes the pending snapshot.
Rejected snapshots remain on disk for investigation. Check BTGhostSync in the server log.
A run without a saved recording still submits normally.

Run in the game console as an admin.

- `mutate BTGhostSync upload` archives BTGhost_*.uvx and BT_*.uvx. Existing uploads are checked by SHA-256.
- `mutate BTGhostSync download` restores missing packages from this server's archive, newest first. Existing files are never overwritten.
- `mutate BTGhostSync status` reports completed and skipped files. Upload totals include already archived files.
- `mutate BTGhostSync retry` resumes paused automatic uploads or retries pending work.
- `mutate BTGhostSync stop` cancels the worker. After map travel, cancellation or a network failure repeat the same command to resume.

The worker scans one file at a time. Files are limited to 64 MiB and ASCII basenames.
Movement frames are preserved exactly. The script receives progress messages only.
Use a fresh map load for playback after a restore if the engine already cached the package.

### Restore during record pulls

Deploy the updated Trials plugin first, then replace the server packages and native bridge together.
With native HTTPS and a server key configured, BTOnlineService defaults to bDownloadGhosts=True.
Run `mutate BTRecordSync pull` to queue linked ghosts for incoming current personal bests.
If a ghost arrives after its record, the next pull can pick it up. Pending restores survive map travel.
Use `mutate BTGhostSync status` to check progress. Automatic restores store each run as
`BT_Run_<history-id>_<player-guid>.uvx` in Saves. A faster run can start during the same match
even if UT2004 still has the previous recording open. Locally recorded and older downloaded
files remain on disk. Allow space for them when sizing the server. Manual downloads never replace files.

The current record selects the playback package. A deleted or superseded time is excluded from
automatic restoration. Its history and archived bytes remain on the backend. A local save made
before this change continues to use the original package name until a linked ghost is restored.

Downloads resume at full chunk boundaries and are checked before publication. BTGhostSync.ini
keeps pending restores through the next successful records database save. If the server exits
after downloading a ghost but before that save, it checks the file again on startup and restores
the link only if the run is still current. Preserve BTGhostSync.ini with the Saves directory.

New record submissions use three fractional digits. Previously rounded times remain unchanged.

### Automatic record sync

In MutBestTimes.ini, add the interval to the existing section:

```ini
[ServerBTimes.BTOnlineService]
SyncIntervalSeconds=120
```

With bSubmitRecords=True, a configured endpoint and RecordServerKey, network servers pull
after startup and map travel, then wait this many seconds after each completed pull.
Positive values below 10 use 10 seconds. Zero disables scheduled pulls, including startup.
Manual pulls and live submissions are independent. Initial bulk uploads still require
`mutate BTRecordSync start`. Live writes take priority. Failed pulls back off and retry.
Correct permanent write rejections before running `mutate BTRecordSync retry`.

When the restore queue is empty, a completed pull also checks one bounded page of earlier
current PBs with linked ghosts. This cycles independently of the change cursor, persists
in BTRecordSync.ini and sends no Discord notifications. It requires the updated Trials plugin,
native HTTPS and bDownloadGhosts=True.

- `mutate BTOnlineStatus` shows the latest record endpoint response, schedule, last pull,
  pending writes, ghost work and failures. It does not send a separate probe.
- `mutate BTRecordSync stop` stops the current scan or pull and suspends the schedule until travel.
- `mutate BTRecordSync resume` re-enables scheduling on this map.
- `mutate BTRecordSync pull` requests an immediate manual pull.

### Sharing records across trusted servers

Install the updated server package on each member before enabling groups. On the backend
run `php bin/cake.php migrations migrate -p Trials`. Keep distinct permanent RecordServerKey
values and distinct credentials in TRIALS_RECORD_KEYS. In config/.env add, for example:

```dotenv
TRIALS_SERVER_GROUPS='{"community":["trials-eu-1","trials-us-1"]}'
```

Use lowercase keys from TRIALS_RECORD_KEYS. Each key may belong to one group.
Omitted servers stay isolated. Each server should submit its own local records before joining.
The first pull after membership changes replays the group's changes automatically. Each member
keeps an independent cursor. Only group servers you trust with player GUIDs and raw replays.

The game retains the fastest time per player and board. Origin boards and their own PBs
stay separate in the database. Deleting a PB requires its original server credentials.
A deletion offers the next surviving PB. Local admin board resets are blocked on mixed boards.
Bulk scans skip imported runs. Group access covers linked BTGhost replays, while the manual
archive listing remains local. Removing a member revokes further group access but does not
erase previously downloaded files or records. Use a pre-group backup for a clean separation.

### Group leaderboards and run details

Deploy the Trials plugin and run `php bin/cake.php migrations migrate -p Trials` before updating
the game server. New PBs include rating, flags, earned medals, checkpoint respawns, objectives,
extra points and name color changes. Run `mutate BTRecordSync rescan` once per origin server
to enrich existing matching PBs without Discord posts. Historical runs no longer on the server
cannot be reconstructed. Rescanned details reflect the saved data at rescan time.

The website groups maps by name and mode. GET /besttimes/api/v1/groups returns public group
and server IDs. Use group=<id> with maps, recent and leaderboard. For leaderboard include
map=<map_id> from the group's maps list. Optional server=<id> narrows results to one origin.
The group leaderboard uses SQL window functions and ranks equal times equally.

## Native map media sync

This upgrade extends the version publisher in ServerBTimes and keeps the existing
BTNativeHttps.u script interface. No additional application or scheduled task is
needed. For a server already running the native bridge:

1. Deploy the updated Trials plugin and website assets. From the CakePHP root run
   `php bin/cake.php migrations migrate -p Trials`. PHP needs zlib for PNG output.
2. Stop the game server, back up ServerBTimes.u and the native library, then replace
   `System/ServerBTimes.u` together with
   `System/BTNativeHttps.so` (OldUnreal Linux 3374 x86-64) or
   `System/BTNativeHttps.dll` (Windows x64). Keep the existing BTNativeHttps.u, ClientBTimesV8d.u and curl.
3. Restart with native HTTPS, record submission and the existing server-specific
   credentials enabled in BTOnlineService. Run `mutate BTRecordSync versions` as
   an administrator for existing maps. New map loads use the same path.
4. Check a map profile after the record outbox and background uploads drain.
   Version scan completion means the inventory is queued. Media may still be in
   flight. Repeating the scan requests only missing media.

The bridge asks for a version ID during registration and checks the package MD5
against the game server's digest. ServerBTimes queries
`get Core.System Paths` for each version submission and passes the active
`*.ut2` patterns only to the local bridge. They never enter HTTP requests or
the outbox. The worker checks configured folders in order, resolving relative
paths from System, then tries ../Maps as the legacy ReadMapMD5 fallback.
It skips missing files, mismatched versions and symlink files. Only regular
packages up to 256 MiB are read.
A single worker extracts LevelSummary author and description and a DXT1/3/5
screenshot mip up to 512 x 512. The website encodes PNG from the RGB pixels.
Maps with no readable screenshot can still publish text. Neither map packages
nor unrelated files are uploaded. Server stderr reports failed reads or HTTP
uploads by version ID. Pending media work is in memory. Repeat the versions
scan after an interrupted shutdown or failed upload.
