variable "subscription_id" { type = string }
variable "team_group_id" { type = string }
variable "network" { type = string }
variable "workload" {
  type    = string
  default = "claims"
}

module "request" {
  source          = "./request"
  subscription_id = var.subscription_id
  team_group_id   = var.team_group_id
  network         = var.network
  workload        = var.workload
}
variable "location" {
  type    = string
  default = "eastus2"
  validation {
    condition     = can(regex("^[a-z]+[a-z0-9]*$", var.location))
    error_message = "Use the short region name, such as eastus2 or centralus."
  }
}
locals {
  zone = module.request.baseline
}

resource "azurerm_resource_group" "app" {
  name     = "rg-${local.zone.name}"
  location = var.location
  tags     = local.zone.tags
}

resource "azurerm_resource_group_policy_assignment" "no_public_ip" {
  name              = "deny-public-ip"
  resource_group_id = azurerm_resource_group.app.id
  # Azure built-in: Not allowed resource types
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/6c112d4e-5bc7-47ae-a041-ea2d9dccd749"
  parameters = jsonencode({
    listOfResourceTypesNotAllowed = { value = ["Microsoft.Network/publicIPAddresses"] }
  })
  enforce = true
  non_compliance_message {
    content = "Public IP addresses are not allowed here. Remove the public IP address resource, or ask the platform team for an exemption."
  }
}

resource "azurerm_virtual_network" "app" {
  name                = "vnet-${local.zone.name}"
  location            = azurerm_resource_group.app.location
  resource_group_name = azurerm_resource_group.app.name
  address_space       = [local.zone.network]
  tags                = local.zone.tags
}

resource "azurerm_subnet" "app" {
  name                            = "snet-app"
  resource_group_name             = azurerm_resource_group.app.name
  virtual_network_name            = azurerm_virtual_network.app.name
  address_prefixes                = [local.zone.subnet]
  default_outbound_access_enabled = false
}

resource "azurerm_role_assignment" "team" {
  scope                = azurerm_resource_group.app.id
  role_definition_name = "Reader"
  principal_id         = local.zone.group_id
  principal_type       = "Group"
  depends_on           = [azurerm_resource_group_policy_assignment.no_public_ip, azurerm_subnet.app]
}

output "handoff" {
  value = {
    resource_group = azurerm_resource_group.app.name
    subnet_id      = azurerm_subnet.app.id
    policy_id      = azurerm_resource_group_policy_assignment.no_public_ip.id
    team_role      = azurerm_role_assignment.team.role_definition_name
  }
}
