import json
import unittest
from datetime import datetime, timezone
from check import verify, unique


class Evidence(unittest.TestCase):
    def setUp(self):
        self.now = datetime(2030, 1, 1, 12, tzinfo=timezone.utc)
        ids = {k: f"00000000-0000-0000-0000-{i:012}" for i,k in enumerate(
            ["management","identity","connectivity","claims","intake"],1)}
        tenant = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
        self.expected = dict(subscriptions=ids, tenant_id=tenant, prefix="care",
                             environment="test", profile="isolated", enable_defender_cspm=False)
        self.rows = {}
        for role, sub in ids.items():
            self.rows[sub] = dict(last_activity="2030-01-01T11:00:00Z", parent="care-test-platform")
            if role in ("claims","intake"):
                self.rows[sub].update(parent="care-test-applications", public_ip="RequestDisallowedByPolicy",
                    anonymous_blob="RequestDisallowedByPolicy",
                    unsafe_storage="RequestDisallowedByPolicy", unsafe_vault="RequestDisallowedByPolicy",
                    cross_team_read="AuthorizationFailed", team_write="AuthorizationFailed",
                    team_read="Succeeded", vault_audit="CentralWorkspaceConfirmed", egress="Dropped",
                    inbound="DeniedByNsg")
        self.claims = self.rows[ids["claims"]]
        self.evidence = dict(tenant_id=tenant, observations=self.rows)

    def check(self):
        return verify(self.expected, self.evidence, self.now)

    def test_complete(self):
        self.assertEqual(self.check(), [])

    def test_blob_denial_is_independent_of_storage(self):
        del self.claims["anonymous_blob"]
        self.assertEqual(self.check(), ["claims: anonymous_blob"])
        self.claims["anonymous_blob"] = "AuthorizationFailed"
        self.assertEqual(self.check(), ["claims: anonymous_blob"])

    def test_missing_subscription(self):
        self.rows.popitem()
        with self.assertRaises(ValueError):
            self.check()

    def test_other_tenant(self):
        self.evidence["tenant_id"] = "different"
        with self.assertRaises(ValueError):
            self.check()

    def test_duplicate_field(self):
        with self.assertRaises(ValueError):
            json.loads('{"a":0,"a":1}',object_pairs_hook=unique)

    def test_wrong_denial(self):
        self.claims["public_ip"] = "AuthorizationFailed"
        self.assertEqual(self.check(), ["claims: public_ip"])

    def test_open_inbound(self):
        self.claims["inbound"] = "Allowed"
        self.assertEqual(self.check(), ["claims: inbound"])

    def test_missing_log(self):
        del self.claims["vault_audit"]
        self.assertTrue(self.check())

    def test_placement(self):
        self.claims["parent"] = "care-test-platform"
        self.assertTrue(self.check())

    def test_time_window(self):
        for hour in ("09","13"):
            self.claims["last_activity"] = f"2030-01-01T{hour}:00:00Z"
            self.assertTrue(self.check())

    def test_paid_controls(self):
        self.expected.update(profile="inspected",enable_defender_cspm=True)
        self.assertEqual(len(self.check()),4)
        for row in self.rows.values():
            row.update(egress="FirewallDenied",cspm="Standard")
        self.assertFalse(self.check())
