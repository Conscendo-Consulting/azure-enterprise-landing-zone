![conscendo](docs/conscendo.png)

# Azure enterprise landing zone for healthcare teams

[![Terraform](https://github.com/Conscendo-Consulting/azure-enterprise-landing-zone/actions/workflows/infra.yml/badge.svg)](https://github.com/Conscendo-Consulting/azure-enterprise-landing-zone/actions/workflows/infra.yml)

A healthcare organization is bringing claims and patient intake onto Azure. Each team needs to inspect its own environment. Network engineers need one place to control egress, and operations needs to trace changes across subscriptions. The examples use synthetic identifiers and deploy no patient data or application code.

## At a glance

| | |
|---|---|
| **Decision** | Give each application team its own subscription and read access, while one platform team owns networking, policy and logs. |
| **Tradeoff** | Enterprise policy starts in report-only mode, so prohibited changes still succeed until the platform team enforces each rule. |
| **How to check it** | Run the mock tests and the two offline migration checks. None needs an Azure account. |
| **Left out** | Application code and data, firewall allow rules, a policy deployment pipeline and per-team deployment identities. |
| **Status** | **Preview.** An illustrative example with synthetic data, not client work. It has not been deployed to Azure. Complete [live tenant acceptance](docs/acceptance.md) before relying on it. |

[An Azure landing zone with policy as code](https://conscendoconsulting.com/insights/azure-landing-zone/) is the reference architecture, a proposed design that covers subscription structure, identity, networking, logging, subscription creation, staged policy rollout, exemptions and platform recovery. This repository is a smaller worked example of it. Its hierarchy has platform and application groups and an optional rule test group, and it has no automated subscription vending or policy deployment pipeline.

| Start here | What you can review | Azure access |
|---|---|---|
| [Request tests](infra/request) | Check a network allocation and group identifiers | None |
| [Single sandbox](docs/sandbox.md) | Review one application resource group with a direct public IP restriction | Mock or one subscription |
| [Enterprise platform](enterprise) | Compare two application spokes, three platform subscriptions and two egress profiles | Mock or five dedicated subscriptions |
| [Subscription vending](vending) | Review an optional five-subscription MCA order | Mock or an authorized billing scope |
| [Migration checks](docs/migration.md) | Score migration candidates and hold a Terraform plan that replaces a resource | None |
| [Handoff checks](acceptance) | Compare operational observations with an approved inventory | None for fixtures |

Use separate state for each Terraform root. Run the mock tests first with Terraform 1.12.2 and the locked AzureRM provider.

[Security controls](docs/security.md) · [Subscription workflow](docs/vending.md) · [Acceptance guide](docs/acceptance.md) · [Release notes](CHANGELOG.md)

## Migrating onto the landing zone

A landing zone is where a migration arrives. Two questions come up on the way, and each has a small offline check here.

**Which workload moves first?** Six evidence questions give a score. Unverified controls or an unrehearsed recovery hold the move whatever the total.

```sh
python3 migration/readiness.py migration/candidates.example.json
```

```text
 90  reporting-portal  Consider a first-wave rehearsal
 95  customer-portal  HOLD: recovery has not been demonstrated
```

**Would you approve this Terraform plan?** A tag change should not replace a storage account. The plan gate holds unapproved destroys, replacements and removals from state. Use `--tags-only` for a tag change. This mode rejects destructive approvals.

```sh
terraform -chdir=enterprise show -json review.tfplan > review.tfplan.json
python3 migration/plan_gate.py review.tfplan.json --tags-only
```

The [migration guide](docs/migration.md) walks from the first score to retiring the old environment.

## How the platform fits together

![Five subscriptions with two application networks peered to a central Azure hub](docs/architecture.svg)

The default plan leaves subscriptions in their current management groups. The restriction on public IP resources reaches applications through inheritance only after placement. Enterprise rules start in report-only mode. An optional `rule_test` subscription blocks with a named rule first. `enforced_controls` then enforces public IPs, storage network access, anonymous blob access and Key Vaults one at a time, and `enforce_policies` enforces them all. Set `TF_VAR_revision` to the reviewed Git commit before enabling application enforcement. A blocked request names the rule and the accepted values. The Key Vault diagnostics check remains audit-only. It reports missing audit logs without blocking deployment. Each subscription separately exports activity logs to the management workspace.

### Check the platform and subscription order

```sh
terraform -chdir=enterprise fmt -check -recursive
terraform -chdir=enterprise init -backend=false -lockfile=readonly
terraform -chdir=enterprise validate
terraform -chdir=enterprise test
terraform -chdir=vending init -backend=false -lockfile=readonly
terraform -chdir=vending validate
terraform -chdir=vending test
python3 -m unittest discover -s acceptance -v
python3 -m unittest discover -s migration -v
```

Initialization downloads the provider. The tests use mocks and never contact Azure. Review the [platform design and rollout](docs/platform.md) for route behavior, privileged access, billing and removal. The [test fixtures](enterprise/tests/platform.tftest.hcl) show the input shape.

## One application resource group first

[The sandbox walkthrough](docs/sandbox.md) is a smaller starting point: five resources in one subscription you already have.

## From conscendo

- [Azure Policy](https://conscendoconsulting.com/services/azure-policy/), [platform engineering](https://conscendoconsulting.com/services/platform-engineering/) and [cloud migration](https://conscendoconsulting.com/services/cloud-migration/) describe how we deliver this work.
- [Replacing the Azure provisioning queue](https://conscendoconsulting.com/insights/devops-catalog/) is project experience where policy checks applied to self-service requests. This repository is not code from that project.

## Further reading

[Decision record](docs/decision-001.md) · [Platform design](docs/platform.md) · [Threat model and controls](docs/security.md) · [Changelog](CHANGELOG.md) · [Security policy](SECURITY.md) · [MIT and asset terms](NOTICE.md) · [conscendo](https://conscendoconsulting.com/)
