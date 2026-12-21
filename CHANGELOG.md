# BestTimes changelog

Changes since the **v7c** master release (`5e47f3d`).
Dates follow the repository commit dates. Entries retain their source revision.

To update the in-game tab, edit the dated bullet lists and run
`python Scripts/Build-Changelog.py`. Commit the generated `.uci` with this file.

## 2026-12-21

- Publish map play hours with version sync. <!-- 279f5ed -->
- Update workspace Git warning preference. <!-- ec0a9a4 -->
- Add developer medal eligibility helper. <!-- 2269aac -->
- Link game players to Trials identities. <!-- 4f7eaa8 -->
- Support local ghost transfers through the native bridge. <!-- f463efb -->
- Add optional input delay profiling and reduce input work. <!-- 1697b35 -->
- Add game-clock selection for HUD timing metrics. <!-- 14348ec -->
- Improve dodge input buffering and timing feedback. <!-- 62fa707 -->
- Refine ghost body shading and opacity. <!-- e28359f -->
- Sync map media and tiers through the native bridge. <!-- bbb7ed8 -->
- Log slow record and ghost operations. <!-- 29602e1 -->
- Fix character and equipment dossier previews. <!-- 7060990 -->

## 2026-12-20

- Report player logout for ranking baselines. <!-- a894b1e -->
- Show the star icon in player rankings. <!-- fb59974 -->
- Document solo maps with multiple levels. <!-- cfe468d -->
- Sync player activity and report live logins. <!-- 2f2221d -->
- Refine player title marker layout. <!-- 9e57ecc -->
- Add TAS medal artwork and resource imports. <!-- c04e9fc -->
- Track client PNG resources with Git LFS. <!-- ecbf642 -->
- Extend backend record synchronization and document the native HTTPS bridge. <!-- ed1c8b6 -->
- Add option to switch the dodge interval timer base. <!-- a42bc82 -->

## 2026-12-19

- Fix discord link clippings. <!-- ccaa0df -->
- Add interval based record syncing. <!-- 147ee2d -->
- Implement ghost uploads and downloads. <!-- 29168d6 -->
- Implement map versioning. <!-- 7f7e697 -->
- Potential fix for clients crashing on spectate resolving. <!-- e81cb40 -->
- Tweak the timing and visibility logic of "notices". <!-- 66a8eeb -->
- Don't force respawn the player when clearing a ghost checkpoint. <!-- 428a8b9 -->
- Add a checkbox to toggle ghost looping and some UX tweaking. <!-- 9bbc06d -->
- Add a Discord invite link and a native HTTP/HTTPS bridge for UnrealScript authentication requests. <!-- abc18a6 -->

## 2026-12-18

- Migrate DiscordAuth support. <!-- ce2cd2e -->

## 2026-12-17

- Add chat pings and context actions across menus. <!-- bcfd0fd -->
- Fix mouse-wheel scrolling and category focus. <!-- 49b0521 -->

## 2026-12-15

- Potential fix for desync issues with the HUD records leaderboard. <!-- d765343 -->

## 2026-12-14

- Pick and display medal counts based on their weight. <!-- b9e0791 -->
- Remove timer font tiny. <!-- e652aa1 -->
- Clear the checkpoint when the player completes an objective. <!-- 1458330 -->
- HUD visual tweaks. <!-- 916b6e1 -->
- Refresh ghost appearances with edge highlights and configurable visuals. Racing ghosts remain visible in ProMode. <!-- 37536a8 -->
- Paginate the Recent Records listing. <!-- 48b10a2 -->

## 2026-12-13

- Cleanup and some refactoring to address issues with assault's new round changes, preventing the timer from resetting properly. <!-- 473d09d -->
- Address all potential sources of stale pointers. <!-- 1eec2e3 -->
- Improve the clarity of horizontal tab buttons. <!-- 4e6a241 -->
- Card styling consistency tweaks. <!-- bef3847 -->
- '+' and '-' button icons were swapped (:. <!-- b43de60 -->
- A potential workaround for an issue causing stale pointers with the dodge time tracker. <!-- 22d6854 -->
- Avoid submitting a player's new time twice in the same round. <!-- 9e4c290 -->
- Ghost data version 9: Reduce overall file size by compressing frames with shared properties. <!-- 17d160d -->

## 2026-12-12

- Optimize several iteration cases, achievements, medals, and map lists to reduce the total iteration count avoiding a runaway crash. <!-- 6c5df63 -->

## 2026-12-11

- Refresh briefing, voting, rankings, store and scoreboard layouts. Update button styles, checkpoint handling and round sessions. <!-- 7ba575f -->

## 2026-12-09

- Add checkpoint lives and improve ghost HUD updates. <!-- b1db76b -->

## 2026-12-08

- Add Show All Game Modes to map voting and allow voting for maps outside the current mode configuration. <!-- 03304c6 -->
- Refine rankings, briefing, inventory and trial scoreboard interfaces. Expand title selection, achievements and ghost handling. <!-- 3e7c378 -->

## 2026-12-07

- Render the player rating update with a counting up animation. <!-- 132f77a -->
- Track play time for a map's sublevels when those levels have had any play time. <!-- 93c0cf4 -->
- * Display rank qualification and rank changes to the player during the game. <!-- 47c5a77 -->

## 2026-12-06

- Live update player rankings and cache player rankings for re-use on next map. <!-- a21c46e -->
- Cleanup redundant stuff; and add 3 new achievements (which are related to a redundant achievement). <!-- 9ee0f2a -->
- UI metric and tooltip tweaks. <!-- e7318b8 -->
- Fix some clipping issues on various resolutions. <!-- 41ec30e -->
- Cleanup references to playerSlot to -> playerId and playerIndex respectively to prevent mixing up the conventions. <!-- 1efcdb7 -->
- Replace the stock assault pointing arrow. <!-- 30742f5 -->
- Fix records scrolling, sometimes only the first 15 are queried, leaving an empty space. <!-- 05fb9b5 -->
- Update ghost props to support ghost' vehicles. <!-- f2a56cf -->
- Revise pawn lifting effect and handle vehicles by making the driver leave and destroying the vehicle. <!-- d312e4f -->
- UI fine tuning. <!-- bd5365e -->
- Cleanup login and logout procedure. <!-- 77eefd9 -->

## 2026-12-04

- Update ghost vehicle prop (still terrible, but it's better than having nothing !!). <!-- c2f84a4 -->
- Add the map description to the map preview in the F1 scoreboard. <!-- 2b5edb7 -->
- Tweak metrics styling. <!-- 093bc72 -->
- Add country flag display to "Set By" in the map menu. <!-- d709b14 -->
- Richer metrics, horizontal stacking of past measured metric events, client replication info for ghosts allowing spectators to see metrics of ghosts. <!-- 07cb916 -->
- Tweak user settings and display delta times in the top right instead of fixed times. <!-- 1081019 -->
- Revamp F1 trial scoreboard to an interactable GUI, new style, and a map screenshot display. <!-- 8e74606 -->
- Add a property to specify an item's preview class, display weapon model previews in the GUI and have the preview pawn loop its running animation on active previews. <!-- 03f09b6 -->
- Add a default gameconfig setup for the voting system. <!-- b44dec9 -->
- Cleanup checkpoint commands handling. <!-- 3c912da -->
- Redesign the store and inventory around lockers, with an equipment selection for each locker type. <!-- 650d5f7 -->
- Implement ghost v7; re-structure data layout and record a dozen of player events for ghosts to playback. <!-- 4329c8c -->
- Recent Records tweaks:. <!-- 1519ec1 -->
- Fix record row updates and refine GUI feedback. <!-- b3d9c3e -->

## 2026-12-03

- Add sublevels as an expandable tree to the maplist menu. <!-- c18470d -->
- Convert all dates to unix timestamps. <!-- 2f0f512 -->

## 2026-12-02

- Add "Recent Records" tab to the leaderboards and revamp lost and set record histories. <!-- 3e724bb -->
- Fix Medal & Ranking info button width. <!-- 9071dc8 -->
- Fix countdown arrow. <!-- 3d5d9cf -->
- Overhaul hud scaling settings :). <!-- df9e10b -->
- Preserve and display milliseconds for all time instances. <!-- 920fed6 -->
- Revamp speed metrics; add speed deltas, jump timings, double jump window, landing distance and new options to check on and off. <!-- d401d12 -->
- Fix crouched checkpoint respawns. Suicide clears the checkpoint, and backtracking to an earlier checkpoint is ignored. <!-- 606d51c -->
- Fix accessed none "MyObjective" on regular trial maps. <!-- 5c6a10b -->

## 2026-12-01

- Revise checkpoint and medal reward feedback. <!-- 64c38cc -->
- Refine rankings and trial briefing UI. <!-- 79a7ba9 -->

## 2026-11-30

- Improve map replication and loading time roughly by half :). <!-- 4f5c0bd -->
- Updates map vote rows with tier colors and medal indicators, and refine personal-best labels. <!-- 666759e -->
- Greatly improve booting performance roughly by half by reducing ranks caching and map caching. <!-- f92fd29 -->
- Add personalized medal target challenges. <!-- 8f051d8 -->

## 2026-11-29

- Refresh briefing and level selection panels. <!-- 839e309 -->
- Improve leaderboard record indicators and details. <!-- b4a6ab2 -->
- Add medal, title, and countdown HUD feedback. <!-- f2b93d9 -->
- Add persistent record medal awards. <!-- 65cae76 -->
- Display the current map's achievements if available when briefing the player. <!-- 2424c04 -->
- Display dates as "XX Abrv 2026" instead of the potentially confusing format "XX/XX/26". <!-- e72447f -->
- Re-style column headers to better match the new UI design. <!-- dff1b06 -->
- Re-style window headers. <!-- ca99863 -->
- Add difficulty categories to the voting menu. <!-- 12863df -->
- Overhaul the map voting system to only send maps upon demand, and add difficulty tier filters to the menu. <!-- efc8ab2 -->
- Fix a bug causing the minutes to be missing from a time over one hour and 0 minutes. <!-- bfc21a4 -->
- Update README.md. <!-- 388d473 -->

## 2026-11-28

- Revamp dodge timer and replicate dodge timings to spectators. <!-- 7de8fd8 -->

## 2026-11-27

- Handle damage without a pawn instigator. <!-- 278b5d2 -->
- Keep map IDs stable and fix large ranking sorts. <!-- ab631ca -->
- Redesign the color picker. <!-- 6f197f6 -->
- Refine timer and medal rendering. <!-- 6880b9c -->
- Track checkpoint spawns in checkpoint replication. <!-- 87a63bf -->
- Add level reset, checkpoint placement, and PB ghost controls. <!-- 29536e1 -->
- Show daily trophy rewards in voting and exchanges in the dossier. <!-- 6250758 -->
- Make weekly trials and daily trophies playable from the briefing. <!-- 946f45a -->
- Add the Liandri Trial Briefing. <!-- 1bc2909 -->
- Share section panels, action icons, and trophy cards. <!-- f16e5f4 -->

## 2026-11-25

- Redo all country flags simplfying their style and increasing their resolution, and add the missing flags for 84 countries. <!-- d5c4558 -->
- Ghost format v6 deduplicates moves, stores pawn physics and captures the final delta move for more accurate path timing. <!-- 1f38aa4 -->
- Fixup new timer fonts. <!-- 5c4b17d -->
- Re-use the same buffer when recording ghost frames. <!-- fe8a0cb -->
- Improve timer simulation. <!-- 5291b48 -->

## 2026-11-24

- Add fire timing spectator support. <!-- 5850dc8 -->
- Refine the new timer font; and add a bold variant. <!-- 7c42a48 -->
- Revamp the fire rate overlay widget. <!-- 6800c7e -->
- Add a enable/disable option for HttpIpToCountry. <!-- 480e16b -->
- Add record HUD rows and countdown timer. <!-- 103d04a -->
- Refresh ghost playback record metadata and fade nearest ghost. <!-- 7ea5592 -->
- Replicate ranked and personal level records. <!-- 1610049 -->

## 2026-11-23

- UI and UX tweaks; revised the data panel side bar of the rankings menu. <!-- 7f9fa86 -->

## 2026-11-22

- Fix and improve rankings pagination; a bug caused all item pages to be queried due the inactive tab having an invisible scrollbar. <!-- 009f9ae -->
- Update scripts. <!-- 69d82ec -->
- Include scored spectators in records so contributions are retained after switching to spectator. <!-- 8af4718 -->
- Delete redundant TeamPlayerStart feature which admins could use to add a custom team player start in RTR maps. <!-- ee0ed86 -->
- Invert the time presentations when the time is used to display the time difference. <!-- 1d8ba4e -->
- Add custom record sounds for tied and failed times. Use checkpoint time color for announcements of times completed with a checkpoint. <!-- 9b470d6 -->
- Refactor checkpoint persistence and ghost playback. <!-- 403d37c -->

## 2026-11-20

- Add build revision to ClientBTimes. <!-- a682ebd -->
- Modernize map browsing, rankings, and competitor UI. <!-- 3ce4104 -->

## 2026-11-19

- Remove compact prefix from ghost's name. <!-- 80af32b -->
- Major overhaul; Modernize competitor, accolade, store, and ranking interfaces; along with other user-facing experiences. <!-- 596c382 -->

## 2026-11-16

- Bump PointsVersion; and change record rating algorithm slightly. <!-- aeaa136 -->
- Correct MapRating to MapTier elsewhere. <!-- 1527aa4 -->
- Display the player's country flag in the F1 Trial Scoreboard. <!-- 05b9653 -->
- * Rename Item Shop to Liandri Exchange and My Profile to Competitor, and add a Leaderboards entry point with an F12 shortcut hint. <!-- 04fc28c -->
- Wire up DisplayFireRate and DisplayPlayerExperience that I forgot to (:. <!-- c616f85 -->
- Remove BTAuthor privileges (:. <!-- a489902 -->
- Overhaul the store, inventory, and key activation UI. <!-- 1d506b9 -->
- Support compact ghost package names to integrate compatibility with the FailsServer package naming format. <!-- 2ba943a -->
- Remove server access validation. <!-- 064958c -->

## 2026-11-15

- Workaround for a v3374 bug with color codes. <!-- 2bf23fc -->
- Update build script to bump package's revision, and replace hardcoded clientbtimesvx strings where they are required to be fully qualified. <!-- 9915974 -->
- Re-factor map rating to map tier rating (as implemented by voltz for the Fails Server). <!-- 94f1d94 -->
- Open player and record scoreboard selections on a single click for easier navigation. <!-- b8b8cfe -->
- Refresh client UI styling and add settings to hide/show certain hud widgets. <!-- 58b2387 -->

## 2026-11-13

- Add publish scripts. <!-- 3d2a003 -->

## 2026-10-11

- Finish Release-v7c. <!-- 41ae25c -->
