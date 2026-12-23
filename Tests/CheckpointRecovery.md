# Checkpoint recovery tests

Run the source-order checks with `python -m unittest discover -s Tests`.
These checks cover mutation ordering and recovery guards, and cannot simulate engine callbacks.

## Engine geometry test

Compile the classes in `Tests/UnrealScript` into a separate test package with
the built client and server packages as dependencies. Run a local dedicated server on
`STR-ShieldGunCast-MT-Ultimate` with that mutator. The log reports fitting
start controls, embedded positions rejected, and positions that fit crouched
but not standing. All three counts should be nonzero. The test samples around
enabled player starts and may report incomplete on other maps.

The opt-in `BTCheckpointLifecycleTest` mutator provides two commands on an
isolated Trials server. Use `mutate cpcheckreplace` while standing above a
solid floor to establish a control checkpoint and attempt an invalid replacement.
Use `mutate cpcheckfailspawn` after moving away from that checkpoint to
temporarily obstruct it and test the failed-spawn selection path. Both report
pass or fail. The latter deliberately marks the checkpoint as failed, so use
the normal respawn and history controls afterward to test recovery.

## In-game lifecycle checks

Use an isolated Trials server and a client with checkpoint history enabled.

1. Set a checkpoint in open space, die in a death volume, and verify the
   respawn location, timer, history and checkpoint counts.
2. Set a checkpoint in the narrow gap on
   `STR-ShieldGunCast-MT-Ultimate`. If denied, verify the previous checkpoint,
   timer, life count and history remain unchanged and no success is displayed.
3. Test a crouched map checkpoint under a low ceiling. Verify it respawns
   crouched, while an equivalent standing checkpoint is rejected.
4. After a successful placement, obstruct its location before dying. Verify
   normal-start fallback, the failure log, and history access from the start.
   Restore an available entry and verify practice restrictions, no clock rewind,
   and unchanged checkpoint use/death counts. An obstructed entry must remain
   unavailable until it fits again.
5. On an RTR map, separately test depleted lives and suicide at a map
   checkpoint. Check the distinct clear-reason logs and normal life rules.

For the reported join stall, reproduce with a long saved ghost and inspect
slow-work logs for checkpoint storage, ghost loading/restoration, spawning and
objective scoring. Measure before changing the ghost implementation.
