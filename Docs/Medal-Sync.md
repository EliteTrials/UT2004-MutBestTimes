# Server group medal sync

## Deployment

1. Back up the website database and each game server's player and record saves. Keep a copy of the pre-upgrade packages.
2. Deploy the Trials plugin and run `php bin/cake.php migrations migrate -p Trials` from the site root before upgrading the mutators. The PersistBoardMedals migration reads historical medal metadata, including superseded runs.
3. Check group membership, server-specific credentials and RecordServerKey for every participating server. Keep bSubmitRecords enabled. Install matching BTAPI.u, ServerBTimes.u, ServerBTimes.ucl and the matching versioned client package. Restart each server.
4. Let automatic pulls run, or run `mutate BTRecordSync pull` on each server. The first upgraded pull sends existing awards, then replays the group feed. On large libraries allow extra time. Run another pull on earlier servers once all members have contributed.
5. Verify the same player and board on both servers and the group dossier. Repeating a pull without new awards should make no changes. For an explicit re-upload and replay after restoring backups use `mutate BTRecordSync medals`. The usual record backfill is still needed for runs that were never submitted.

## Behaviour

The six standard awards are permanent bits. Each origin keeps its evidence by board and backend player ID, resolved from the game GUID. Matching mode and board name across the configured group determine which evidence is combined. No local numeric player IDs are transferred. Imported legacy medals on foreign runs are included in initial reconciliation.

Normal submissions carry medal flags. Scheduled pulls first send changed local awards in bounded, acknowledged batches, including later awards on an unchanged time. Imports grant only missing bits and update local totals silently. They never create new record times, transfer deletion rights or queue Discord notifications.

The backend retains ownership after a record is superseded or deleted. Current record displays and totals count medals attached to active personal bests. A future personal best inherits the stored awards. Restoring a deleted ghost or record is outside medal sync.

Architect and TAS targets and the first-place star remain conditional. Rating and achievement unlocks remain local. Offline servers must reconnect to contribute local-only medals. Records with invalid GUIDs need identity repair first.

## Group targets

Trials uses the fastest active personal best per player across the group for each board name and mode. Five distinct competitors and an eligible board are required. The viewer's own time counts. Selecting a single server on the website filters the records but keeps the group's targets.

The backend sends Sapphire through Gold in whole milliseconds with each current record or deletion. Online servers use their last successful pull for challenges, record details and awards. A change to the field can move the targets or clear them below five players. Neither removes earned medals. Standalone play and servers without record sync use local benchmarks.

Deploy the backend first. The first targets-enabled pull replays the feed. For legacy boards that never qualified on any individual server, run `mutate BTRecordSync rescan` on each origin to publish eligibility. Once all rescans finish, run `mutate BTRecordSync medals` on each member to refresh cached targets. No additional schema migration is required beyond PersistBoardMedals.
