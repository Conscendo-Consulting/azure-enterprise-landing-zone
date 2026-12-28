# Healthcare platform controls

The platform processes synthetic infrastructure requests. No patient records, identifiers, access tokens or clinical payloads belong in this repository, change tickets, tags or telemetry. These examples do not establish regulatory compliance. The organization owns data classification, contractual requirements, retention, incident response and independent assessment.

## Enforcement boundaries

| Risk | Implemented control | Evidence to review |
|---|---|---|
| Public IP on an application | Separate deny assignment under applications | Denial identifies deny-public-ip |
| Unprotected storage | Deny account writes unless HTTPS is required, the minimum TLS value is TLS1_2 and public network access is disabled | Controlled negative creation and compliant positive test |
| Anonymous blob access | Separate rule that denies account writes unless blob public access is false | Negative creation that breaks only this setting |
| Exposed or purgeable vault | Deny vault writes without disabled public network access and purge protection | Negative test followed by private endpoint and DNS verification |
| Missing vault audit logs | AuditIfNotExists checks destination and enabled audit events on one diagnostic setting. Enrolled vaults get a managed AuditEvent export | Policy evaluation and an actual event in the central workspace |
| Lateral traffic into a spoke | Network security group denies inbound from the virtual network | Effective security rules and a denied connection probe |
| Excess access | Team Reader grants on separate groups and optional short-lived network eligibility | Effective assignments, negative access tests and activation history |
| Undetected posture changes | Optional paid Defender CSPM on both application subscriptions | Confirm CloudPosture tier and review recommendations |

A deny effect applies in the applications group only when its rule is in `enforced_controls` or `enforce_policies` is true. The default reports findings without blocking. See [the rollout stages](platform.md#test-report-then-enforce).

The initiative applies to descendants of the applications management group. Confirm both subscriptions are placed correctly and that no exemption masks a test. Deny rules affect writes. Review existing resources separately. Accounts limited to selected public networks are also denied, so use private endpoints or an approved exemption. Add workload-specific private endpoints, backups and data-plane permissions before placing sensitive information in a service.

## Operational decisions

- **Vault exports.** Supply vaults with claims and intake sets of complete vault resource IDs. Empty lists manage nothing. Verify that the target is owned by the stated application and that central-audit is available. Import or reconcile existing settings first. Check permissions on both the vault and workspace. Removing a listed vault can remove its export. Establish replacement logging before removal.
- **Defender.** Leave enable_defender_cspm false when another team manages pricing. Enabling it manages the billable Standard CloudPosture plan in both application subscriptions. Inspect existing plans, extensions and budgets first. After adoption, switching it off can change existing protection. Review any deletion with the security owner. Other Defender plans remain outside this example.
- **Privileged access.** With network_eligibility omitted there is no eligible grant. To schedule maintenance, supply a separately verified principal_id, a CHG ticket and an RFC3339 start. The provider requests eight hours of Network Contributor eligibility on the connectivity resource group. That scope includes firewall and peering changes. An eligibility period differs from an activated session. Confirm licensing, approval, MFA, activation duration, group membership and emergency access before enabling. Never reuse a team Reader group or a principal nested in one. The input checks only catch direct ID reuse.
- **Exception handling.** Add each approved exception to `exemptions`, keyed by name, with a resource group or resource `scope`, the `controls` it covers, `approver`, compensating `measure`, `ticket` and `review_by` date. Azure stops honoring the exemption after that date. Keep these records in the organization's private configuration repository so changes are reviewed, not in this repository. Subscription-wide exemptions are rejected. At each target, the configured waivers must leave at least one initiative control in scope. Terraform combines waivers on the same resource ID and its ancestors, ignoring case. Check for additional exemptions managed outside this state. Remove expired entries from configuration after review because they still count in this check. Retest after removal.

```hcl
exemptions = {
  claims-archive = {
    scope     = "/subscriptions/<claims id>/resourceGroups/rg-archive"
    controls  = ["storage"]
    approver  = "Security owner"
    measure   = "IP rules reviewed weekly"
    ticket    = "CHG123456"
    review_by = "2030-01-01T00:00:00Z"
  }
}
```

Use `policy = "public-ip"` with no controls to exempt the public IP assignment.

## Trust boundaries

1. A billing operator can create chargeable subscriptions. The vending root has its own credentials and state. A second person reviews the saved order.
2. A platform operator can change inherited policy and reachability. Capture prior placement and routes, use a test hierarchy and validate effective behavior before handoff.
3. A log reader may see sensitive metadata from multiple teams. Restrict workspace access, review queries and monitor export gaps. The 30-day example is an engineering default subject to a retention decision.
4. Repository changes can affect future deployments. CI runs synthetic plans with read-only repository permissions. Protect merge rights and compare the source revision and digest against the approved release.

[Azure policy definitions](../enterprise/security.tf) · [Network role reference](https://learn.microsoft.com/azure/role-based-access-control/built-in-roles/networking) · [Azure Monitor diagnostic policies](https://learn.microsoft.com/azure/azure-monitor/essentials/diagnostics-settings-policies-deployifnotexists) · [Defender CSPM](https://learn.microsoft.com/azure/defender-for-cloud/concept-cloud-security-posture-management)
