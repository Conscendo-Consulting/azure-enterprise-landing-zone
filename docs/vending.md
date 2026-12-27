# Subscription vending

Use the enterprise root directly when five dedicated subscriptions already exist. The optional vending root creates five new subscriptions in a single Microsoft Customer Agreement invoice section. It does not import existing aliases, move subscriptions or grant application access.

```mermaid
flowchart TD
  accTitle: Subscription provisioning and handoff
  accDescr: Verify existing subscriptions or order five new ones before transferring the approved inventory.
  A[Review the five roles] --> B{Existing subscriptions?}
  B -->|Yes| C[Verify ownership and inventory]
  B -->|No| D[Approve MCA order and billing scope]
  D --> E[Review five new aliases]
  E --> F[Billing operator provisions subscriptions]
  F --> C
  C --> G[Transfer IDs to enterprise state inputs]
  G --> H[Review governance and placement]
  H --> I[Collect evidence before team handoff]
  classDef default fill:#f2f5f8,stroke:#65798e,color:#10243d
  classDef focus fill:#10243d,stroke:#ff7900,stroke-width:2px,color:#ffffff
  classDef result fill:#ffffff,stroke:#b44b00,stroke-width:2px,color:#10243d
  class B focus
  class I result
```

## Billing decision

Use one protected backend per tenant and environment. Set up locking and backup before the first live operation. Keep the billing principal separate from network operators. Validate authorization for both the invoice section and subscription aliases. Never supply live billing credentials to GitHub tests.

1. Confirm the billing owner, ticket, intended tenant, invoice section, alias uniqueness, subscription quota and spending approval. All five subscriptions use the Production billing offer, including environments named dev or test. No Dev/Test discount is assumed.
2. Set tenant_id and bootstrap_subscription privately. With order omitted the initial plan is empty. Compare the [synthetic order](../vending/tests/orders.tftest.hcl) to the approved change. Set prefix, environment, ticket, billing_scope and confirmation only in the private input store. The confirmation string prevents accidental input. A ticket string cannot authenticate an approval.
3. Require a separate billing reviewer to verify a saved plan with exactly five additions, zero replacements and zero removals. Only the billing operator may execute that reviewed plan. CI cannot execute it.
4. On partial completion, inspect state and reconcile every existing alias before retrying. Keep the original state and order. Creating a second state risks duplicate subscriptions. After creation verify tenant, status and ownership using the billing inventory.
5. In a protected shell, export the sensitive output to a restricted directory outside the checkout. The output contains tenant_id, prefix, environment and a subscriptions object keyed by management, identity, connectivity, claims and intake.

```sh
umask 077
terraform -chdir=vending output -json handoff > "$PRIVATE_DIR/estate.tfvars.json"
```

Verify PRIVATE_DIR is an existing access-controlled absolute path before export. Use this file with the enterprise root alongside approved pool, parent_group and groups values. Register providers, delegate narrow access and review hierarchy placement separately. Remove temporary exports when done.

## Retiring an environment

Keep billing state outside the application teardown. The configuration uses prevent_destroy and provider cancellation protection. Removing configuration can defeat lifecycle safeguards. Never use destruction as a rollback for an order. For retirement, inventory resources, move retained workloads, preserve required logs and obtain separate billing approval for each cancellation. Reconcile the billing inventory and Terraform state after retirement.

[Azure subscription creation](https://learn.microsoft.com/azure/cost-management-billing/manage/create-subscription) · [AzureRM subscription lifecycle](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/resources/subscription)
