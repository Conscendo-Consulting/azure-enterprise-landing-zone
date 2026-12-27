# Application spoke module

One application team's network in its own subscription. The platform team owns the module and its state.

| The module fixes | Each spoke supplies |
|---|---|
| A /26 application subnet with default outbound access disabled | name, location and tags |
| A route table that drops traffic or sends it to the firewall | network, a /24 from the reserved pool |
| A network security group that denies inbound from the virtual network | hub_id for peering |
| Reader for one group at resource group scope | group_id, inspected and firewall_ip |

Pass a subscription-specific provider as `azurerm`. Outputs expose the values the root tests assert.

Before changing the module, plan against every existing spoke and run the [plan gate](../../../docs/migration.md#3-review-the-terraform-plan).
