import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from plan_gate import review


def plan(*changes):
    return {"format_version": "1.2", "planned_values": {}, "resource_changes": list(changes)}


def change(address, actions, before=None, after=None, unknown=None, mode="managed"):
    body = dict(actions=actions, before=before, after=after, after_unknown=unknown or {})
    return dict(address=address, mode=mode, change=body)


ACCOUNT = "azurerm_storage_account.data"
TAGS = change("azurerm_resource_group.app", ["update"],
              {"name": "rg", "tags": {}}, {"name": "rg", "tags": {"owner": "claims"}})


class PlanGate(unittest.TestCase):
    def test_expected_tag_update(self):
        self.assertEqual(review(plan(TAGS), tags_only=True), [])

    def test_unexpected_replacement(self):
        for actions in (["delete", "create"], ["create", "delete"]):
            found = review(plan(TAGS, change(ACCOUNT, actions)), tags_only=True)
            self.assertEqual(found, [f"replace: {ACCOUNT}"])

    def test_destroy_and_forget(self):
        self.assertEqual(review(plan(change(ACCOUNT, ["delete"]))), [f"destroy: {ACCOUNT}"])
        self.assertEqual(review(plan(change(ACCOUNT, ["forget"]))), [f"forget: {ACCOUNT}"])

    def test_approval_is_exact_and_not_reusable(self):
        replaced = plan(change(ACCOUNT, ["delete", "create"]))
        self.assertEqual(review(replaced, allow=[ACCOUNT]), [])
        self.assertEqual(len(review(replaced, allow=["azurerm_storage_account.other"])), 2)
        self.assertEqual(review(plan(TAGS), allow=[ACCOUNT]),
                         [f"approval matches nothing: {ACCOUNT}"])

    def test_tag_only_mode_holds_other_changes(self):
        widened = change(ACCOUNT, ["update"], {"public": False}, {"public": True})
        self.assertEqual(review(plan(widened), tags_only=True), [f"changes public: {ACCOUNT}"])
        pending = change(ACCOUNT, ["update"], {"key": None}, {"key": None}, {"key": True})
        self.assertEqual(review(plan(pending), tags_only=True), [f"changes key: {ACCOUNT}"])
        self.assertTrue(review(plan(change(ACCOUNT, ["create"])), tags_only=True))

    def test_tag_only_cannot_approve_destructive_changes(self):
        for actions in (["delete"], ["forget"], ["create", "forget"],
                        ["delete", "create"], ["create", "delete"]):
            with self.subTest(actions=actions), self.assertRaises(ValueError):
                review(plan(change(ACCOUNT, actions)), allow=[ACCOUNT], tags_only=True)

    def test_data_reads_are_ignored(self):
        read = change("data.azurerm_client_config.current", ["delete"], mode="data")
        self.assertEqual(review(plan(read)), [])

    def test_unusable_plans_are_rejected(self):
        for bad in ({}, {"format_version": "2.0"}, plan() | {"errored": True},
                    plan() | {"complete": False}, plan() | {"deferred_changes": [{}]},
                    plan(change(ACCOUNT, ["teleport"])), {"format_version": "1.0"}):
            with self.assertRaises(ValueError):
                review(bad)


@unittest.skipUnless(shutil.which("terraform"), "Terraform is not installed")
class RealPlan(unittest.TestCase):
    """Uses the built-in terraform_data resource, so nothing reaches a cloud."""

    def test_replacement_from_terraform_is_held(self):
        with tempfile.TemporaryDirectory() as folder:
            env = os.environ | {"TF_DATA_DIR": str(Path(folder, ".terraform")),
                                "CHECKPOINT_DISABLE": "1"}

            def terraform(*args):
                return subprocess.run(["terraform", *args], cwd=folder, env=env,
                                      check=True, capture_output=True, text=True).stdout

            Path(folder, "main.tf").write_text(
                'variable "sku" { default = "a" }\n'
                'resource "terraform_data" "store" { triggers_replace = var.sku }\n')
            terraform("init", "-input=false")
            terraform("apply", "-input=false", "-auto-approve")
            terraform("plan", "-input=false", "-var=sku=b", "-out=next.tfplan")
            found = review(json.loads(terraform("show", "-json", "next.tfplan")))
            self.assertEqual(found, ["replace: terraform_data.store"])


if __name__ == "__main__":
    unittest.main()
