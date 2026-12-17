variable "tenant_id" {
  type = string
  validation {
    condition     = can(regex("^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$", var.tenant_id))
    error_message = "Provide the approved tenant UUID."
  }
}
variable "bootstrap_subscription" {
  type = string
  validation {
    condition     = can(regex("^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$", var.bootstrap_subscription))
    error_message = "Provide the existing billing operator subscription UUID."
  }
}
variable "order" {
  description = "One approved MCA order per environment and state. Null means no order."
  type = object({
    prefix        = string
    environment   = string
    billing_scope = string
    ticket        = string
    confirmation  = string
  })
  default = null
  validation {
    condition = var.order == null ? true : try(
      can(regex("^[a-z][a-z0-9]{2,11}$", var.order.prefix)) &&
      contains(["dev", "test", "prod"], var.order.environment) &&
      can(regex("^/providers/Microsoft[.]Billing/billingAccounts/[A-Za-z0-9:_-]+/billingProfiles/[A-Za-z0-9_-]+/invoiceSections/[A-Za-z0-9_-]+$", var.order.billing_scope)) &&
      can(regex("^CHG[0-9]{6,12}$", var.order.ticket)) &&
    var.order.confirmation == "create-five-${var.order.prefix}-${var.order.environment}", false)
    error_message = "Check prefix, environment, MCA invoice section, change ticket and explicit create-five-<prefix>-<environment> confirmation."
  }
}
locals {
  roles = toset(["management", "identity", "connectivity", "claims", "intake"])
}
resource "azurerm_subscription" "zone" {
  for_each          = var.order == null ? toset([]) : local.roles
  alias             = "${var.order.prefix}-${var.order.environment}-${each.key}"
  subscription_name = "${var.order.prefix}-${var.order.environment}-${each.key}"
  billing_scope_id  = var.order.billing_scope
  workload          = "Production"
  tags              = { environment = var.order.environment, change = var.order.ticket, role = each.key }
  lifecycle { prevent_destroy = true }
}
output "handoff" {
  sensitive = true
  value = var.order == null ? null : {
    tenant_id     = var.tenant_id
    prefix        = var.order.prefix
    environment   = var.order.environment
    subscriptions = { for k, s in azurerm_subscription.zone : k => s.subscription_id }
  }
}
