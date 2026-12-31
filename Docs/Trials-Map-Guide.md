# Making a Trials map

Build your map in UnrealEd using the Assault game type. BestTimes uses the map prefix, objectives and, for Group Trials, the group manager to select the mode.

The top views below are example layouts and are not to scale. Teal marks show starts and routes, gold diamonds show objectives, and blue outlines show walls.

| Mode | Filename example | Layout |
| --- | --- | --- |
| STR · Solo Trials | `STR-TrainingRun.ut2` | One finish objective. Players can run the course independently and retry. |
| RTR · Regular Trials | `RTR-TempleRun.ut2` | Multiple objectives in an Assault progression. Players work together to finish the round. |
| GTR · Group Trials | `GTR-TeamRun.ut2` | A GroupManager, group tasks and one GroupObjective finish. Groups can progress independently. |

Legacy names `AS-Solo-Name`, `AS-Name` and `AS-Group-Name` are also supported. Use the modern prefixes for new maps.

## Click and play with TrialGame

[UT04TrialGame](https://github.com/EliteTrials/UT04TrialGame) adds **Trials - Solo**, **Trials - Regular** and **Trials - Group** to the game type list. Its map lists use `STR-`, `RTR-` and `GTR-` respectively, so players can select the matching game type in Instant Action and pick your map directly.

Install the package before testing. Enable MutBestTimes as well if you want to test BestTimes records and features. GTR maps still need TrialGroup for the group actors described below.

## Start with a playable course

1. Build the route and place **PlayerStart** actors in a safe spawn area. Add navigation and test the route in the editor.
2. Place the appropriate objective actors. Give each a clear **ObjectiveName**, **ObjectiveDescription** and attacker HUD text where applicable.
3. Connect triggers to objectives by matching the trigger's **Event** to the objective's **Tag**. For a touch finish, a **ProximityObjective** is a simple choice for STR or RTR. A **TriggeredObjective** can be activated by another actor.
4. Save with the correct prefix. Test with MutBestTimes enabled and the matching Trials game type. Check the spawn, objective order and recorded finish.

## STR · Solo Trials

![Top-down example of a solo course with one start and one finish](Diagrams/STR-top.svg)

Use one objective for the finish. Keep the route short enough to repeat comfortably and ensure one player can complete it alone. A solo finish lets players try again without ending everyone else's run. BestTimes also detects single-objective maps as Solo, so use multiple objectives for RTR.

For several separate courses in one map, see [Solo maps with multiple levels](Solo-Supreme-Maps.md). BestTimes calls this a Supreme map and uses the objective and start tags to identify each course.

![Top-down Supreme hub and separate courses](Diagrams/Supreme-top.svg)

## RTR · Regular Trials

![Top-down example of three connected rooms with objectives in order](Diagrams/RTR-top.svg)

Place two or more objectives and build a route that makes their order clear. Set **DefensePriority** on the objectives to reflect the intended Assault order, with higher priorities first. Connect each objective to its own trigger or interaction and make later objectives inaccessible until the earlier steps are complete. Finish with the final objective at the exit.

Test with two players as well as alone. Check that the round cannot finish early, that players can reach the next objective after a reset, and that any intended respawn points work.

## Round end trigger

Place **Trigger_ASRoundEnd** from `UT2k4Assault` anywhere in the map. Give it a unique **Tag**, such as `FinishRound`, and set the finish objective's **Event** to `FinishRound`. Do this for STR and GTR as well as RTR so other Assault mods have an explicit end trigger. In RTR, link only the final objective. For a Supreme map, keep the course unlock links described in the [Solo maps guide](Solo-Supreme-Maps.md) in mind and test them with BestTimes.

When triggered in stock Assault, the actor ends the round for the attackers. BestTimes replaces the objective Event with `BT_SOLORECORD` when initializing Solo and Group levels, allowing individual or group finishes without ending everyone else's round. Test the map with the intended game mode and mods.

## GTR · Group Trials

![Top-down example of a group splitting between two pads and regrouping at the finish](Diagrams/GTR-top.svg)

In this example, the two pads represent linked group volumes that can complete a shared task before the group reaches the finish.

Install TrialGroup in `System` and load `TrialGroup.u` in UnrealEd with `obj load file=TrialGroup.u`. Then place these actors from its package.

1. Place one **GroupManager** in the map. Set **MaxGroupSize** to the number of players required for a group.
2. Place one **GroupObjective** at the finish. It checks group membership and required tasks before completing.
3. Place **GroupTaskComplete** actors for required steps. Leave **bOptionalTask** off for tasks that must be completed. Connect each task's **Tag** to a trigger's **Event**.
4. For a simultaneous task, use **GroupTriggerVolume** and set its **Event** to the task's Tag. Set **RequiredMembersCount** or leave it at zero to use the manager's group size. For members standing in separate areas, use **GroupMultiTriggerVolume** with **GroupMultiVolumesManager**.
5. Trigger the GroupObjective after the tasks. If a task should set a group checkpoint, set its **CheckPointTag** to the Tag of the destination **Teleporter**.

Test with a full group and, if possible, a second group. Confirm a missing task blocks the finish and that one group's progress does not complete the other group's tasks. See the [TrialGroup designer guide](https://github.com/EliotVU/UT2004-TrialGroup#usage-for-level-designers) for the other group tools.

## Optional · LevelConfigManager

Many Trials maps use LevelConfigManager (LCA) to set movement and pickup behavior or add map messages. Basic STR, RTR and GTR maps work without it.

1. Install the desired `LevelConfigManagerV#.u` in `System` and load it in UnrealEd with `obj load file=LevelConfigManagerV#.u`, replacing `#` with the installed version.
2. In the Actor Class Browser, find **Info → Mutator → LevelConfigActor** and place one anywhere in the map.
3. Review its properties. Common options include **bNoPawnCollision**, **bFastRespawnPickups**, **TrialMode**, and the movement settings. Keep the intended defaults unless the course needs a change. Test the final movement settings because they affect times.
4. Save and test with the same package version installed on the server and clients. The map depends on that package once you place its actors.

### Optional · LCA keys

Keys are useful when a course requires collecting items before the finish. They are separate from placing the LevelConfigActor.

1. Place an **LCA_KeyPickup** for each key. Set a distinct **KeyName**, such as `North Key`, and choose a **KeyColor**. Leave **bOptional** off for required keys.
2. Use **LCA_KeyObjective** as the finish or gated objective. In its **KeyCondition**, set **RequiredKeys** to the exact KeyName values. The default condition starts with `Gold Key`; replace it if needed.
3. Leave **bAutoUse** on for a touch finish, or turn it off if the player should use the objective. Test without the keys, then with all required keys.

BestTimes recognizes the LCA key objective in Solo maps. The class names above use the underscore spelling from current LCA source. Older packages may display different names.

## Before sharing

- Check the filename and all trigger **Event/Tag** pairs.
- Test a complete run, a restart and a second attempt. Verify the correct map or level appears in the BestTimes records.
- Test multiplayer behavior for RTR and GTR, including respawns and simultaneous players.
- Include any custom packages needed by the map and test on a server with the intended package versions.
