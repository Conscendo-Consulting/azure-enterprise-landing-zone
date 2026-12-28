# Release notes

## 0.5.0-preview · 2026-12-27

- Enforce policy rule by rule with `enforced_controls`, and try a rule first on a separate `rule_test` subscription. `enforce_policies` still enforces everything.
- Record the source `revision` and rule digests on assignments and in the `policy_record` output.
- **Action needed before enforcing.** Set `revision` to the reviewed full commit ID. Application enforcement requires it when `enforce_policies` is true or `enforced_controls` is nonempty.
- **Action needed for exemptions.** Anonymous blob access is now its own `anonymous-blob` rule, so a `storage` exemption no longer covers it.
- Blocking can lapse during the upgrade apply. See [upgrading an existing estate](docs/platform.md#upgrading-an-existing-estate).

## 0.4.0-preview · 2026-12-27

**Preview.** Enterprise deny rules start in report-only mode. Key Vault diagnostics remain audit-only after enforcement. The standalone sandbox enforces its public IP restriction immediately. Complete [live tenant acceptance](docs/acceptance.md) before relying on the platform.

- Policy assignments now return a message that names the rule and the accepted values.
- Explain the rollout in a [decision record](docs/decision-001.md) and provide a separate [sandbox walkthrough](docs/sandbox.md).
- Refresh the architecture diagram and link the walkthrough to related design guidance.
- Enable automatic squash merges for eligible Dependabot patch and minor updates after required checks pass.

## 0.1.0-rc.3

- Reject `--allow` in tag-only reviews. Normal reviews now distinguish approved destructive changes from plans with none.
- Reject full initiative waivers, including combinations of configured exemptions on a resource and its ancestors. Review existing exemptions before upgrading.
- Order resource group and resource exemptions after Terraform-managed subscription placement. Verify external placement and policy propagation separately.

## 0.1.0-rc.2

- Added migration checks: a six-question readiness score with security and recovery holds, and a Terraform plan gate for destructive changes.
- Added a network security group to each enterprise spoke that denies inbound traffic from the virtual network.
- Documented the spoke module contract and how to upgrade it.
- **Action needed for an enforced estate.** Enterprise policy assignments now report without blocking unless `enforce_policies` is true.
- The storage rule also requires disabled public network access.
- Added time-limited policy exemptions with approver, compensating measure, ticket and review date.
- Added a `location` variable to the sandbox and enterprise roots for recovery rehearsals.
- The handoff check requires evidence that each spoke blocks inbound traffic.
- Upgraded all three roots to AzureRM 5.16. The private DNS zone links now reference the zone by ID.

Existing enterprise states gain two resources per spoke on the next plan. The single sandbox in infra is unchanged.

## 0.1.0-rc.1

Private review candidate for the initial Azure healthcare landing zone.

- Added the isolated claims sandbox and the separate five-subscription platform.
- Added optional firewall routing, activity logging, managed identity, healthcare policy controls, vault audit exports, Defender CSPM and time-limited network eligibility.
- Added an optional MCA subscription order with separate billing state and cancellation safeguards.
- Added a Python handoff check and negative tests for missing or inconsistent evidence.

### Upgrade from the original sandbox

Keep existing sandbox state at infra. Enterprise and vending require new, separate backends. Never point a new root at existing sandbox state. No live subscription, placement, policy or pricing change is part of the source release.

### Verification boundary

CI checks formatting, locked provider initialization, schema validation, mock plans and synthetic acceptance records. The archive contains source and documentation only. Compare SHA256SUMS and REVISION with the approved pull request head. Live tenant tests, billing approval, operational sign-off and public distribution remain separate decisions.
