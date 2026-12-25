# Medal practice ghosts

## Rollout

1. Deploy the Trials plugin and run `php bin/cake.php migrations migrate -p Trials` from the web root before serving the new UI. Use the existing private, writable `TRIALS_GHOST_ROOT` and scoped server credentials.
2. Publish the shared site and update the launcher for desktop uploads. Restart each participating server with the updated ServerBTimes package, the existing restore-capable BTNativeHttps bridge and `bDownloadGhosts=True` in BTOnlineService.
3. Sync map versions with `mutate BTRecordSync versions` if the intended Solo board or MD5 is missing.

## Publish and test

Sign in as a moderator or administrator. Open the map profile, choose **Ownership & medal ghosts**, verify the server and map hash, select TAS and choose the UVX file. Publish it and check the returned time. A recording carries its board name and time. The moderator must verify the physical map hash independently. For a hub, choose the sublevel board played on that version of the hub.

Only trusted, single-object version 9 BTGhost recordings up to 1 MiB are supported. The server group shares one reference per Solo board name, MD5 and medal. Only publish files suitable for distribution to the group's game servers. The original package includes recorder metadata. Ordinary players receive in-game playback and public target times.

On the corresponding level, enter `!ghost medals` to see the available targets. Use `!ghost tas` to race or `!ghost tas watch` to spectate. Use `!ghost` or `!ghost watch` respectively to stop. Substitute gold, silver, bronze, copper, iron, sapphire or architect for tas.

Publishing a practice time does not grant medals, alter calculated medal thresholds, create a player record or send a record notification. Replacement and removal are audited. They affect subsequent requests. Existing playback can finish and stored blobs and server caches remain on disk.

## Regression test

From plugins/Trials run `php -d extension=pdo_sqlite -d extension=sodium tests/discord.php`. Set TRIALS_TEST_TAS to the absolute path of BTGhost_STR-DesolateStorageUnit-01d_CodexTAS.uvx to exercise the 00:11.108 recording instead of the generated fixture. The suite uses a temporary database and private storage.

The native worker preserves decimal strings. The backend reserves a leading zero for medal assignments in best and get requests. Normal PB history IDs have no prefix. Keep this distinction if changing the transfer protocol.
