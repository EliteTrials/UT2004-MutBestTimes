# Solo maps with multiple levels

BestTimes calls a Solo map with multiple playable levels a **Supreme** map. Players spawn in a hub, choose a level, and set a separate time on each level. Everything lives in one map file.

![Top-down Supreme layout showing an untagged hub start, three level pods and separate courses with matching start and objective tags](Diagrams/Supreme-top.svg)

The purple dotted lines represent travel through the generated level pods. Each course has its own PlayerStart and finish with the same tag. The layout is an example and is not to scale.

## Set up the map

1. Save the map with a Solo prefix, such as `STR-Training` or `AS-Solo-Training`.
2. Build a safe hub and place ordinary, untagged **PlayerStart** actors there.
3. Build each course in its own area. Put one **PlayerStart** at the start of each course and one **GameObjective** at its finish. A **ProximityObjective** works well for a finish players touch.
4. Give each finish objective a unique **Tag**. Give its course's PlayerStart the **same Tag**. Use names starting with `level-` or `map-` as shown below.
5. Keep the hub and courses physically separate so players cannot accidentally reach another finish. Use the Solo Trials game type with MutBestTimes to try the map.

BestTimes creates the level entrances and hub pods from the starts. Do not add a dummy finish objective for the hub. Each GameObjective is treated as a level.

Mappers can also link teleporters by setting a **Teleporter** actor's **URL** property to the destination course's Tag, for example `level-Second` or `map-ClassicRun`. This is useful for custom entrances or transitions in addition to the hub pods.

## Choose names

For a map named `STR-Training`, these tags produce the following record names.

| Objective and start Tag | Record name |
| --- | --- |
| `level-First` | `STR-Training-First` |
| `level-Second` | `STR-Training-Second` |
| `map-ClassicRun` | `STR-ClassicRun` |

Use `level-` for a new course named after the hub. Use `map-` to give a course the same record name as a separate Solo map. This lets existing times and ghosts carry over when moving that course into a hub. Keep the part after the prefix unique within the hub.

## Optional level unlocks

Leave the finish objective's **Event** empty for a level that is open immediately. To unlock another level after finishing a course, set the first course's objective **Event** to the next course's Tag.

For example, set the `level-First` objective's Event to `level-Second`. The player unlocks Second after setting a time on First. Leave Second's Event empty if it unlocks nothing.

BestTimes uses this Event for the unlock link and handles the finish itself. Use separate triggers for other course effects.

## Quick check in game

- Spawn in the hub and open a level pod. Check that each course appears in the level menu.
- Enter each level and confirm you spawn at the matching PlayerStart.
- Touch the finish and check that the correct level gets a time.
- If you added locks, try the next level before and after finishing its prerequisite.
- Return to the hub and check that you can select another level.
