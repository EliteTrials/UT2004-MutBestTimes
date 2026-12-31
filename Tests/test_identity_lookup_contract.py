"""Source-level checks for one-shot login identity resolution."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
LINK = (ROOT / 'ServerBTimes/Classes/BTPlayerIdentityLink.uc').read_text(encoding='utf-8-sig')
MUTATOR = (ROOT / 'ServerBTimes/Classes/MutBestTimes.uc').read_text(encoding='utf-8-sig')


class IdentityLookupContract(unittest.TestCase):
    def test_login_lookup_is_consumed_before_request(self):
        start = LINK.split('private final function StartRequest()', 1)[1].split('private final function IdentityResponse', 1)[0]
        self.assertLess(start.index('bResolvePending = false'), start.index('Spawn('))
        timer = LINK.split('event Timer()', 1)[1].split('event Destroyed()', 1)[0]
        self.assertIn('(bCodeRequested || bResolvePending)', timer)
        self.assertNotIn('CanonicalId == 0', timer)
        self.assertIn('SetTimer(0, false)', timer)

    def test_manual_linking_restarts_idle_timer(self):
        request = LINK.split('final function RequestCode', 1)[1].split('final function bool BelongsTo', 1)[0]
        self.assertIn('bCodeRequested = true', request)
        self.assertIn('SetTimer(0.25, true)', request)

    def test_login_reuses_local_player_id(self):
        self.assertIn('RequestTrialsIdentity(player, false, false, playerId)', MUTATOR)
        request = MUTATOR.split('private final function RequestTrialsIdentity', 1)[1].split('final function NotifyPostLogin', 1)[0]
        known = request.index('id = knownPlayerId')
        self.assertLess(request.index('if (link.BelongsTo(player))'), known)
        self.assertLess(known, request.index('if (id <= 0) id = FastFindPlayerId(player)'))


if __name__ == '__main__':
    unittest.main()
