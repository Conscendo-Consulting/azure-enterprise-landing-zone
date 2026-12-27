variable "name" { type = string }
variable "location" { type = string }
variable "tags" { type = map(string) }
variable "network" { type = string }
variable "hub_id" { type = string }
variable "group_id" { type = string }
variable "inspected" { type = bool }
variable "firewall_ip" { type = string }
resource "azurerm_resource_group" "app" {
  name     = "rg-${var.name}"
  location = var.location
  tags     = var.tags
}
resource "azurerm_virtual_network" "app" {
  name                = "vnet-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.app.name
  address_space       = [var.network]
  tags                = var.tags
}
resource "azurerm_virtual_network_peering" "to_hub" {
  name                      = "to-hub"
  resource_group_name       = azurerm_resource_group.app.name
  virtual_network_name      = azurerm_virtual_network.app.name
  remote_virtual_network_id = var.hub_id
  allow_forwarded_traffic   = var.inspected
}
resource "azurerm_subnet" "app" {
  name                            = "snet-app"
  resource_group_name             = azurerm_resource_group.app.name
  virtual_network_name            = azurerm_virtual_network.app.name
  address_prefixes                = [try(cidrsubnet(var.network, 2, 0), null)]
  default_outbound_access_enabled = false
}
resource "azurerm_route_table" "egress" {
  name                          = "rt-${var.name}"
  location                      = var.location
  resource_group_name           = azurerm_resource_group.app.name
  bgp_route_propagation_enabled = false
  route {
    name                   = "default"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = var.inspected ? "VirtualAppliance" : "None"
    next_hop_in_ip_address = var.inspected ? var.firewall_ip : null
  }
  tags = var.tags
}
resource "azurerm_subnet_route_table_association" "egress" {
  subnet_id      = azurerm_subnet.app.id
  route_table_id = azurerm_route_table.egress.id
}
# Default rules admit traffic from peered networks. Start closed and add reviewed rules.
resource "azurerm_network_security_group" "app" {
  name                = "nsg-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.app.name
  security_rule {
    name                       = "deny-inbound-from-virtual-network"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "*"
  }
  tags = var.tags
}
resource "azurerm_subnet_network_security_group_association" "app" {
  subnet_id                 = azurerm_subnet.app.id
  network_security_group_id = azurerm_network_security_group.app.id
}
resource "azurerm_role_assignment" "reader" {
  principal_id         = var.group_id
  principal_type       = "Group"
  scope                = azurerm_resource_group.app.id
  role_definition_name = "Reader"
  depends_on = [
    azurerm_subnet_route_table_association.egress,
    azurerm_subnet_network_security_group_association.app,
  ]
}
output "id" { value = azurerm_virtual_network.app.id }
output "route" { value = one(azurerm_route_table.egress.route).next_hop_type }
output "reader" { value = azurerm_role_assignment.reader.principal_id }
output "inbound" { value = one(azurerm_network_security_group.app.security_rule).access }
output "appliance" { value = one(azurerm_route_table.egress.route).next_hop_in_ip_address }
