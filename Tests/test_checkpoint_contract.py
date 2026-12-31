"""Source-level regression checks for checkpoint state ordering.

The UCC geometry test and in-game scenarios are documented in CheckpointRecovery.md.
These checks do not replace engine integration tests.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
HANDLER = (ROOT / "ServerBTimes/Classes/BTCheckpointHandler.uc").read_text(encoding="utf-8-sig")


def function(name):
    match = re.search(r"\bfunction\s+(?:\w+(?:<[^>]+>)?\s+)?" + name + r"\s*\(", HANDLER)
    if not match:
        raise AssertionError(f"Missing function {name}")
    start = HANDLER.index("{", match.end())
    depth = 1
    for pos in range(start + 1, len(HANDLER)):
        if HANDLER[pos] == "{":
            depth += 1
        elif HANDLER[pos] == "}":
            depth -= 1
            if not depth:
                return HANDLER[start:pos + 1]
    raise AssertionError(f"Unclosed function {name}")


class CheckpointContract(unittest.TestCase):
    def test_replacement_validates_before_mutation(self):
        body = function("CaptureCheckpoint")
        validation = body.index("CanPlaceCheckpointSnapshot")
        for mutation in ("DetachCheckpoint(", "ClearPendingUseReset(", "FindOrCreateActive(",
                         "State.History[", "EnterPractice(", "NotifyCheckpointStateChanged("):
            self.assertLess(validation, body.index(mutation), mutation)

    def test_spawn_failure_precedes_state_application(self):
        body = function("ApplyCheckpointSpawn")
        failure = body.index("if (!bMoved)")
        for mutation in ("ApplyPlayerState(", "++Active[index].State.Uses",
                         "RecordCheckpointRespawn(", "RestoreCheckpointTimer("):
            self.assertLess(failure, body.index(mutation), mutation)
        failed = function("FailCheckpointSpawn")
        self.assertNotIn("DetachCheckpoint(", failed)
        self.assertNotIn("CurrentUses =", failed)

    def test_recovery_keeps_live_clock_and_counts(self):
        restore = function("RestoreCheckpointHistory")
        self.assertIn("bRecovering = bPreviousFailed", restore)
        self.assertIn("bRestoreTimeline = !bPreviousFailed", restore)
        self.assertIn("if (!bPreviousFailed)", restore)
        spawn = function("ApplyCheckpointSpawn")
        self.assertIn("if (!Active[index].bRecovering)", spawn)
        self.assertIn("ApplyPlayerState(pawn, snapshot, SupportsCheckpointHistory() && !Active[index].bRecovering)", spawn)
        self.assertLess(spawn.index("if (Active[index].bRecovering)"),
                        spawn.index("client.RestoreCheckpointTimer("))
        fallback = function("PrepareFailedCheckpointFallback")
        self.assertIn("EnterPractice(", fallback)
        self.assertIn("client.ResumeRunTimer()", fallback)
        self.assertNotIn("PlayerSpawned(", fallback)
        solo = (ROOT / "ServerBTimes/Classes/BTServer_SoloMode.uc").read_text(encoding="utf-8-sig")
        self.assertIn("!CheckPointHandler.IsCheckpointSpawnFailed(c)", solo)

    def test_crouch_and_staging_are_checked(self):
        fit = function("FitsCheckpointCylinder")
        self.assertIn("pawnClass.default.CrouchHeight", fit)
        self.assertIn("pawnClass.default.CrouchRadius", fit)
        self.assertIn("probe.SetLocation(location)", fit)
        self.assertIn("snapshot.bMapSpawnCrouched", function("CanPlaceCheckpointSnapshot"))
        self.assertIn("FindCheckpointStagingStart(", function("CanPlaceCheckpointSnapshot"))


if __name__ == "__main__":
    unittest.main()
