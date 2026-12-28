# Try a rule on one subscription, where it blocks, before the applications group enforces it.
# The subscription sits beside the applications group, so it inherits nothing from it.
resource "azurerm_management_group" "rule_test" {
  provider                   = azurerm.management
  count                      = var.rule_test == null ? 0 : 1
  name                       = "${local.name}-rule-test"
  parent_management_group_id = azurerm_management_group.estate.id
}
resource "azurerm_management_group_subscription_association" "rule_test" {
  provider            = azurerm.management
  count               = var.rule_test != null && var.move_subscriptions ? 1 : 0
  management_group_id = azurerm_management_group.rule_test[0].id
  subscription_id     = "/subscriptions/${var.rule_test.subscription_id}"
}
resource "azurerm_subscription_policy_assignment" "health_test" {
  provider             = azurerm.management
  count                = var.rule_test == null ? 0 : 1
  name                 = "health-rule-test"
  subscription_id      = "/subscriptions/${var.rule_test.subscription_id}"
  policy_definition_id = azurerm_management_group_policy_set_definition.health.id
  parameters = jsonencode({ for k in local.blocking : "effect-${k}" => {
    value = contains(var.rule_test.controls, k) ? "Deny" : "Audit"
  } })
  metadata = jsonencode(local.record)
  dynamic "non_compliance_message" {
    for_each = local.controls
    content {
      policy_definition_reference_id = non_compliance_message.key
      content                        = non_compliance_message.value.message
    }
  }
  depends_on = [azurerm_management_group_subscription_association.rule_test]
}
resource "azurerm_subscription_policy_assignment" "deny_ip_test" {
  provider             = azurerm.management
  count                = var.rule_test == null ? 0 : 1
  name                 = "deny-public-ip-rule-test"
  subscription_id      = "/subscriptions/${var.rule_test.subscription_id}"
  policy_definition_id = local.public_ip_definition
  parameters           = local.public_ip_parameters
  enforce              = contains(var.rule_test.controls, "public-ip")
  metadata             = jsonencode({ revision = var.revision, rules = { public-ip = local.record.rules["public-ip"] } })
  non_compliance_message {
    content = local.public_ip_message
  }
  depends_on = [azurerm_management_group_subscription_association.rule_test]
}
output "policy_record" {
  description = "Source revision, rule digests and where each rule blocks. Keep it with the test results."
  value = merge(local.record, {
    applications = sort(local.enforced)
    test = var.rule_test == null ? null : {
      subscription_id = var.rule_test.subscription_id
      blocks          = sort(var.rule_test.controls)
    }
  })
}
