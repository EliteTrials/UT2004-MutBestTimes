// Test-only mutator. Run in an isolated dedicated server on a test map.
class BTCheckpointGeometryTest extends Mutator;

event PostBeginPlay()
{
    local PlayerStart start;
    local Actor hit;
    local BTCheckpointTestBlocker blocker;
    local vector point, normal, origin, crouched;
    local class<Pawn> pawnClass;
    local int controls, blocked, crouchOnly, actorBlocked, x, y;

    super.PostBeginPlay();
    pawnClass = class'XGame.xPawn';
    foreach AllActors(class'PlayerStart', start) {
        if (!start.bEnabled) {
            continue;
        }
        if (class'BTCheckpointHandler'.static.FitsCheckpointCylinder(self, none, start.Location, pawnClass, false)) {
            ++controls;
            blocker = Spawn(class'BTCheckpointTestBlocker',,, start.Location);
            if (blocker != none) {
                if (!class'BTCheckpointHandler'.static.FitsCheckpointCylinder(self, none, start.Location, pawnClass, false)) {
                    ++actorBlocked;
                }
                blocker.Destroy();
            }
        }
        // Find floor and low ceilings in the actual map without spawning pawns.
        for (x = -2; x <= 2; ++x) {
            for (y = -2; y <= 2; ++y) {
                origin = start.Location + vect(32,0,0) * x + vect(0,32,0) * y;
                hit = Trace(point, normal, origin - vect(0,0,512), origin + vect(0,0,128), false);
                if (hit == none || normal.Z < 0.9) {
                    continue;
                }
                crouched = point + vect(0,0,1) * (pawnClass.default.CrouchHeight + 1);
                if (!class'BTCheckpointHandler'.static.FitsCheckpointCylinder(self, none, point - normal * 8, pawnClass, false)) {
                    ++blocked;
                }
                if (class'BTCheckpointHandler'.static.FitsCheckpointCylinder(self, none, crouched, pawnClass, true)
                    && !class'BTCheckpointHandler'.static.FitsCheckpointCylinder(self, none, crouched, pawnClass, false)) {
                    ++crouchOnly;
                }
            }
        }
    }
    Log("Checkpoint geometry controls=" $ controls $ " blocked=" $ blocked $ " crouch-only=" $ crouchOnly
        $ " actor-blocked=" $ actorBlocked, 'CheckpointTest');
    if (controls == 0 || blocked == 0 || crouchOnly == 0 || actorBlocked == 0) {
        Warn("Checkpoint geometry test incomplete: map lacks one or more sampled fixtures.");
    }
}
