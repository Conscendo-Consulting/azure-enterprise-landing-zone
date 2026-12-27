mock_provider "azurerm" { alias = "management" }
mock_provider "azurerm" { alias = "identity" }
mock_provider "azurerm" { alias = "connectivity" }
mock_provider "azurerm" { alias = "claims" }
mock_provider "azurerm" { alias = "intake" }
variables {
  prefix       = "care"
  tenant_id    = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
  parent_group = "approved-lab"
  pool         = "10.42.0.0/16"
  subscriptions = {
    management   = "11111111-1111-1111-1111-111111111111"
    connectivity = "22222222-2222-2222-2222-222222222222"
    identity     = "33333333-3333-3333-3333-333333333333"
    claims       = "44444444-4444-4444-4444-444444444444"
    intake       = "55555555-5555-5555-5555-555555555555"
  }
  groups = { claims = "66666666-6666-6666-6666-666666666666", intake = "77777777-7777-7777-7777-777777777777" }
}
run "isolated" {
  command = plan
  assert {
    condition     = length(azurerm_management_group_subscription_association.placement) == 0 && length(azurerm_firewall.hub) == 0 && length(azurerm_public_ip.egress) == 0 && module.claims.route == "None" && module.intake.route == "None"
    error_message = "Default must leave subscriptions in place and discard default egress."
  }
  assert {
    condition     = length(azurerm_private_dns_zone_virtual_network_link.links) == 3 && length(azurerm_virtual_network_peering.outbound) == 2 && local.ranges.claims == "10.42.1.0/24" && local.ranges.intake == "10.42.2.0/24" && module.claims.reader == var.groups.claims && module.intake.reader == var.groups.intake
    error_message = "Check DNS, peerings, allocation and team isolation."
  }
}
run "inspected" {
  command = plan
  variables {
    profile            = "inspected"
    move_subscriptions = true
    environment        = "test"
  }
  assert {
    condition     = length(azurerm_firewall.hub) == 1 && length(azurerm_monitor_diagnostic_setting.firewall) == 1 && length(azurerm_management_group_subscription_association.placement) == 5 && output.placement.claims.target == "care-test-applications" && output.placement.identity.target == "care-test-platform" && azurerm_management_group_policy_assignment.deny_ip.enforce
    error_message = "Check firewall, telemetry and inheritance."
  }
}
run "spoke_inbound_closed" {
  command = plan
  assert {
    condition     = module.claims.inbound == "Deny" && module.intake.inbound == "Deny"
    error_message = "Each spoke must start with inbound network traffic denied."
  }
}
run "reject_pool" {
  command = plan
  variables { pool = "10.1.1.0/16" }
  expect_failures = [var.pool]
}
run "reject_environment" {
  command = plan
  variables { environment = "stage" }
  expect_failures = [var.environment]
}
run "reject_profile" {
  command = plan
  variables { profile = "open" }
  expect_failures = [var.profile]
}
run "reject_prefix" {
  command = plan
  variables { prefix = "Ab" }
  expect_failures = [var.prefix]
}
run "reject_tenant_id" {
  command = plan
  variables { tenant_id = "invalid" }
  expect_failures = [var.tenant_id]
}
run "reject_parent_group" {
  command = plan
  variables { parent_group = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa" }
  expect_failures = [var.parent_group]
}
run "reject_groups" {
  command = plan
  variables { groups = { claims = "66666666-6666-6666-6666-666666666666", intake = "66666666-6666-6666-6666-666666666666" } }
  expect_failures = [var.groups]
}
run "reject_subscriptions" {
  command = plan
  variables { subscriptions = { for k in ["claims", "intake", "identity", "management", "connectivity"] : k => "11111111-1111-1111-1111-111111111111" } }
  expect_failures = [var.subscriptions]
}
run "subscription_telemetry" {
  command = plan
  assert {
    condition = alltrue([for key, target in {
      management   = module.logs_management.target
      identity     = module.logs_identity.target
      connectivity = module.logs_connectivity.target
      claims       = module.logs_claims.target
      intake       = module.logs_intake.target
    } : target == "/subscriptions/${var.subscriptions[key]}"])
    error_message = "Activity logs must cover every subscription exactly once."
  }
  assert {
    condition     = azurerm_role_assignment.inventory.role_definition_name == "Monitoring Reader" && azurerm_role_assignment.inventory.principal_type == "ServicePrincipal"
    error_message = "The monitoring identity must retain its read role."
  }
}
run "inspection_without_moves" {
  command = plan
  variables { profile = "inspected" }
  override_resource {
    target          = azurerm_firewall.hub[0]
    override_during = plan
    values          = { id = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-care-dev-hub/providers/Microsoft.Network/azureFirewalls/fw-care-dev", ip_configuration = { private_ip_address = "10.42.0.4" } }
  }
  assert {
    condition     = module.claims.appliance == "10.42.0.4" && module.intake.appliance == "10.42.0.4" && module.claims.route == "VirtualAppliance" && module.intake.route == "VirtualAppliance" && length(azurerm_management_group_subscription_association.placement) == 0
    error_message = "Firewall routing must be independent of subscription moves."
  }
}
run "baseline_controls" {
  command = plan
  assert {
    condition     = length(azurerm_pim_eligible_role_assignment.network) == 0 && length(azurerm_security_center_subscription_pricing.intake) == 0 && length(azurerm_security_center_subscription_pricing.claims) == 0
    error_message = "No paid plan or privileged eligibility by default."
  }
  assert {
    condition     = azurerm_management_group_policy_assignment.health.enforce && length(azurerm_policy_definition.control) == 3 && alltrue([for key in ["vault", "storage"] : jsondecode(azurerm_policy_definition.control[key].policy_rule).then.effect == "deny"])
    error_message = "Keep storage, vault and diagnostic coverage."
  }
}
run "approved_controls" {
  command = plan
  variables {
    enable_defender_cspm = true
    network_eligibility  = { principal_id = "88888888-8888-8888-8888-888888888888", ticket = "CHG123456", start = "2030-01-01T00:00:00Z" }
  }
  assert {
    condition     = azurerm_security_center_subscription_pricing.claims[0].tier == "Standard" && azurerm_security_center_subscription_pricing.intake[0].resource_type == "CloudPosture" && one(one(azurerm_pim_eligible_role_assignment.network[0].schedule).expiration).duration_hours == 8
    error_message = "Check CSPM and eligibility expiry."
  }
}
run "reject_reader_elevation" {
  command = plan
  variables { network_eligibility = { principal_id = "66666666-6666-6666-6666-666666666666", ticket = "CHG123456", start = "2030-01-01T00:00:00Z" } }
  expect_failures = [var.network_eligibility]
}
run "reject_no_ticket" {
  command = plan
  variables { network_eligibility = { principal_id = "88888888-8888-8888-8888-888888888888", ticket = "", start = "2030-01-01T00:00:00Z" } }
  expect_failures = [var.network_eligibility]
}
run "vault_export" {
  command = plan
  variables {
    vaults = { claims = ["/subscriptions/44444444-4444-4444-4444-444444444444/resourceGroups/rg-test/providers/Microsoft.KeyVault/vaults/kv-care-test"], intake = [] }
  }
  assert {
    condition     = one(one(values(azurerm_monitor_diagnostic_setting.claims_vault)).enabled_log).category == "AuditEvent" && length(azurerm_monitor_diagnostic_setting.intake_vault) == 0
    error_message = "Export the enrolled vault audit stream only."
  }
}
run "reject_misplaced_vault" {
  command = plan
  variables {
    vaults = { claims = [], intake = ["/subscriptions/44444444-4444-4444-4444-444444444444/resourceGroups/rg-test/providers/Microsoft.KeyVault/vaults/kv-care-test"] }
  }
  expect_failures = [var.vaults]
}
run "reject_invalid_schedule" {
  command = plan
  variables { network_eligibility = { principal_id = "88888888-8888-8888-8888-888888888888", ticket = "CHG123456", start = "yesterday" } }
  expect_failures = [var.network_eligibility]
}
