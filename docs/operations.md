# Sandbox acceptance and removal

Use an empty, dedicated sandbox with synthetic identities and no claims data. The platform owner must approve the subscription and tenant, confirm the group object ID, check inherited assignments and reserve a free /24 in 10.0.0.0/8. Syntax checks cannot establish ownership or detect overlap.

## Before applying

1. Verify the signed-in tenant and subscription with `az account show`. Confirm Microsoft.Network is registered. The provider does not register providers automatically.
2. Use an approved platform identity able to create and remove the resource group, networking, policy assignment and role assignment. Use a separate test account in the claims group without inherited write rights.
3. Run the checks in the README. Use a protected isolated working directory for local state, or configure a locked backend for shared work. Keep plans and state private.
4. In infra, set TF_VAR_subscription_id, TF_VAR_team_group_id and TF_VAR_network to approved values. The default workload is claims. Run `terraform plan -out=review.tfplan`. Expect five additions and no changes or removals. Stop on an unexpected scope, name collision or inherited policy conflict.
5. Apply the reviewed plan with `terraform apply review.tfplan`. Inspect `terraform output handoff`. Assignment creation can precede enforcement. Wait for propagation before acceptance.

## Evidence to collect

| Actor | Probe | Required result |
| --- | --- | --- |
| Claims test account | Read the virtual network and subnet | The approved prefix and first /26 are visible. Default outbound access is false. |
| Claims test account | Attempt to add a temporary tag to the sandbox network | AuthorizationFailed. If successful, remove the tag and investigate inherited rights. |
| Platform identity with network write access | Attempt to create an unassociated Standard public IP in this group | RequestDisallowedByPolicy naming the new assignment. A generic permission failure proves nothing about policy. |
| Platform identity | Run terraform plan -detailed-exitcode again | Exit 0 with no drift. |

If a public IP is created, delete it immediately to limit charges. Record the failed check and withhold handoff. Check propagation and scope before repeating. Record redacted outcomes, timestamps and correlation IDs privately.

## Removal

Check the group for resources created outside Terraform. Stop if anything is shared or unaccounted for. Review `terraform plan -destroy -out=remove.tfplan` against state and apply only the reviewed removal plan with `terraform apply remove.tfplan`. Verify the group and its assignments are gone before releasing the address allocation. For partial failure, retain state, reconcile actual resources and re-plan from the same directory.
