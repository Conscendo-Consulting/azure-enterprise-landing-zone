"""Compare redacted operational evidence against an approved inventory."""
import json
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path
from uuid import UUID

ROLES = {"management", "identity", "connectivity", "claims", "intake"}
APPS = {"claims", "intake"}


def unique(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError("duplicate field")
        result[key] = value
    return result


def verify(expected, evidence, now):
    ids = expected["subscriptions"]
    if set(ids) != ROLES or len(set(ids.values())) != 5:
        raise ValueError("inventory")
    for item in [*ids.values(), expected["tenant_id"]]:
        if str(UUID(item)) != item or UUID(item).int == 0:
            raise ValueError("identifier")
    if expected["tenant_id"] != evidence["tenant_id"]:
        raise ValueError("tenant")
    if expected["profile"] not in ("isolated", "inspected"):
        raise ValueError("profile")
    if type(expected["enable_defender_cspm"]) is not bool:
        raise ValueError("defender choice")
    if set(evidence["observations"]) != set(ids.values()):
        raise ValueError("coverage")
    failures = []
    for role, sub in sorted(ids.items()):
        row = evidence["observations"][sub]
        stamp = datetime.fromisoformat(row["last_activity"].replace("Z", "+00:00"))
        if not timedelta(0) <= now - stamp <= timedelta(hours=2):
            failures.append(f"{role}: missing recent activity")
        branch = "applications" if role in APPS else "platform"
        parent = f"{expected['prefix']}-{expected['environment']}-{branch}"
        if row["parent"] != parent:
            failures.append(f"{role}: incorrect placement")
        if role in APPS:
            for field, value in {
                "public_ip": "RequestDisallowedByPolicy",
                "anonymous_blob": "RequestDisallowedByPolicy",
                "unsafe_storage": "RequestDisallowedByPolicy",
                "unsafe_vault": "RequestDisallowedByPolicy",
                "cross_team_read": "AuthorizationFailed",
                "team_write": "AuthorizationFailed",
                "team_read": "Succeeded",
                "inbound": "DeniedByNsg",
                "vault_audit": "CentralWorkspaceConfirmed",
                "egress": "FirewallDenied" if expected["profile"] == "inspected" else "Dropped",
            }.items():
                if row.get(field) != value:
                    failures.append(f"{role}: {field}")
            if expected["enable_defender_cspm"] and row.get("cspm") != "Standard":
                failures.append(f"{role}: cspm")
    return failures


def main(paths):
    if len(paths) != 2:
        print("Usage: python acceptance/check.py inventory.json evidence.json")
        return 2
    try:
        records = [json.loads(Path(p).read_text(), object_pairs_hook=unique) for p in paths]
        failures = verify(*records, datetime.now(timezone.utc))
    except (OSError, ValueError, TypeError, KeyError, AttributeError, OverflowError):
        print("BLOCKED. Missing or invalid inventory or observations.")
        return 2
    for failure in failures:
        print("BLOCKED", failure)
    if not failures:
        print("Evidence matches the inventory. Verify source records before approval.")
    return int(bool(failures))


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
