mock_provider "azurerm" {}
variables {
  subscription_id = "11111111-1111-1111-1111-111111111111"
  team_group_id   = "22222222-2222-2222-2222-222222222222"
  network         = "10.24.8.0/24"
}
run "sandbox" {
  command = plan
  override_resource {
    target          = azurerm_resource_group.app
    values          = { id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-claims-sandbox" }
    override_during = plan
  }
  assert {
    condition     = azurerm_role_assignment.team.scope == azurerm_resource_group.app.id && azurerm_role_assignment.team.role_definition_name == "Reader" && azurerm_role_assignment.team.principal_id == var.team_group_id && azurerm_role_assignment.team.principal_type == "Group"
    error_message = "Workload access must be group-scoped Reader on the new resource group."
  }
  assert {
    condition     = !azurerm_subnet.app.default_outbound_access_enabled && one(azurerm_subnet.app.address_prefixes) == "10.24.8.0/26"
    error_message = "Check subnet allocation and implicit egress."
  }
  assert {
    condition     = strcontains(one(azurerm_resource_group_policy_assignment.no_public_ip.non_compliance_message).content, "public IP")
    error_message = "A blocked request must name the rule."
  }
  assert {
    condition     = azurerm_resource_group_policy_assignment.no_public_ip.enforce && azurerm_resource_group_policy_assignment.no_public_ip.resource_group_id == azurerm_resource_group.app.id && one(jsondecode(azurerm_resource_group_policy_assignment.no_public_ip.parameters).listOfResourceTypesNotAllowed.value) == "Microsoft.Network/publicIPAddresses"
    error_message = "Public IP guardrail missing or scoped incorrectly."
  }
}
