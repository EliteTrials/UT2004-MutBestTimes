# Server group medal sync

## Deployment

1. Back up the website database and each game server's player and record saves. Keep a copy of the pre-upgrade packages.
2. Deploy the Trials plugin and run `php bin/cake.php migrations migrate -p Trials` from the site root before upgrading the mutators. The PersistBoardMedals migration reads historical medal metadata, including superseded runs.
3. Check group membership, server-specific credentials and RecordServerKey for every participating server. Keep bSubmitRecords enabled. Install matching BTAPI.u, ServerBTimes.u, ServerBTimes.ucl and the matching versioned client package. Restart each server.
4. Let automatic pulls run, or run `mutate BTRecordSync pull` on each server. After startup calibration, the server uploads changed awards in the background while records continue to arrive. Run another pull on earlier servers once all members have contributed.
5. Verify the same player and board on both servers and the group dossier. Repeating a pull without new awards should make no changes. For a full medal upload use `mutate BTRecordSync medals`. To restore records separately use `mutate BTRecordSync snapshot`. The usual record backfill is still needed for runs that were never submitted.

## Startup regression check

1. Use isolated 3374 saves and a test backend with group rankings enabled. Include a calibrated board missing from the local save and an existing personal best with unsent medals.
2. Reject medal uploads only. Start a pull and verify startup calibration precedes the snapshot. Check that the missing board receives a rating as soon as its records arrive.
3. Delete the unsent personal best upstream. Verify the pull completes during medal retries and the record disappears locally.
4. Restart with uploads enabled. Check that the rating persists, the deleted player's awards reach the backend once, and the deleted time stays absent. Repeat the pull to check for duplicate awards.

## Behaviour

The six standard awards are permanent bits. Each origin keeps its evidence by board and backend player ID, resolved from the game GUID. Matching mode and board name across the configured group determine which evidence is combined. No local numeric player IDs are transferred. Imported legacy medals on foreign runs are included in initial reconciliation.

Normal submissions carry medal flags. A separate worker sends one batch at a time, with up to 48 players per batch, including awards earned on an unchanged time. Pending live writes take priority. Failed uploads retry with backoff up to five minutes. They do not pause record pulls. Imports grant only missing bits and update local totals silently. They never create new record times, transfer deletion rights or queue Discord notifications.

Use `mutate BTOnlineStatus` or `mutate BTRecordSync status` to check medal progress. Pull completion does not imply upload completion. `mutate BTRecordSync stop` also stops medal work. An ordinary pull resumes from the saved acknowledgements. If a remote deletion arrives first, the server saves outstanding awards by board and GUID for later submission.

The backend retains ownership after a record is superseded or deleted. Current record displays and totals count medals attached to active personal bests. A future personal best inherits the stored awards. Restoring a deleted ghost or record is outside medal sync.

Architect and TAS targets and the first-place star remain conditional. Rating and achievement unlocks remain local. Offline servers must reconnect to contribute local-only medals. Records with invalid GUIDs need identity repair first.

## Group targets

Trials uses the fastest active personal best per player across the group for each board name and mode. Five distinct competitors and an eligible board are required. The viewer's own time counts. Selecting a single server on the website filters the records but keeps the group's targets.

The backend sends Sapphire through Gold in whole milliseconds with each current record or deletion. Online servers use their last successful pull for challenges, record details and awards. A change to the field can move the targets or clear them below five players. Neither removes earned medals. Standalone play and servers without record sync use local benchmarks.

Deploy the backend first. The first targets-enabled pull replays the feed. For legacy boards that never qualified on any individual server, run `mutate BTRecordSync rescan` on each origin to publish eligibility. Once all rescans finish, run `mutate BTRecordSync medals` on each member to refresh cached targets. No additional schema migration is required beyond PersistBoardMedals.
