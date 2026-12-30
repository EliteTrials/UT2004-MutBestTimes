# BestTimes changelog

Player highlights and fixes since the **v7c** release.

The in-game Changelog shows these entries by date. To update it, edit this file and run
`python Scripts/Build-Changelog.py`. Commit the generated `.uci` alongside this file.

## 2026-12-30

- Group leaderboard ties now show the same shared rank in player and map records.
- Improved finish and medal notices so close-together results are less likely to hide one another.
- Refined stat card colors and hover feedback across the briefing and competitor menus.
- Fixed mouse selection in the Medal Challenges category list.
- Expanded the escape menu tab background across the window with more even spacing.
- Improved record-count achievement checks on servers with large map collections.

## 2026-12-29

- Refreshed the escape menu frame and main tabs, with clearer backgrounds and an unobstructed close button.
- Improved vertical tab and medal target row hover and selection feedback.
- Made dialog sections and window borders more consistent across menus.
- Added shared rankings across participating servers, with group-wide activity rules and consistent tie ordering.
- Improved cross-server syncing of personal bests, player details, and medals; medal uploads now retry in the background without holding up record pulls.
- Reduced ranking refresh work on large player lists.

## 2026-12-24

- Checkpoints now check that you have room to respawn before being placed. Invalid placements leave your previous checkpoint intact.
- If a checkpoint respawn fails unexpectedly, you can recover checkpoint history from the normal start in practice mode.
- Map-placed checkpoint markers now use their disc color consistently.
- Combined player and Discord account linking into the Link Profile dialog.
- Added adjustable width and placement for the single dodge progress bar.
- Updated the missed-record sound and renamed the Dev medal to Architect.
- Fixed clipped descriptions in the store and locker.
- Improved recovery of queued record submissions when the game service is unavailable.

## 2026-12-21

- Added an in-game Changelog tab to the Liandri Trial Briefing.
- Added optional input-delay profiling for players who want to inspect their input timing.
- Improved dodge double-click buffering and made early clicks easier to spot on the timing display.
- Added a Game Clock option for HUD movement metrics. Record times are unaffected.
- Refined ghost shading and opacity controls.
- Fixed cases where saved ghosts could be played for the wrong record or disappear after a record changed.
- Improved local record saving after a finish or an administrator's deletion.
- Added BestTimes account linking and clearer character and equipment previews.

## 2026-12-20

- Added a medal for TAS-achieved times.
- Added an option to choose whether the dodge timer includes the cooldown.
- Refined the title displayed beneath player models and added the star indicator to player rankings.

## 2026-12-19

- Added a Loop checkbox for watching a ghost's run repeatedly.
- Added Discord account linking and an invite option in the competitor menu.
- Fixed clipped text in the Discord linking dialog.
- Clearing a ghost checkpoint no longer forces a respawn.
- Improved the timing and visibility of on-screen notices.
- Improved handling of spectator changes to reduce the risk of a client crash.

## 2026-12-17

- Added Ping in Chat actions to player, record, achievement and trophy menus.
- Fixed mouse-wheel scrolling losing focus after selecting a menu item.

## 2026-12-14

- Refreshed ghost appearances with clearer edges and adjustable visibility.
- Racing ghosts remain visible in Professional Mode.
- Completing an objective now clears your user-placed checkpoint.
- Improved HUD styling and medal display.

## 2026-12-13

- Fixed the elapsed timer failing to reset after a quickstart on Regular maps.
- Fixed the plus and minus controls being swapped.
- Prevented the same finish from being submitted twice in one round.
- Improved tab and card readability.

## 2026-12-12

- Improved performance on servers with large map lists, rankings and achievement collections.

## 2026-12-11

- Refreshed the Trial Briefing, voting, rankings, Liandri Exchange and F1 scoreboard menus.
- Added clearer hover and selection states across menus.
- Improved checkpoint handling between rounds.

## 2026-12-09

- Added checkpoint lives on supported Regular maps, with remaining lives shown on the F1 scoreboard.
- Improved ghost timing displays.

## 2026-12-08

- Added a Show All Game Modes option to map voting.
- Added achievements for setting personal bests on 300 different maps and 100 different Regular maps.
- Added more Difficulty Mastery achievements, including challenges for completing Tier 12 maps.
- Refreshed the briefing, inventory and trial scoreboard layouts.

## 2026-12-07

- Added live rank-change feedback during a run.
- Added an animated display for rating changes.

## 2026-12-06

- Fixed record lists stopping early while scrolling.
- Fixed clipping at different screen resolutions.
- Improved the player title and movement displays.

## 2026-12-04

- Made the F1 Trial Scoreboard interactive, with a map preview and description.
- Added more movement metrics and clearer on-screen timing feedback.
- Reworked the locker and equipment selection menus.
- Added country flags beside map record holders.

## 2026-12-03

- Added expandable sublevels to the map browser.

## 2026-12-02

- Added the Recent Records leaderboard tab and improved record history browsing.
- Added HUD scaling controls and more options for speed, jump and landing metrics.
- Fixed crouched checkpoint respawns. Suicide clears a checkpoint, and backtracking to an earlier checkpoint no longer replaces it.
- Fixed times over one hour sometimes omitting the minutes.

## 2026-11-30

- Added personalized medal targets showing how close you are to the next medal.
- Added difficulty and medal indicators to map voting rows.
- Improved startup and map loading performance.

## 2026-11-29

- Added persistent record medals and on-screen medal, title and countdown feedback.
- Added map achievements and trophies to the Trial Briefing.
- Added difficulty filters to the voting menu.

## 2026-11-28

- Updated the dodge timer and made dodge timings visible to spectators.

## 2026-11-27

- Added level reset, checkpoint placement and personal-best ghost controls.
- Added weekly trials and daily trophies to the Liandri Trial Briefing.
- Added trophy exchange information to the Competitor dossier.

## 2026-11-25

- Improved ghost path timing and playback.
- Refreshed country flags and added missing flags.

## 2026-11-24

- Added record and countdown HUD rows.
- Added a fade effect for nearby ghosts and improved ghost record details.

## 2026-11-22

- Fixed leaderboard pages being loaded repeatedly while switching tabs.
- Kept scored contributions when a player switches to spectator.
- Added distinct sounds for tied and missed records.

## 2026-11-20

- Modernized map browsing, rankings and the Competitor menu.

## 2026-11-19

- Refreshed the Competitor, accolades, store and ranking interfaces.

## 2026-11-16

- Renamed the Item Shop to Liandri Exchange and My Profile to Competitor.
- Added a Leaderboards entry point and F12 shortcut hint.
- Updated the store, inventory and key activation screens.

## 2026-11-15

- Added settings to show or hide HUD widgets.
- Made player and record selections open their details with a single click.
