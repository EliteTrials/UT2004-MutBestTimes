// Opt-in integration test for an isolated Trials server with a connected player.
class BTCheckpointLifecycleTest extends Mutator;

var MutBestTimes BestTimes;

event PostBeginPlay()
{
    super.PostBeginPlay();
    foreach AllActors(class'MutBestTimes', BestTimes) {
        break;
    }
}

function Mutate(string command, PlayerController player)
{
    local BTClient_ClientReplication client;
    local BTCheckpointReplicationInfo info;
    local BTCheckpointTestVolume volume;
    local BTCheckpointCollisionProbe marker;
    local BTCheckpointTestBlocker blocker;
    local NavigationPoint start;
    local vector floorPoint, normal, previousLocation;
    local Actor floorHit;
    local int previousNumber, previousUses;
    local float previousStart;
    local bool previousPractice, passed;

    super.Mutate(command, player);
    if (command ~= "cpcheckfailspawn" && BestTimes != none && BestTimes.CheckPointHandler != none
        && player != none && player.Pawn != none) {
        client = BestTimes.GetRep(player);
        if (client == none || client.CPRI == none || !client.CPRI.bCheckpointHasLocation) {
            player.ClientMessage("Set a test checkpoint first.");
            return;
        }
        info = client.CPRI;
        if (VSize(player.Pawn.Location - info.CheckpointLocation) < 200) {
            player.ClientMessage("Move away from the test checkpoint first.");
            return;
        }
        previousLocation = info.CheckpointLocation;
        previousNumber = info.CheckpointNumber;
        previousUses = info.CheckpointUses;
        previousPractice = info.bCheckpointPractice;
        previousStart = client.RunTimer.StartedAt;
        blocker = Spawn(class'BTCheckpointTestBlocker',,, previousLocation);
        if (blocker == none) {
            return;
        }
        start = BestTimes.CheckPointHandler.FindCheckpointStart(player);
        passed = start == none && client.CPRI == info && info.CheckpointLocation == previousLocation
            && info.CheckpointNumber == previousNumber && info.CheckpointUses == previousUses
            && info.bCheckpointPractice == previousPractice && client.RunTimer.StartedAt == previousStart
            && !info.bCheckpointWillRespawn;
        blocker.Destroy();
        Log("Checkpoint failed-spawn test passed=" $ passed, 'CheckpointTest');
        player.ClientMessage("Checkpoint failed-spawn test passed=" $ passed);
        return;
    }
    if (!(command ~= "cpcheckreplace") || BestTimes == none || BestTimes.CheckPointHandler == none
        || player == none || player.Pawn == none) {
        return;
    }
    client = BestTimes.GetRep(player);
    if (client == none) {
        return;
    }
    floorHit = Trace(floorPoint, normal, player.Pawn.Location - vect(0,0,8192), player.Pawn.Location, false);
    if (floorHit == none || normal.Z < 0.9) {
        player.ClientMessage("Checkpoint test skipped. Stand above a solid floor.");
        return;
    }
    marker = Spawn(class'BTCheckpointCollisionProbe',,, floorPoint - normal * 8);
    if (marker == none) {
        return;
    }
    if (class'BTCheckpointHandler'.static.FitsCheckpointCylinder(self, player.Pawn, marker.Location, player.Pawn.Class, false)) {
        marker.Destroy();
        player.ClientMessage("Checkpoint test skipped. The floor sample was not blocked.");
        return;
    }
    volume = Spawn(class'BTCheckpointTestVolume',,, player.Pawn.Location);
    if (volume == none) {
        marker.Destroy();
        return;
    }
    volume.AssociatedActor = marker;
    if (!BestTimes.CheckPointHandler.SetPersonalCheckpoint(player, false) || client.CPRI == none) {
        volume.Destroy();
        marker.Destroy();
        player.ClientMessage("Checkpoint test could not establish the control checkpoint.");
        return;
    }
    info = client.CPRI;
    previousLocation = info.CheckpointLocation;
    previousNumber = info.CheckpointNumber;
    previousUses = info.CheckpointUses;
    previousPractice = info.bCheckpointPractice;
    previousStart = client.RunTimer.StartedAt;
    BestTimes.CheckPointHandler.PlayerMapCheckpointTrigger(volume, player.Pawn);
    passed = client.CPRI == info && info.CheckpointLocation == previousLocation
        && info.CheckpointNumber == previousNumber && info.CheckpointUses == previousUses
        && info.bCheckpointPractice == previousPractice && client.RunTimer.StartedAt == previousStart;
    volume.Destroy();
    marker.Destroy();
    Log("Checkpoint replacement test passed=" $ passed, 'CheckpointTest');
    player.ClientMessage("Checkpoint replacement test passed=" $ passed);
}
