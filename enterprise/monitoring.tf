resource "azurerm_resource_group" "management" {
  provider = azurerm.management
  name     = "rg-${local.name}-management"
  location = local.location
  tags     = local.tags
}
resource "azurerm_log_analytics_workspace" "central" {
  provider                     = azurerm.management
  name                         = "log-${local.name}"
  resource_group_name          = azurerm_resource_group.management.name
  location                     = local.location
  sku                          = "PerGB2018"
  retention_in_days            = 30
  local_authentication_enabled = false
  tags                         = local.tags
}
resource "azurerm_resource_group" "identity" {
  provider = azurerm.identity
  name     = "rg-${local.name}-identity"
  location = local.location
  tags     = local.tags
}
resource "azurerm_user_assigned_identity" "inventory" {
  provider            = azurerm.identity
  name                = "id-${local.name}-inventory"
  resource_group_name = azurerm_resource_group.identity.name
  location            = local.location
  tags                = local.tags
}
resource "azurerm_role_assignment" "inventory" {
  provider                         = azurerm.management
  scope                            = azurerm_log_analytics_workspace.central.id
  role_definition_name             = "Monitoring Reader"
  principal_id                     = azurerm_user_assigned_identity.inventory.principal_id
  principal_type                   = "ServicePrincipal"
  skip_service_principal_aad_check = true
}
module "logs_management" {
  source       = "./modules/monitor"
  providers    = { azurerm = azurerm.management }
  subscription = var.subscriptions.management
  workspace    = azurerm_log_analytics_workspace.central.id
  name         = local.name
}
module "logs_identity" {
  source       = "./modules/monitor"
  providers    = { azurerm = azurerm.identity }
  subscription = var.subscriptions.identity
  workspace    = azurerm_log_analytics_workspace.central.id
  name         = local.name
}
module "logs_connectivity" {
  source       = "./modules/monitor"
  providers    = { azurerm = azurerm.connectivity }
  subscription = var.subscriptions.connectivity
  workspace    = azurerm_log_analytics_workspace.central.id
  name         = local.name
}
module "logs_claims" {
  source       = "./modules/monitor"
  providers    = { azurerm = azurerm.claims }
  subscription = var.subscriptions.claims
  workspace    = azurerm_log_analytics_workspace.central.id
  name         = local.name
}
module "logs_intake" {
  source       = "./modules/monitor"
  providers    = { azurerm = azurerm.intake }
  subscription = var.subscriptions.intake
  workspace    = azurerm_log_analytics_workspace.central.id
  name         = local.name
}
