# Migrating workloads onto the landing zone

The platform in this repository is the destination. This guide covers the decisions around the move: which workload goes first, how to rehearse it, how to review each infrastructure change and when the old environment can be retired. The checks run offline and never contact Azure.

```mermaid
flowchart TD
  accTitle: Migration readiness and release review
  accDescr: Hold a migration for missing controls, untested recovery or unapproved changes. Verify the new environment before retiring the old one.
  A[Score candidates] --> B{Controls verified and recovery rehearsed?}
  B -->|No| C[Hold and close the gap]
  B -->|Yes| D[Rehearse cutover and rollback]
  D --> E[Review the Terraform plan]
  E --> F{Any unapproved destroy, replacement or removal from state?}
  F -->|Yes| G[Hold the release]
  F -->|No| H[Apply, then collect handoff evidence]
  H --> I[Retire the old environment after a full operating cycle]
  classDef default fill:#f2f5f8,stroke:#65798e,color:#10243d
  classDef focus fill:#10243d,stroke:#ff7900,stroke-width:2px,color:#ffffff
  classDef result fill:#ffffff,stroke:#b44b00,stroke-width:2px,color:#10243d
  class B,F focus
  class H result
```

## 1. Choose the first workload

Use the same reviewers and evidence standards for each candidate. Each question earns half its points for the first milestone and all of them for the second.

| Question | Points | First milestone | Second milestone |
|---|---|---|---|
| business_value | 20 | A sponsor expects a benefit | A named owner and a measurable target |
| technical_complexity | 20 | Only a few components need changes | The current design has passed an Azure trial |
| dependencies | 20 | Owners and connections are mapped | Partners have tested timing, retries and writes |
| operations | 15 | A runbook is drafted | Operators have rehearsed alerts and escalation |
| security | 15 | Controls are mapped | Owners have verified controls and evidence |
| recovery | 10 | A plan exists | A rehearsal met targets and accounted for new writes |

Record answers as none, first or second, following [the example](../migration/candidates.example.json).

```sh
python3 migration/readiness.py migration/candidates.example.json
```

Security and recovery short of the second milestone hold the move at any score. The score is a planning aid. The workload owner still decides whether to release. conscendo explains the method in [Which Azure workload should you migrate first?](https://conscendoconsulting.com/insights/azure-migration-readiness/)

## 2. Rehearse the cutover and the rollback

Applications that write to the same tables may need to move together. Name the point after which going back requires reconciling new writes. In a test environment, write a record with the new release, read and update it with the old one, and deliver a delayed message twice. See [What a deployment slot can't roll back](https://conscendoconsulting.com/insights/azure-rollback/).

## 3. Review the Terraform plan

A module can build a new environment correctly and still propose a disruptive change to an existing one. Test both paths. Save the plan, review it and apply that same file.

```sh
terraform -chdir=enterprise plan -out=review.tfplan
terraform -chdir=enterprise show -json review.tfplan > review.tfplan.json
python3 migration/plan_gate.py review.tfplan.json
```

| Exit | Meaning |
|---|---|
| 0 | No unapproved destructive change was found. A person still reviews the plan |
| 1 | Listed changes are held |
| 2 | Invalid arguments or an unreadable, errored, incomplete or unsupported plan |

Add `--tags-only` when a release is only meant to change tags. This mode holds creates, destroys, replacements, removals from state and updates to other attributes. Combining `--tags-only` with `--allow` exits with code 2. For a separately reviewed destructive change, run the gate without `--tags-only` and pass `--allow` with the exact resource address. Review the action and the saved plan because the approval matches an address only. An approval that matches nothing is held so it cannot carry over to a later change. A replacement that holds data needs its own migration and recovery plan.

Plan files and their JSON can contain secrets. Keep them private and delete the JSON after review. The repository ignores `*.tfplan` and `*.tfplan.json`. The gate prints addresses and attribute names, never values. It cannot tell whether an update in place will interrupt a service.

### Upgrading an existing state to AzureRM 5

Back up each state first, then run `terraform init` and save a plan against the existing environment. Run the plan gate and hold any replacement. The private DNS zone links changed to `private_dns_zone_id`, and replacing a link interrupts private name resolution. The mock tests cannot show how an existing state upgrades.

### Upgrading the shared spoke module

Both spokes use [one module](../enterprise/modules/spoke), so one change reaches both teams. Plan against each existing environment, run the gate and keep the source revision, plan review and verification result together. Use a `moved` block when a resource address changes so Terraform does not destroy and recreate it. See [Scaling Azure delivery with Terraform](https://conscendoconsulting.com/insights/terraform-azure-automation/).

## 4. Hand over, then retire

Collect the [handoff evidence](acceptance.md) after placement. Keep a tested recovery path through a complete operating cycle. Before retiring the old environment, reconcile transactions across the cutover window and confirm when each scheduled job, reporting feed and partner connection last ran. See [Azure Cloud Migration](https://conscendoconsulting.com/services/cloud-migration/).
