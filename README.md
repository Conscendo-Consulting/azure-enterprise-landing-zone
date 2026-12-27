![conscendo](docs/conscendo.png)

# Azure enterprise landing zone for healthcare teams

[![Terraform](https://github.com/Conscendo-Consulting/azure-enterprise-landing-zone/actions/workflows/infra.yml/badge.svg)](https://github.com/Conscendo-Consulting/azure-enterprise-landing-zone/actions/workflows/infra.yml)

A healthcare organization is bringing claims and patient intake onto Azure. Each team needs to inspect its own environment. Network engineers need one place to control egress, and operations needs to trace changes across subscriptions. The examples use synthetic identifiers and deploy no patient data or application code.

> **Preview.** The tests run against mocks and local fixtures. This platform has not yet been deployed to Azure. Complete [live tenant acceptance](docs/acceptance.md) before relying on it.

| Start here | What you can review | Azure access |
|---|---|---|
| [Request tests](infra/request) | Check a network allocation and group identifiers | None |
| [Single sandbox](infra) | Review one application resource group with a direct public IP restriction | Mock or one subscription |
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

The default plan leaves subscriptions in their current management groups. The restriction on public IP resources reaches applications through inheritance only after placement. Policies start in report-only mode and block once `enforce_policies` is true. The rollout follows [An Azure landing zone with policy as code](https://conscendoconsulting.com/insights/azure-landing-zone/). Each subscription separately exports activity logs to the management workspace.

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

## Can the claims team inspect its sandbox without changing it?

A platform engineer receives an approved subscription, an Entra group and a network allocation. The claims team needs to inspect the environment before any application is deployed. This first slice of an Azure enterprise landing zone creates five resources in an existing sandbox subscription.

```mermaid
flowchart TD
  accTitle: Claims sandbox provisioning
  accDescr: Check the request, create the network and public IP restriction, then verify Reader access.
  A[Approved request] --> B{Valid identifiers and network?}
  B -->|No| C[Stop the plan]
  B -->|Yes| D[Claims resource group in the selected region]
  D --> E[Policy denies new public IP resources]
  D --> F[Virtual network /24]
  F --> G[Application subnet /26]
  G --> H[Assign Reader to claims group]
  E --> H
  H --> I[Verify effective rights and policy enforcement]
  classDef default fill:#f2f5f8,stroke:#65798e,color:#10243d
  classDef focus fill:#10243d,stroke:#ff7900,stroke-width:2px,color:#ffffff
  classDef result fill:#ffffff,stroke:#b44b00,stroke-width:2px,color:#10243d
  class B focus
  class I result
```

The platform team owns changes. The group receives Reader at resource group scope. Inherited permissions still apply. Disabling default outbound access on the subnet leaves explicit network paths possible. The public IP policy does not prevent public endpoints on managed services.

### Try a request without Azure

Use Terraform 1.12.2. Run these commands from the repository root.

```sh
terraform -chdir=infra/request test
terraform -chdir=infra fmt -check -recursive
```

The fixture requests 10.24.8.0/24. The application receives 10.24.8.0/26 and three /26 blocks remain available. Change the request to 10.24.8.3/24 to see validation reject a host address. The tests also cover a wrong prefix, an out-of-pool range, malformed input, naming and identity syntax.

### Check the Azure plan with a mock provider

```sh
terraform -chdir=infra init -backend=false -lockfile=readonly
terraform -chdir=infra validate
terraform -chdir=infra test
```

These checks require the AzureRM plugin. The mock checks role scope, policy targeting and subnet settings. Only the [sandbox acceptance procedure](docs/operations.md) can establish effective permissions and denial in a tenant.

### Sandbox design boundary

The platform owner supplies the subscription, management group placement, IP allocation, identity lifecycle and monitoring. This example leaves those shared services unchanged. A resource group is a narrow delegation scope within that subscription. Separate subscriptions remain appropriate for independent policy, billing and lifecycle requirements.

See [Microsoft's subscription vending guidance](https://learn.microsoft.com/azure/architecture/landing-zones/subscription-vending) and the [policy definition](https://github.com/Azure/azure-policy/blob/master/built-in-policies/policyDefinitions/General/InvalidResourceTypes_Deny.json). See [license scope](NOTICE.md) before reusing brand assets.
