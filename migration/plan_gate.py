"""Hold a Terraform plan that would destroy, replace or forget a resource.

Reads the output of `terraform show -json <saved plan>`. Addresses and attribute
names are reported. Values are never printed because plans can contain secrets.
"""

import argparse
import json
import sys
from pathlib import Path

DESTRUCTIVE = {
    ("delete",): "destroy",
    ("delete", "create"): "replace",
    ("create", "delete"): "replace",
    ("forget",): "forget",
    ("create", "forget"): "replace",
}
SAFE = {("no-op",), ("read",), ("create",), ("update",)}
TAG_FIELDS = {"tags", "tags_all"}


def changed_fields(change):
    before, after = change.get("before") or {}, change.get("after") or {}
    unknown = change.get("after_unknown") or {}
    fields = {k for k in before.keys() | after.keys() if before.get(k) != after.get(k)}
    # A value known only after apply cannot be assumed unchanged.
    return fields | {k for k, v in unknown.items() if _has_unknown(v)}


def _has_unknown(value):
    if isinstance(value, dict):
        return any(map(_has_unknown, value.values()))
    if isinstance(value, list):
        return any(map(_has_unknown, value))
    return value is True


def review(plan, allow=(), tags_only=False):
    """Return the reasons to hold the plan. An empty list means none were found."""
    if tags_only and allow:
        raise ValueError("Tag-only plans cannot have destructive approvals")
    if str(plan.get("format_version", "")).split(".")[0] != "1":
        raise ValueError("Unsupported plan format")
    if plan.get("errored") or plan.get("complete") is False or plan.get("deferred_changes"):
        raise ValueError("Plan is errored or incomplete")
    if "planned_values" not in plan:
        raise ValueError("Not a saved plan")

    findings, unused = [], set(allow)
    for item in plan.get("resource_changes", []):
        address, change = item["address"], item["change"]
        if item.get("deposed"):
            address = f"{address} (deposed)"
        actions = tuple(change["actions"])
        if actions in DESTRUCTIVE:
            if address in unused:
                unused.discard(address)
            elif item.get("mode") == "managed":
                findings.append(f"{DESTRUCTIVE[actions]}: {address}")
            continue
        if actions not in SAFE:
            raise ValueError(f"Unknown actions for {address}")
        if tags_only and item.get("mode") == "managed":
            if actions == ("create",):
                findings.append(f"create in a tag-only change: {address}")
            elif actions == ("update",):
                extra = sorted(changed_fields(change) - TAG_FIELDS)
                if extra:
                    findings.append(f"changes {', '.join(extra)}: {address}")
    # A stale approval must not linger and cover a later, unreviewed change.
    findings.extend(f"approval matches nothing: {address}" for address in sorted(unused))
    return findings


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("plan", type=Path, help="JSON from terraform show -json")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--allow", action="append", default=[], metavar="ADDRESS",
                      help="approve a destroy, replacement or forget by exact address")
    mode.add_argument("--tags-only", action="store_true",
                      help="hold all managed changes except tag updates")
    args = parser.parse_args(argv)
    try:
        findings = review(json.loads(args.plan.read_text()), args.allow, args.tags_only)
    except (OSError, ValueError, TypeError, KeyError, AttributeError) as error:
        print(f"BLOCKED. Unreadable or unusable plan ({type(error).__name__}).")
        return 2
    for finding in findings:
        print("HOLD", finding)
    if not findings:
        if args.allow:
            print("Only approved destructive changes found. Review the plan before applying it.")
        else:
            print("No destructive changes found. Review the plan before applying it.")
    return int(bool(findings))


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
