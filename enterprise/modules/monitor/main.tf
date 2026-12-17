variable "subscription" { type = string }
variable "workspace" { type = string }
variable "name" { type = string }
resource "azurerm_monitor_diagnostic_setting" "activity" {
  name                       = "activity-${var.name}"
  target_resource_id         = "/subscriptions/${var.subscription}"
  log_analytics_workspace_id = var.workspace
  dynamic "enabled_log" {
    for_each = toset(["Administrative", "Security", "Policy", "ServiceHealth", "Alert", "Recommendation", "ResourceHealth", "Autoscale"])
    content { category = enabled_log.value }
  }
}
output "target" { value = azurerm_monitor_diagnostic_setting.activity.target_resource_id }
