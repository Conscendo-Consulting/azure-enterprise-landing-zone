resource "azurerm_management_group" "estate" {
  provider                   = azurerm.management
  name                       = local.name
  parent_management_group_id = "/providers/Microsoft.Management/managementGroups/${var.parent_group}"
}
resource "azurerm_management_group" "branch" {
  provider                   = azurerm.management
  for_each                   = toset(["platform", "applications"])
  name                       = "${local.name}-${each.key}"
  parent_management_group_id = azurerm_management_group.estate.id
}
locals {
  public_ip_definition = "/providers/Microsoft.Authorization/policyDefinitions/6c112d4e-5bc7-47ae-a041-ea2d9dccd749"
  public_ip_parameters = jsonencode({ listOfResourceTypesNotAllowed = { value = ["Microsoft.Network/publicIPAddresses"] } })
  public_ip_message    = "Public IP addresses are not allowed here. Remove the public IP address resource, or ask the platform team for an exemption."
}
resource "azurerm_management_group_policy_assignment" "deny_ip" {
  provider             = azurerm.management
  name                 = "deny-public-ip"
  management_group_id  = azurerm_management_group.branch["applications"].id
  policy_definition_id = local.public_ip_definition
  parameters           = local.public_ip_parameters
  enforce              = contains(local.enforced, "public-ip")
  metadata             = jsonencode({ revision = var.revision, rules = { public-ip = local.record.rules["public-ip"] } })
  non_compliance_message {
    content = local.public_ip_message
  }
}
resource "azurerm_management_group_subscription_association" "placement" {
  provider            = azurerm.management
  for_each            = var.move_subscriptions ? tomap(var.subscriptions) : tomap({})
  management_group_id = azurerm_management_group.branch[contains(["claims", "intake"], each.key) ? "applications" : "platform"].id
  subscription_id     = "/subscriptions/${each.value}"
  depends_on          = [azurerm_management_group_policy_assignment.deny_ip, azurerm_management_group_policy_assignment.health]
}
output "placement" {
  value = { for k, id in var.subscriptions : k => { target = azurerm_management_group.branch[contains(["claims", "intake"], k) ? "applications" : "platform"].name, managed = var.move_subscriptions } }
}
