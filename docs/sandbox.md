# Can the claims team inspect its sandbox without changing it?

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

## Try a request without Azure

Use Terraform 1.12.2. Run these commands from the repository root.

```sh
terraform -chdir=infra/request test
terraform -chdir=infra fmt -check -recursive
```

The fixture requests 10.24.8.0/24. The application receives 10.24.8.0/26 and three /26 blocks remain available. Change the request to 10.24.8.3/24 to see validation reject a host address. The tests also cover a wrong prefix, an out-of-pool range, malformed input, naming and identity syntax.

## Check the Azure plan with a mock provider

```sh
terraform -chdir=infra init -backend=false -lockfile=readonly
terraform -chdir=infra validate
terraform -chdir=infra test
```

These checks require the AzureRM plugin. The mock checks role scope, policy targeting and subnet settings. Only the [sandbox acceptance procedure](operations.md) can establish effective permissions and denial in a tenant.

## Sandbox design boundary

The platform owner supplies the subscription, management group placement, IP allocation, identity lifecycle and monitoring. This example leaves those shared services unchanged. A resource group is a narrow delegation scope within that subscription. Separate subscriptions remain appropriate for independent policy, billing and lifecycle requirements.

See [Microsoft's subscription vending guidance](https://learn.microsoft.com/azure/architecture/landing-zones/subscription-vending) and the [policy definition](https://github.com/Azure/azure-policy/blob/master/built-in-policies/policyDefinitions/General/InvalidResourceTypes_Deny.json). See [license scope](../NOTICE.md) before reusing brand assets.

[Back to the overview](../README.md)
