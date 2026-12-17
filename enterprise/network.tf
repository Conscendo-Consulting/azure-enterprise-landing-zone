resource "azurerm_resource_group" "hub" {
  provider = azurerm.connectivity
  name     = "rg-${local.name}-hub"
  location = local.location
  tags     = local.tags
}
resource "azurerm_virtual_network" "hub" {
  provider            = azurerm.connectivity
  name                = "vnet-${local.name}-hub"
  resource_group_name = azurerm_resource_group.hub.name
  location            = local.location
  address_space       = [local.ranges.hub]
  tags                = local.tags
}
resource "azurerm_private_dns_zone" "vault" {
  provider            = azurerm.connectivity
  name                = "privatelink.vaultcore.azure.net"
  resource_group_name = azurerm_resource_group.hub.name
  tags                = local.tags
}
locals {
  networks = { hub = azurerm_virtual_network.hub.id, claims = module.claims.id, intake = module.intake.id }
}
resource "azurerm_private_dns_zone_virtual_network_link" "links" {
  provider              = azurerm.connectivity
  for_each              = local.networks
  name                  = "link-${each.key}"
  resource_group_name   = azurerm_resource_group.hub.name
  private_dns_zone_name = azurerm_private_dns_zone.vault.name
  virtual_network_id    = each.value
  registration_enabled  = false
  tags                  = local.tags
}
resource "azurerm_virtual_network_peering" "outbound" {
  provider                  = azurerm.connectivity
  for_each                  = { for k, id in local.networks : k => id if k != "hub" }
  name                      = "hub-to-${each.key}"
  resource_group_name       = azurerm_resource_group.hub.name
  virtual_network_name      = azurerm_virtual_network.hub.name
  remote_virtual_network_id = each.value
  allow_forwarded_traffic   = false
}
resource "azurerm_subnet" "firewall" {
  provider             = azurerm.connectivity
  count                = local.inspected ? 1 : 0
  name                 = "AzureFirewallSubnet"
  resource_group_name  = azurerm_resource_group.hub.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [try(cidrsubnet(local.ranges.hub, 2, 0), null)]
}
resource "azurerm_public_ip" "egress" {
  provider            = azurerm.connectivity
  count               = local.inspected ? 1 : 0
  name                = "pip-${local.name}"
  resource_group_name = azurerm_resource_group.hub.name
  location            = local.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}
resource "azurerm_firewall" "hub" {
  provider            = azurerm.connectivity
  count               = local.inspected ? 1 : 0
  name                = "fw-${local.name}"
  location            = local.location
  resource_group_name = azurerm_resource_group.hub.name
  sku_name            = "AZFW_VNet"
  sku_tier            = "Standard"
  ip_configuration {
    name                 = "egress"
    subnet_id            = azurerm_subnet.firewall[0].id
    public_ip_address_id = azurerm_public_ip.egress[0].id
  }
  tags = local.tags
}
resource "azurerm_monitor_diagnostic_setting" "firewall" {
  provider                   = azurerm.connectivity
  count                      = local.inspected ? 1 : 0
  name                       = "firewall-traffic"
  target_resource_id         = azurerm_firewall.hub[0].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.central.id
  enabled_log { category_group = "allLogs" }
}
module "claims" {
  source      = "./modules/spoke"
  providers   = { azurerm = azurerm.claims }
  name        = "${local.name}-claims"
  tags        = local.tags
  location    = local.location
  network     = local.ranges.claims
  hub_id      = azurerm_virtual_network.hub.id
  group_id    = var.groups.claims
  inspected   = local.inspected
  firewall_ip = local.inspected ? azurerm_firewall.hub[0].ip_configuration[0].private_ip_address : null
}
module "intake" {
  source      = "./modules/spoke"
  providers   = { azurerm = azurerm.intake }
  name        = "${local.name}-intake"
  tags        = local.tags
  location    = local.location
  network     = local.ranges.intake
  hub_id      = azurerm_virtual_network.hub.id
  group_id    = var.groups.intake
  inspected   = local.inspected
  firewall_ip = local.inspected ? azurerm_firewall.hub[0].ip_configuration[0].private_ip_address : null
}
