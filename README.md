# Best Times

Transforms the infamous Assault game mode of **Unreal Tournament 2004** into a highly competitive speed running mode.

Integrating another server mod? See [BTAPI](BTAPI/README.md) for store ownership and credit payments.

[Server group medal sync](Docs/Medal-Sync.md) covers deployment and reconciliation.

## Features

Designing a map? See the [Trials map guide](Docs/Trials-Map-Guide.md) for STR, RTR, GTR and optional LevelConfigManager setup.

### Leaderboards

#### Top Players - All Time

![image](https://github.com/user-attachments/assets/fc612979-a43b-40f7-a2d3-c23222cd658c)

#### Top Map Records

![image](https://github.com/user-attachments/assets/8758bbb1-ecf5-4a77-a223-57464131e167)

#### Top Player Records

![image](https://github.com/user-attachments/assets/aa5c3fab-1323-4e2e-ae6a-cb18f2abf341)

### Ghost playback

All time record runs are recorded for all players, and can be re-played at any time by any player that chooses to, any top record's ghost playback will also be running 24/7.
Additionally, players also choose to race against any ghost, either through the GUI or by typing '!ghost 1' where 1 is the placement of the record.

### Leveling

![image](https://github.com/user-attachments/assets/4e123579-5b7e-4e66-bdbb-c4283fc1ade0)

Players can earn experience by completing objectives, setting new records, or by eliminating monsters.
Achieving levels will earn the player in-game currency depicted with '$', this currency can then be used to buy items from the in-game store, such as cosmetics or utilities.

### Store

![image](https://github.com/user-attachments/assets/21b78168-1814-4f36-983b-a2ad19eaacee)

### Inventory

![image](https://github.com/user-attachments/assets/d3f7acf3-f088-4bcc-a322-a23b1cf4af71)

### Achievements

![image](https://github.com/user-attachments/assets/e3db4766-1c6f-4357-bce8-a0fbc2db9b47)

### Scoreboard

![image](https://github.com/user-attachments/assets/eeec4b4f-0c06-436d-9eba-1203e82a8fac)

### Voting Menu

![image](https://github.com/user-attachments/assets/563b710d-053c-4681-acb3-0ffe39df9ef0)

### Regular Trials

* Regular Trials is the given name for the classic trial maps that arose from community made maps for the `Assault` game type, such as the first two maps ***AS-SkillTrials*** and ***AS-TempleOfTrials***.
* Players must complete all the objectives to end the game, team work may be required, but is usually the best option to achieve the fastest time.
* The map name must have more than one objective and must be prefixed either with `AS-` or `RTR-`

### Solo Trials

* Solo Trials is the given name for quick and short maps that are by design optimized for speed running, but designed for a single player.
* Players must complete one objective to complete the map, however this does not end the game, allowing anyone to repeatedly try to achieve the fastest time.
* The map name must be prefixed with either `AS-Solo-` or `STR-` and must have only one objective; otherwise the map fallbacks to regular trials.

#### Supreme

A solo map is allowed to have more than one objective, when this is the case, the ***Supreme*** is activated, and each objective will be treated as a separate level.

See the [Solo maps with multiple levels guide](Docs/Solo-Supreme-Maps.md) for editor setup.

* Players can pick any level at any time for as long as the player has unlocked that level, a level can be unlocked by completing the previous level first.
* Each level has its own top fastest time and set of 'ghosts', additionally a series of 'solo' maps can be converted to supreme and remain backwards compatible, meaning BestTimes will keep the records and ghosts cross-leveled.

### Group Trials

Powered by [TrialGroup](https://github.com/EliotVU/UT2004-TrialGroup)

* Group Trials is the given name for maps that are designed with team work in mind, much like regular trials, but instead with player-defined groups that can run through the map independently.
* Players must complete all the tasks in order to complete the final (and only) objective; the maps usually have specialized gameplay elements that are optimized for team-work.
* The map name must be prefixed with either `AS-Group-` or `GTR-`, or have a GroupManager actor in the map.
* Upon achieving a best time, all members of the group are rewarded the same completion time; each group run-through is recorded and can be played back as ghosts.

### Bunny Trials

* Bunny Trials is the given name for Capture the Flag maps designed for UT99's `BunnyTrack` and is automatically activated if the current game mode is a derivative of `CTFGame`
* Players must capture a copy of the flag and return it to their base to complete a run. This mode can be played by two teams, competing for victory.

### Invasion Extension

* The mutator can used as an extension for the `Invasion` game type, and is automatically activated if the current game mode is a derivative of `Invasion`
* The store, inventory, leveling, and achievements system will remain functioning.
* Players can complete achievements, eliminate monsters to gain experience and earn 'currency' to buy items from the store.

## Pre-Requisites

The following packages are necessary to run MutBestTimes:

1. [TrialGroup.u](https://github.com/EliotVU/UT2004-TrialGroup)
2. `BTPlayerRepresentationContract.u`, distributed in the separate BTPresentation package.

## Usage

1. Install `BTPlayerRepresentationContract.u`, `ClientBTimesV#.u`, `ServerBTimes.u` and `ServerBTimes.ucl` in `/UT2004Root/System/`.
2. To enable the optional versioned player presentation provider, also install `BTPlayerRepresentationV<suffix>.u` and set `ProviderClassName` as described in [BTPlayerRepresentationVX](BTPlayerRepresentationVX/README.md).
3. Launch UT2004 -> Instant Action, and look for `MutBestTimes` in the mutators page.
4. For server admins, enable the mutator by appending `?Mutator=ServerBTimes.MutBestTimes` to the command line.

### Server hitch diagnostics

Dedicated and listen servers log `BTPerf` when a frame gap reaches 150 ms. To change the threshold, set `ServerHitchThresholdMs` under `[ServerBTimes.MutBestTimes]` in `MutBestTimes.ini`. Set it to `0` to disable monitoring on the next map.

`work` lists operations observed during the gap. A submission includes the finish count and the last player's ID, map index and run time. Tags indicate which work coincided with the delay. They do not measure individual calls. `unmarked` means no instrumented operation ran during that interval.

## Build

1. Clone the repository to your `/UT2004Root/`, make sure that the directory name is `MutBestTimes` e.g. it shoud look like `/UT2004Root/MutBestTimes/ClientBTimes/`
2. Run `/MutBestTimes/Scripts/Install-dev.bat` at least once.
3. Build the required Contract package with `BTPlayerRepresentationContract\Make.bat`. To build the optional provider locally, run `BTPlayerRepresentationVX\Make.bat` after Contract.
4. Run `/MutBestTimes/Make.bat` to build the client and server. It requires `BTPlayerRepresentationContract.u` in the UT2004 `System` folder and does not build the optional provider.
5. Launch `/MutBestTimes/Scripts/Play.bat` to launch a quick-test.

On Linux, use the native UT2004 compiler at `/UT2004Root/System/ucc-bin`. Run `Install-dev` at least once, build Contract, then use the combined MutBestTimes build script.

```sh
sh /UT2004Root/MutBestTimes/Scripts/Install-dev.sh
sh /UT2004Root/MutBestTimes/BTPlayerRepresentationContract/Make.sh
sh /UT2004Root/MutBestTimes/Make.sh
```

To prepare the MutBestTimes distribution, run `publish.bat` on Windows or `sh publish.sh` on Linux from the repository directory. These scripts build the client and server only and advance only the client package version. Build BTPresentation separately with `BTPlayerRepresentationVX\publish.bat` or `sh BTPlayerRepresentationVX/publish.sh`; its version advances independently.

The main `out/` directory uses the UT2004 installation layout: `System/` contains the versioned client package, `ServerBTimes.u`, `ServerBTimes.ucl`, `BTAchievements.ini`, and `ServerBTimes.int` if generated; `Textures/` contains the store texture; `Web/` contains the web-admin files. The separate `out/BTPresentation/` directory contains the Contract and versioned provider packages. Client textures and LibHTTP4 are embedded during compilation. TrialGroup remains a separate prerequisite. Generated distribution files are ignored by Git.

## Map versions and renames

The server reads the full file MD5 from `../Maps/<name>.ut2` once at map load using Engine.Security. Each leaderboard keeps a list of hashes. Runs store a one-based index into that list. Zero means unknown, including older records and files the engine could not read. A new version keeps the same leaderboard.

While playing a different map, an admin can run:

```text
mutate RenameMap AS-Solo-MyMap STR-MyMap
```

This changes the leaderboard name. Rename the physical file separately. The command uses the last loaded version or, for a legacy board, reads the old file before it is moved. It skips active maps, occupied destinations, mode changes and unknown hashes. `mutate BT_UpdateMapPrefixes` applies the same checks in bulk.

When a legacy name has no board or saved redirect, the server checks AS-Solo- against STR-, AS-Group- against GTR-, and other AS- names against RTR-. A matching known version or a legacy target with no version history establishes the redirect. Later requests need the exact saved hash. Reusing the filename for a different file leaves the original redirect intact.

For online renames, migrate the Trials plugin first and configure record submission with a server-specific key. The server queues changes through the record outbox. Local and online version IDs are independent. Sync exchanges the MD5 for each known version.

### Group rankings

With record sync configured, `bUseGroupRankings=True` counts rated courses across the server group, including maps missing locally. Voting stays local. See [setup and rollout](Docs/Record-Pull.md#group-ratings).

### Publishing the installed versions

After applying the Trials migrations, configure `BTOnlineService` with `bSubmitRecords=True`, a stable `RecordServerKey` and its server-specific API key. Each map load publishes the physical name and file MD5. To inventory existing files as an admin, run `mutate BTRecordSync versions`. Check progress with `mutate BTRecordSync` or stop with `mutate BTRecordSync stop`.

Pending writes remain bound to their original host and server key. After changing hosts, restore the original configuration to deliver them there, or explicitly run `mutate BTRecordSync retarget` as an admin to send them to the currently configured host with the same server key. Use retarget only when those writes belong on that host. `mutate BTRecordSync retry` retries delivery without changing the destination.

The version scan also queues saved Solo sublevels for matching installed package hashes, without loading maps or submitting times. Check the queued and skipped counts and the server log. If older saves have no recorded hash, use `mutate BTRecordSync versionslegacy` only if those installed files still match the saved layouts. This associates unversioned lists with the current files. Both commands skip known hash mismatches. Load changed hubs once to discover their new objectives.

The scan hashes one installed map at a time and waits for pending online writes. It checkpoints every ten files for map travel. It covers STR-, GTR-, RTR-, AS-Solo-, AS-Group- and generic AS- maps with a known local board or RTR equivalent. Run again after changing files. The backend keeps the last observed version per physical name. Removing a file does not erase its last observation. This operation never assigns versions to old times or sends Discord notifications.

## Credits

* [Marco](https://github.com/Marco888) a.k.a **.:..:** for developing the original `bTimesMute` circa 2005; single-top-time per RTR map, a message showdown leaderboard of players with the most accumulated points (5 points for top record), and the ghost prototype.
* [elmuerte](https://github.com/elmuerte) for the [LibHTTP4.u](https://github.com/elmuerte/UE2-LibHTTP) package.
* Štefan 'Ktj' Kunstelj for developing the Player ELO rating algorithm (BTRanks.uc which implements this algorithm)
* Haydon Jamieson for providing the Ghost's edge highlight materials.
