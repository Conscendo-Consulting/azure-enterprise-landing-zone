mock_provider "azurerm" {
  alias = "management"
  mock_resource "azurerm_management_group_policy_assignment" {
    override_during = plan
    defaults        = { id = "/providers/Microsoft.Management/managementGroups/care-dev-applications/providers/Microsoft.Authorization/policyAssignments/mock" }
  }
}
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
    condition     = length(azurerm_firewall.hub) == 1 && length(azurerm_monitor_diagnostic_setting.firewall) == 1 && length(azurerm_management_group_subscription_association.placement) == 5 && output.placement.claims.target == "care-test-applications" && output.placement.identity.target == "care-test-platform"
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
    condition     = length(azurerm_policy_definition.control) == 4 && alltrue([for key in ["vault", "storage", "anonymous-blob"] : jsondecode(azurerm_policy_definition.control[key].policy_rule).then.effect == "[parameters('effect')]"])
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
run "report_only_by_default" {
  command = plan
  assert {
    condition     = !azurerm_management_group_policy_assignment.deny_ip.enforce && alltrue([for p in values(jsondecode(azurerm_management_group_policy_assignment.health.parameters)) : p.value == "Audit"])
    error_message = "New policy must report findings before it blocks anything."
  }
  assert {
    condition     = length(azurerm_subscription_policy_assignment.health_test) == 0 && length(azurerm_management_group.rule_test) == 0
    error_message = "The test stage is opt in."
  }
}
run "enforcement_opt_in" {
  command = plan
  variables {
    enforce_policies = true
    revision         = "0123456789abcdef0123456789abcdef01234567"
  }
  assert {
    condition     = azurerm_management_group_policy_assignment.deny_ip.enforce && alltrue([for p in values(jsondecode(azurerm_management_group_policy_assignment.health.parameters)) : p.value == "Deny"])
    error_message = "The single switch must still enforce every rule."
  }
  assert {
    condition     = toset([for m in azurerm_management_group_policy_assignment.health.non_compliance_message : m.policy_definition_reference_id]) == toset(["storage", "anonymous-blob", "vault", "diagnostics"])
    error_message = "Every baseline control needs its own block message."
  }
  assert {
    condition     = strcontains(one(azurerm_management_group_policy_assignment.deny_ip.non_compliance_message).content, "public IP")
    error_message = "The public IP block must name the rule."
  }
}
run "enforce_one_rule" {
  command = plan
  variables {
    enforced_controls = ["anonymous-blob"]
    revision          = "0123456789abcdef0123456789abcdef01234567"
  }
  assert {
    condition     = { for k, p in jsondecode(azurerm_management_group_policy_assignment.health.parameters) : k => p.value } == { "effect-anonymous-blob" = "Deny", "effect-storage" = "Audit", "effect-vault" = "Audit" } && !azurerm_management_group_policy_assignment.deny_ip.enforce
    error_message = "Enforcing one rule must leave the others reporting."
  }
}
run "test_before_applications" {
  command = plan
  variables {
    move_subscriptions = true
    rule_test          = { subscription_id = "99999999-9999-9999-9999-999999999999", controls = ["storage"] }
    revision           = "0123456789012345678901234567890123456789"
  }
  assert {
    condition     = jsondecode(azurerm_subscription_policy_assignment.health_test[0].parameters)["effect-storage"].value == "Deny" && jsondecode(azurerm_management_group_policy_assignment.health.parameters)["effect-storage"].value == "Audit" && !azurerm_subscription_policy_assignment.deny_ip_test[0].enforce
    error_message = "A rule on test must block there and keep reporting for applications."
  }
  assert {
    condition     = output.policy_record.rules["public-ip"] == sha256(jsonencode({ definition = local.public_ip_definition, parameters = jsondecode(local.public_ip_parameters) }))
    error_message = "The public IP digest must cover the assigned definition and its parameters."
  }
  assert {
    condition     = output.policy_record.revision == "0123456789012345678901234567890123456789" && output.policy_record.test.blocks == tolist(["storage"]) && length(output.policy_record.applications) == 0
    error_message = "Record which revision blocks where."
  }
  assert {
    condition     = length(azurerm_management_group_subscription_association.placement) == 5 && length(azurerm_management_group_subscription_association.rule_test) == 1
    error_message = "The test subscription is placed apart from the five."
  }
}
run "reject_unknown_control" {
  command = plan
  variables {
    enforced_controls = ["diagnostics"]
    revision          = "0123456789abcdef0123456789abcdef01234567"
  }
  expect_failures = [var.enforced_controls]
}
run "reject_test_on_application_subscription" {
  command = plan
  variables {
    rule_test = { subscription_id = "44444444-4444-4444-4444-444444444444", controls = ["vault"] }
    revision  = "0123456789abcdef0123456789abcdef01234567"
  }
  expect_failures = [var.rule_test]
}
run "reject_unrecorded_enforcement" {
  command = plan
  variables { enforced_controls = ["storage"] }
  expect_failures = [var.revision]
}
run "reject_unrecorded_full_enforcement" {
  command = plan
  variables { enforce_policies = true }
  expect_failures = [var.revision]
}
run "reject_short_revision" {
  command = plan
  variables { revision = "abc123" }
  expect_failures = [var.revision]
}
run "storage_network_access" {
  command = plan
  assert {
    condition     = strcontains(azurerm_policy_definition.control["storage"].policy_rule, "Microsoft.Storage/storageAccounts/publicNetworkAccess")
    error_message = "Storage accounts must not keep public network access."
  }
}
run "recovery_region" {
  command = plan
  variables { location = "centralus" }
  assert {
    condition     = azurerm_resource_group.hub.location == "centralus" && azurerm_log_analytics_workspace.central.location == "centralus"
    error_message = "A rehearsal must be able to build the platform in another region."
  }
}
run "reject_location" {
  command = plan
  variables { location = "East US 2" }
  expect_failures = [var.location]
}
run "scoped_exemptions" {
  command = plan
  variables {
    exemptions = {
      archive = {
        scope     = "/subscriptions/44444444-4444-4444-4444-444444444444/resourceGroups/rg-archive"
        controls  = ["storage"]
        approver  = "Security owner"
        measure   = "Private IP rules reviewed weekly"
        ticket    = "CHG123456"
        review_by = "2030-01-01T00:00:00Z"
      }
      appliance = {
        scope     = "/subscriptions/55555555-5555-5555-5555-555555555555/resourceGroups/rg-edge/providers/Microsoft.Network/publicIPAddresses/pip-edge"
        policy    = "public-ip"
        approver  = "Network owner"
        measure   = "Address restricted by upstream filtering"
        ticket    = "CHG123457"
        review_by = "2030-01-01T00:00:00Z"
      }
    }
  }
  assert {
    condition     = azurerm_resource_group_policy_exemption.approved["archive"].expires_on == "2030-01-01T00:00:00Z" && jsondecode(azurerm_resource_group_policy_exemption.approved["archive"].metadata).approver == "Security owner" && one(azurerm_resource_group_policy_exemption.approved["archive"].policy_definition_reference_ids) == "storage"
    error_message = "Record the approver, expiry and exempted control."
  }
  assert {
    condition     = length(azurerm_resource_policy_exemption.approved) == 1 && length(azurerm_resource_group_policy_exemption.approved) == 1
    error_message = "Apply each exemption at its stated scope."
  }
}
run "reject_whole_initiative" {
  command = plan
  variables {
    exemptions = { all = { scope = "/subscriptions/44444444-4444-4444-4444-444444444444/resourceGroups/rg-archive", approver = "Security owner", measure = "None", ticket = "CHG123456", review_by = "2030-01-01T00:00:00Z" } }
  }
  expect_failures = [var.exemptions]
}
run "reject_subscription_wide_exemption" {
  command = plan
  variables {
    exemptions = { all = { scope = "/subscriptions/44444444-4444-4444-4444-444444444444", controls = ["storage"], approver = "Security owner", measure = "Review", ticket = "CHG123456", review_by = "2030-01-01T00:00:00Z" } }
  }
  expect_failures = [var.exemptions]
}
run "reject_exemption_without_review_date" {
  command = plan
  variables {
    exemptions = { all = { scope = "/subscriptions/44444444-4444-4444-4444-444444444444/resourceGroups/rg-archive", controls = ["storage"], approver = "Security owner", measure = "Review", ticket = "CHG123456", review_by = "later" } }
  }
  expect_failures = [var.exemptions]
}

run "reject_all_named_controls" {
  command = plan
  variables {
    exemptions = { all = { scope = "/subscriptions/44444444-4444-4444-4444-444444444444/resourceGroups/rg-archive", controls = ["storage", "anonymous-blob", "vault", "diagnostics"], approver = "Security owner", measure = "Review", ticket = "CHG123456", review_by = "2030-01-01T00:00:00Z" } }
  }
  expect_failures = [var.exemptions]
}
run "reject_split_waivers" {
  command = plan
  variables {
    exemptions = {
      first  = { scope = "/subscriptions/44444444-4444-4444-4444-444444444444/resourceGroups/rg-archive", controls = ["storage", "vault", "anonymous-blob"], approver = "Security owner", measure = "Review", ticket = "CHG123456", review_by = "2030-01-01T00:00:00Z" }
      second = { scope = "/subscriptions/44444444-4444-4444-4444-444444444444/resourceGroups/RG-Archive", controls = ["diagnostics"], approver = "Security owner", measure = "Review", ticket = "CHG123456", review_by = "2030-01-01T00:00:00Z" }
    }
  }
  expect_failures = [var.exemptions]
}
run "reject_inherited_full_waiver" {
  command = plan
  variables {
    exemptions = {
      parent = { scope = "/subscriptions/44444444-4444-4444-4444-444444444444/resourceGroups/rg-archive", controls = ["storage", "vault", "anonymous-blob"], approver = "Security owner", measure = "Review", ticket = "CHG123456", review_by = "2030-01-01T00:00:00Z" }
      child  = { scope = "/subscriptions/44444444-4444-4444-4444-444444444444/resourceGroups/rg-archive/providers/Microsoft.KeyVault/vaults/archive-vault", controls = ["diagnostics"], approver = "Security owner", measure = "Review", ticket = "CHG123456", review_by = "2030-01-01T00:00:00Z" }
    }
  }
  expect_failures = [var.exemptions]
}
run "allow_partial_waivers_after_placement" {
  command = plan
  variables {
    move_subscriptions = true
    exemptions = {
      first  = { scope = "/subscriptions/44444444-4444-4444-4444-444444444444/resourceGroups/rg-archive", controls = ["storage", "vault"], approver = "Security owner", measure = "Review", ticket = "CHG123456", review_by = "2030-01-01T00:00:00Z" }
      second = { scope = "/subscriptions/44444444-4444-4444-4444-444444444444/resourceGroups/rg-archive-other", controls = ["diagnostics"], approver = "Security owner", measure = "Review", ticket = "CHG123456", review_by = "2030-01-01T00:00:00Z" }
    }
  }
  assert {
    condition     = length(azurerm_management_group_subscription_association.placement) == 5 && length(azurerm_resource_group_policy_exemption.approved) == 2
    error_message = "Keep separate resource groups independent when managing placement."
  }
}
