# Rolling out the healthcare platform

The platform team owns one environment per state, in East US 2 unless `location` names another region. Start with five empty subscriptions in one tenant. Claims and intake have different operators and address allocations. Neither team needs permission to deploy infrastructure to inspect it.

## Hierarchy and network relationships

```mermaid
flowchart TD
  accTitle: Management groups and spoke peering
  accDescr: Dotted lines indicate proposed placement. Claims and intake peer with the hub and the inventory identity reads workspace monitoring data.
  P[Approved parent] --> E[Environment]
  E --> F[Platform management group]
  E --> A[Applications management group]
  F -.-> C[Connectivity]
  F -.-> M[Management]
  F -.-> I[Identity]
  A -.-> X[Claims]
  A -.-> Y[Intake]
  X <-->|Peering| C
  Y <-->|Peering| C
  I -->|Monitoring Reader| M
  classDef default fill:#f2f5f8,stroke:#65798e,color:#10243d
  classDef focus fill:#10243d,stroke:#ff7900,stroke-width:2px,color:#ffffff
  classDef result fill:#ffffff,stroke:#b44b00,stroke-width:2px,color:#10243d
  class F,A focus
  class X,Y result
```

Dotted links show proposed subscription placement.

## Ownership and blast radius

| Subscription | Platform resources | Access and evidence |
|---|---|---|
| Management | Log Analytics workspace with 30-day retention | Receives activity logs from all five subscriptions |
| Identity | User-assigned inventory identity | Monitoring Reader on the workspace only |
| Connectivity | Hub, peerings, Key Vault private DNS zone and optional firewall | Platform operators control routes and DNS |
| Claims | First application spoke with an inbound deny rule | Claims group receives Reader on its resource group |
| Intake | Second application spoke | Intake group receives Reader on its resource group |

The inventory identity is reserved for a future monitoring job. No compute is attached. Treat its workspace log access as sensitive. Keep patient identifiers out of resource names, tags, logs and test inputs. The two Reader grants are additive. Audit existing access through parent scopes and nested groups.

Use Entra Privileged Identity Management for human operators outside this root. Separate network changes from access administration. Require approval, MFA, an expiry and a change reference for elevation. Verify that assignments expire and record the activation in the change log. The [security configuration](security.md) optionally schedules eight hours of eligibility. Configure activation rules separately.

Each spoke subnet has a network security group that denies inbound traffic from the virtual network, including peered networks. The platform team adds reviewed allow rules at a lower priority number before a workload accepts connections. Azure does not apply these rules to private endpoints unless the subnet's private endpoint network policies are enabled.

## Choosing a profile

| Option | Default route on both application subnets | Cost considerations |
|---|---|---|
| Mock tests | Plan only | No Azure resources |
| isolated (default) | Drop via None | DNS, log ingestion and network traffic can incur charges |
| inspected | VirtualAppliance via the hub firewall private IP | Adds a Standard firewall, public IP, traffic processing and firewall logs |

No firewall allow rules are provisioned. Review and approve destinations separately. Never infer isolation from a default route alone. Check more-specific routes, private endpoints and existing access paths. The spokes have no direct peering or configured transit route to one another.

For a reserved 10.42.0.0/16, the hub uses 10.42.0.0/24, claims uses 10.42.1.0/24 and intake uses 10.42.2.0/24. Each application subnet uses the first /26. The inspected profile uses the first hub /26 for AzureFirewallSubnet. A shared Key Vault private DNS zone links all three networks. Workload owners must supply their own private endpoints and records. Check for conflicting existing zones before linking.

## Review before deployment

1. Select a dedicated non-root management group as parent. Confirm the tenant, group object IDs and subscription owners. Inventory inherited policies, roles, diagnostic settings and current parents. Reserve a non-overlapping /16. Check regional availability and budget before enabling inspection.
2. Confirm Microsoft.Management, Microsoft.Network, Microsoft.ManagedIdentity, Microsoft.Insights, Microsoft.OperationalInsights and Microsoft.PolicyInsights are registered where needed, plus Microsoft.Security in both application subscriptions before enabling Defender CSPM. Provider auto-registration is off. Use scoped credentials for resource creation, workspace diagnostics, the two Reader assignments, the monitoring role and management group policy. Keep subscription move rights separate.
3. In enterprise, use the variables block of the [mock fixtures](../enterprise/tests/platform.tftest.hcl) as a field guide. Supply real values privately. Choose a unique prefix and one of dev, test or prod. Isolate each environment with distinct subscriptions, network ranges and access-controlled, locked state. Configure that backend before live initialization. The sample defaults to local state.
4. Review a saved plan with move_subscriptions left false. The hierarchy and policy will exist but the new policy cannot govern subscriptions outside the applications branch. Confirm any existing equivalent controls before attaching workloads. Review the placement output with the hierarchy owner.
5. If Terraform will manage membership, review a separate plan with move_subscriptions enabled. It associates all five subscriptions. Approve inherited access changes and recovery rights before any move. Otherwise the hierarchy owner places subscriptions externally and keeps this flag false. Keep one owner for each association.

## Test, report, then enforce

Four rules can block: `public-ip`, `storage`, `anonymous-blob` and `vault`. Each moves through three stages on its own.

| Stage | Setting | A write that breaks the rule |
|---|---|---|
| Test | `rule_test = { subscription_id = "<sixth subscription>", controls = ["storage"] }` | Blocked in the test subscription |
| Report | Default | Succeeds in the applications group and is listed as noncompliant |
| Enforce | `enforced_controls = ["storage"]` | Blocked in the applications group |

The test subscription must sit under this estate's management group and outside the applications group. With `move_subscriptions = true`, Terraform creates a rule-test group and places it there. Otherwise the hierarchy owner places it. The diagnostics rule only audits.

1. Commit the change and run `export TF_VAR_revision="$(git rev-parse HEAD)"` from a clean checkout. Application enforcement requires a full commit ID. The digest for the built-in public IP policy identifies its definition ID and assigned parameters, so keep a separate copy of the Azure definition for historical comparison.
2. Apply with the rule named in `rule_test`. Wait for propagation, then try one permitted and one prohibited deployment in the test subscription. Keep both results with `terraform output policy_record`, which lists the revision, a digest of each rule and where it blocks.
3. Wait for evaluation in the applications group, give each finding an owner and fix or exempt it.
4. Review a plan that adds the rule to `enforced_controls`, then repeat the two deployments. To roll back, remove the name and apply.

`enforce_policies = true` enforces all four at once. Terraform orders both types of exemption after managed subscription placement. Allow time for Azure to propagate the hierarchy change. For externally managed placement, verify the parent before submitting exemptions.

### Upgrading an existing estate

1. Save the current assignments, definition versions, exemptions and deployment revision. Compare the new plan with the approved scope and test it on the separate subscription first.
2. Pause application writes before applying the migration. Preserve existing enforcement flags, set the reviewed revision and confirm the split exemption scopes below. Apply the saved plan during the change window.
3. Wait for propagation. Check one permitted write and separate denied writes for every enforced rule, including both storage controls. Keep the [evidence](acceptance.md) with the policy record.
4. If a check fails, keep writes paused. Restore the prior definitions, assignments and approved exemptions from the previous revision using a reviewed recovery plan. Verify the original controls again before reopening writes.

- Anonymous blob access moved from the `storage` rule to its own `anonymous-blob` rule. An exemption that names only `storage` no longer covers it. Add `anonymous-blob` where the approval still applies.
- The initiative assignment is now always enforced and each rule's effect decides what blocks. An estate with `enforce_policies = true` keeps blocking, but Terraform updates definitions before the assignment, so blocking can lapse during that apply. Pause risky deployments until it finishes and repeat the prohibited write.
- An estate that enforced these assignments before release 0.1.0-rc.2 stops blocking unless it sets one of the two variables.

## Rehearse recovery in another region

Use a separate state, subscriptions, prefix and address pool, and set `location` to the recovery region. Management group names and policy names come from the prefix and environment, so reusing them collides with the primary estate. Changing `location` on an existing state replaces its resources. Check that the recovery workload deploys under the same policies and can reach shared DNS, keys and monitoring.

## Acceptance in a dedicated test tenant

- Complete these probes with `enforce_policies = true`. In report-only mode prohibited writes succeed.
- From each spoke's test NIC, run Network Watcher IP flow verify for an inbound connection from a hub address. Expect Deny by `deny-inbound-from-virtual-network`.
- Confirm both peerings per spoke show Connected. Inspect effective routes on temporary test NICs. Verify each default next hop against the table and test a denied destination. For inspection, correlate the deny event with firewall logs.
- Resolve an approved test vault private endpoint from each spoke after adding its DNS record. Check the returned address against the endpoint NIC.
- With isolated test group members, read the assigned network. Verify writes and cross-team reads fail. After placement, use an authorized test operator to verify a public IP request fails under the applications policy. Check the assignment ID. Immediately remove any unexpected public IP.
- Generate a synthetic administrative event in each subscription. Query the workspace and compare the five distinct IDs against the approved inventory. Investigate missing events before handoff.

```kusto
AzureActivity
| where TimeGenerated > ago(2h)
| summarize Events=count(), Latest=max(TimeGenerated) by SubscriptionId
```

## Recovery and removal

Keep an inventory of original parents outside Terraform. Before removing the hierarchy, restore the original placement under a reviewed change. Removing an association alone does not encode the old parent. Coordinate state ownership with the hierarchy owner and inspect a fresh plan before continuing. Confirm effective access and policies after every move.

For egress rollback, review a change to isolated and verify the drop routes before removing the inspection path. Drain workloads and remove external dependencies first. Preserve required logs, check resource groups for unmanaged assets and review the destruction plan. Verify the firewall and public IP are gone, restore any prior diagnostic routing and release IP space last. Never destroy a shared workspace or a hierarchy with other subscriptions attached.
