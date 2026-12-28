# Handoff evidence

Run the [platform probes](platform.md) after placement, enforcement (`enforce_policies = true`) and policy propagation in a dedicated test tenant. Preserve original evidence with timestamps and correlation IDs in a restricted system. Use synthetic resources and test identities. Do not put live files in the repository.

Use two separate storage probes. For `unsafe_storage`, leave anonymous access disabled and violate only the network rule. For `anonymous_blob`, keep public networking disabled, HTTPS required and minimum TLS at 1.2, then request `allowBlobPublicAccess = true`. Verify the failing initiative reference for each probe. A single denial cannot establish both results.

## Independent review

Have a reviewer obtain inventory separately from the operator who collects observations. Compare both to the authorized change. Before accepting a deny result, confirm the caller had permission and the expected assignment caused it. Verify a compliant request succeeds. A denial by an unrelated policy is insufficient. Remove any unexpected resources immediately.

1. Prepare a private inventory JSON object from the approved tenant_id, prefix, environment and subscriptions mapping. Include profile (isolated or inspected) and enable_defender_cspm (a JSON boolean). Use the [vending handoff](vending.md) only after comparison with the authorized inventory.
2. Prepare a second private JSON object containing tenant_id and observations. Key observations by each of the five subscription UUIDs. Each value contains parent (direct management group name) and last_activity (UTC timestamp of the newest verified synthetic activity in the central workspace). Use the [activity query](platform.md) and check the operation and caller in the source logs.
3. Add the fields below to both application observations. Use separate test identities for claims and intake. The [unit test fixture](../acceptance/test_check.py) illustrates the complete shape with fake identifiers and a fixed clock.

| Field | How to establish the value |
|---|---|
| public_ip, unsafe_storage, anonymous_blob, unsafe_vault | For each prohibited write, verify RequestDisallowedByPolicy and the assigned policy ID |
| team_read | Confirm Succeeded on its own virtual network |
| inbound | Enter DeniedByNsg after IP flow verify or an effective rule check shows `deny-inbound-from-virtual-network` blocking a connection from a hub address |
| team_write, cross_team_read | Confirm AuthorizationFailed on a write and on reading the opposite spoke |
| vault_audit | Perform a synthetic audited action and confirm its vault and correlation ID at the expected destination before entering CentralWorkspaceConfirmed |
| egress | Verify Dropped against the route and failed probe, or FirewallDenied against the matching firewall deny log |
| cspm | When opted in, check Standard for CloudPosture in each application subscription |

Run with Python 3.11 or later from the repository root.

```sh
python3 acceptance/check.py "$PRIVATE_DIR/approved.inventory.json" "$PRIVATE_DIR/run.evidence.json"
```

Exit 0 means the records match. Exit 1 identifies failed probes. Exit 2 indicates invalid inputs or incomplete inventory. A future timestamp or activity older than two hours blocks handoff. The checker validates operator-supplied records. It cannot authenticate an Azure response, prove causal attribution or replace review. If no test vault exists, record the gap and hold acceptance until a controlled test can be completed.

## Release decision

Record the tested commit, reviewer, source references, exceptions and rollback owner. Verify approved access expiry, inspect a no-change plan for each managed state and retain evidence before removing test assets. Keep deployment approval separate from code review and from any decision to publish the repository.
