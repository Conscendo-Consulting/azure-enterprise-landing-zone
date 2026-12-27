variable "exemptions" {
  description = "Approved, time-limited policy exemptions on application resource groups or resources."
  type = map(object({
    scope     = string
    policy    = optional(string, "health-baseline")
    controls  = optional(set(string), [])
    approver  = string
    measure   = string
    ticket    = string
    review_by = string
  }))
  default  = {}
  nullable = false
  validation {
    condition = alltrue([for name, e in var.exemptions : try(
      can(regex("^[a-z][a-z0-9-]{1,39}$", name)) &&
      anytrue([for role in ["claims", "intake"] : can(regex("(?i)^/subscriptions/${var.subscriptions[role]}/resourceGroups/[^/]+(/providers/.+)?$", e.scope))]) &&
      # An initiative exemption must name its controls, so the whole baseline is never waived.
      (e.policy == "health-baseline" ? length(e.controls) > 0 && alltrue([for c in e.controls : contains(keys(local.controls), c)]) : e.policy == "public-ip" && length(e.controls) == 0) &&
      trimspace(e.approver) != "" && trimspace(e.measure) != "" &&
      can(regex("^CHG[0-9]{6,12}$", e.ticket)) &&
    can(timeadd(e.review_by, "0h")), false)])
    error_message = "Scope each exemption to an application resource group or resource, name its controls, approver, compensating measure, CHG ticket and RFC3339 review date."
  }
  # Combine waivers at the target and its ancestors, including case variants of the same ID.
  validation {
    condition = try(alltrue([
      for target in var.exemptions : length(setsubtract(keys(local.controls), flatten([
        for waiver in var.exemptions : tolist(waiver.controls)
        if waiver.policy == "health-baseline" && startswith("${lower(target.scope)}/", "${lower(waiver.scope)}/")
      ]))) > 0
    ]), false)
    error_message = "Keep at least one baseline control in scope after combining direct and inherited exemptions."
  }
}
locals {
  assignments = {
    "public-ip"       = azurerm_management_group_policy_assignment.deny_ip.id
    "health-baseline" = azurerm_management_group_policy_assignment.health.id
  }
  group_exemptions    = { for k, e in var.exemptions : k => e if !strcontains(lower(e.scope), "/providers/") }
  resource_exemptions = { for k, e in var.exemptions : k => e if strcontains(lower(e.scope), "/providers/") }
}
resource "azurerm_resource_group_policy_exemption" "approved" {
  provider                        = azurerm.management
  for_each                        = local.group_exemptions
  name                            = each.key
  resource_group_id               = each.value.scope
  policy_assignment_id            = local.assignments[each.value.policy]
  policy_definition_reference_ids = length(each.value.controls) > 0 ? each.value.controls : null
  exemption_category              = "Waiver"
  expires_on                      = each.value.review_by
  description                     = each.value.measure
  metadata                        = jsonencode({ approver = each.value.approver, ticket = each.value.ticket })
  depends_on                      = [azurerm_management_group_subscription_association.placement]
}
resource "azurerm_resource_policy_exemption" "approved" {
  provider                        = azurerm.management
  for_each                        = local.resource_exemptions
  name                            = each.key
  resource_id                     = each.value.scope
  policy_assignment_id            = local.assignments[each.value.policy]
  policy_definition_reference_ids = length(each.value.controls) > 0 ? each.value.controls : null
  exemption_category              = "Waiver"
  expires_on                      = each.value.review_by
  description                     = each.value.measure
  metadata                        = jsonencode({ approver = each.value.approver, ticket = each.value.ticket })
  depends_on                      = [azurerm_management_group_subscription_association.placement]
}
