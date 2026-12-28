variable "enable_defender_cspm" {
  description = "Opt in to billable Defender CSPM for both application subscriptions."
  type        = bool
  default     = false
  nullable    = false
}
variable "network_eligibility" {
  description = "Optional time-limited network operator eligibility, separate from Reader groups."
  type        = object({ principal_id = string, ticket = string, start = string })
  default     = null
  validation {
    condition = var.network_eligibility == null ? true : try(
      can(regex("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", var.network_eligibility.principal_id)) &&
      !contains(values(var.groups), var.network_eligibility.principal_id) &&
      can(regex("^CHG[0-9]{6,12}$", var.network_eligibility.ticket)) &&
    can(timeadd(var.network_eligibility.start, "24h")), false)
    error_message = "Supply a separate operator UUID, CHG ticket with 6-12 digits and RFC3339 start."
  }
}
resource "azurerm_pim_eligible_role_assignment" "network" {
  provider           = azurerm.connectivity
  count              = var.network_eligibility == null ? 0 : 1
  scope              = azurerm_resource_group.hub.id
  role_definition_id = "/subscriptions/${var.subscriptions.connectivity}/providers/Microsoft.Authorization/roleDefinitions/4d97b98b-1d4f-4787-a291-c67834d212e7"
  principal_id       = var.network_eligibility.principal_id
  justification      = "Approved hub maintenance"
  schedule {
    start_date_time = var.network_eligibility.start
    expiration { duration_hours = 8 }
  }
  ticket {
    system = "Change management"
    number = var.network_eligibility.ticket
  }
}
resource "azurerm_security_center_subscription_pricing" "claims" {
  provider      = azurerm.claims
  count         = var.enable_defender_cspm ? 1 : 0
  tier          = "Standard"
  resource_type = "CloudPosture"
}
resource "azurerm_security_center_subscription_pricing" "intake" {
  provider      = azurerm.intake
  count         = var.enable_defender_cspm ? 1 : 0
  tier          = "Standard"
  resource_type = "CloudPosture"
}

locals {
  controls = {
    storage = {
      title   = "Require HTTPS, TLS 1.2 and disabled storage public network access"
      message = "Storage accounts need HTTPS-only traffic set to true, minimum TLS version TLS1_2 and public network access Disabled."
      rule = jsonencode({
        if = { allOf = [
          { field = "type", equals = "Microsoft.Storage/storageAccounts" },
          { anyOf = [
            { field = "Microsoft.Storage/storageAccounts/supportsHttpsTrafficOnly", notEquals = true },
            { field = "Microsoft.Storage/storageAccounts/minimumTlsVersion", notEquals = "TLS1_2" },
            { field = "Microsoft.Storage/storageAccounts/publicNetworkAccess", notEquals = "Disabled" }
          ] }
        ] }
        then = { effect = "[parameters('effect')]" }
      })
    }
    # Separate from network access, so each can be tested, enforced and exempted alone.
    "anonymous-blob" = {
      title   = "Require disabled anonymous blob access"
      message = "Storage accounts need blob public access set to false."
      rule = jsonencode({
        if = { allOf = [
          { field = "type", equals = "Microsoft.Storage/storageAccounts" },
          { field = "Microsoft.Storage/storageAccounts/allowBlobPublicAccess", notEquals = false }
        ] }
        then = { effect = "[parameters('effect')]" }
      })
    }
    vault = {
      title   = "Require disabled Key Vault public network access and purge protection"
      message = "Key Vaults need public network access Disabled and purge protection enabled."
      rule = jsonencode({
        if = { allOf = [
          { field = "type", equals = "Microsoft.KeyVault/vaults" },
          { anyOf = [
            { field = "Microsoft.KeyVault/vaults/publicNetworkAccess", notEquals = "Disabled" },
            { field = "Microsoft.KeyVault/vaults/enablePurgeProtection", notEquals = true }
          ] }
        ] }
        then = { effect = "[parameters('effect')]" }
      })
    }
    diagnostics = {
      title   = "Audit Key Vault audit events against the central workspace"
      message = "Key Vaults need a diagnostic setting that sends AuditEvent logs to the central workspace."
      rule = jsonencode({
        if = { field = "type", equals = "Microsoft.KeyVault/vaults" }
        then = { effect = "auditIfNotExists", details = {
          type = "Microsoft.Insights/diagnosticSettings"
          existenceCondition = { allOf = [
            { field = "Microsoft.Insights/diagnosticSettings/workspaceId", equals = azurerm_log_analytics_workspace.central.id },
            { count = { field = "Microsoft.Insights/diagnosticSettings/logs[*]", where = { allOf = [
              { field = "Microsoft.Insights/diagnosticSettings/logs[*].enabled", equals = true },
              { anyOf = [
                { field = "Microsoft.Insights/diagnosticSettings/logs[*].category", equals = "AuditEvent" },
                { field = "Microsoft.Insights/diagnosticSettings/logs[*].categoryGroup", in = ["audit", "allLogs"] }
              ] }
            ] } }, greater = 0 }
          ] }
        } }
      })
    }
  }
}
# Rules that can block. The diagnostics rule only ever audits.
locals {
  blocking = toset(["storage", "anonymous-blob", "vault"])
  enforced = var.enforce_policies ? setunion(local.blocking, ["public-ip"]) : var.enforced_controls
  effects  = { for k in local.blocking : "effect-${k}" => { value = contains(local.enforced, k) ? "Deny" : "Audit" } }
  # What was applied, so a result can be traced to the reviewed source.
  record = {
    revision = var.revision
    rules = merge({ for k, c in local.controls : k => sha256(c.rule) }, {
      public-ip = sha256(jsonencode({ definition = local.public_ip_definition, parameters = jsondecode(local.public_ip_parameters) }))
    })
  }
}
resource "azurerm_policy_definition" "control" {
  provider            = azurerm.management
  for_each            = local.controls
  name                = "${local.name}-${each.key}"
  display_name        = each.value.title
  management_group_id = azurerm_management_group.estate.id
  policy_type         = "Custom"
  mode                = "All"
  policy_rule         = each.value.rule
  parameters = contains(local.blocking, each.key) ? jsonencode({
    effect = { type = "String", allowedValues = ["Audit", "Deny"], defaultValue = "Audit" }
  }) : null
}
resource "azurerm_management_group_policy_set_definition" "health" {
  provider            = azurerm.management
  name                = "${local.name}-health"
  display_name        = "Healthcare data services baseline"
  policy_type         = "Custom"
  management_group_id = azurerm_management_group.estate.id
  parameters = jsonencode({ for k in local.blocking : "effect-${k}" => {
    type = "String", allowedValues = ["Audit", "Deny"], defaultValue = "Audit"
  } })
  dynamic "policy_definition_reference" {
    for_each = azurerm_policy_definition.control
    content {
      policy_definition_id = policy_definition_reference.value.id
      reference_id         = policy_definition_reference.key
      parameter_values = contains(local.blocking, policy_definition_reference.key) ? jsonencode({
        effect = { value = "[parameters('effect-${policy_definition_reference.key}')]" }
      }) : null
    }
  }
}
# Each rule's effect decides whether it blocks, so the assignment itself stays on.
resource "azurerm_management_group_policy_assignment" "health" {
  provider             = azurerm.management
  name                 = "health-baseline"
  management_group_id  = azurerm_management_group.branch["applications"].id
  policy_definition_id = azurerm_management_group_policy_set_definition.health.id
  enforce              = true
  parameters           = jsonencode(local.effects)
  metadata             = jsonencode(local.record)
  # A blocked engineer reads the rule and the accepted values, not just "denied".
  dynamic "non_compliance_message" {
    for_each = local.controls
    content {
      policy_definition_reference_id = non_compliance_message.key
      content                        = non_compliance_message.value.message
    }
  }
}
variable "vaults" {
  description = "Existing application vault IDs whose audit exports this state owns."
  type        = object({ claims = set(string), intake = set(string) })
  default     = { claims = [], intake = [] }
  nullable    = false
  validation {
    condition = try(alltrue(flatten([for role, ids in var.vaults : [for id in ids :
      can(regex("(?i)^/subscriptions/${var.subscriptions[role]}/resourceGroups/[^/]+/providers/Microsoft[.]KeyVault/vaults/[a-z][a-z0-9-]{1,22}[a-z0-9]$", id))
    ]])) && alltrue([for ids in values(var.vaults) : length(distinct([for id in ids : lower(id)])) == length(ids)]), false)
    error_message = "Enroll unique Key Vault IDs in the matching workload subscription."
  }
}
resource "azurerm_monitor_diagnostic_setting" "claims_vault" {
  provider                   = azurerm.claims
  for_each                   = var.vaults.claims
  name                       = "central-audit"
  target_resource_id         = each.key
  log_analytics_workspace_id = azurerm_log_analytics_workspace.central.id
  enabled_log { category = "AuditEvent" }
}
resource "azurerm_monitor_diagnostic_setting" "intake_vault" {
  provider                   = azurerm.intake
  for_each                   = var.vaults.intake
  name                       = "central-audit"
  target_resource_id         = each.key
  log_analytics_workspace_id = azurerm_log_analytics_workspace.central.id
  enabled_log { category = "AuditEvent" }
}
