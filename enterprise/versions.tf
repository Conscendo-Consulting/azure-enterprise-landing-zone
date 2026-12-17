terraform {
  required_version = ">= 1.12.2, < 2.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.50"
    }
  }
}
provider "azurerm" {
  alias = "management"
  features {}
  resource_provider_registrations = "none"
  tenant_id                       = var.tenant_id
  subscription_id                 = var.subscriptions.management
}
provider "azurerm" {
  alias = "identity"
  features {}
  resource_provider_registrations = "none"
  tenant_id                       = var.tenant_id
  subscription_id                 = var.subscriptions.identity
}
provider "azurerm" {
  alias = "connectivity"
  features {}
  resource_provider_registrations = "none"
  tenant_id                       = var.tenant_id
  subscription_id                 = var.subscriptions.connectivity
}
provider "azurerm" {
  alias = "claims"
  features {}
  resource_provider_registrations = "none"
  tenant_id                       = var.tenant_id
  subscription_id                 = var.subscriptions.claims
}
provider "azurerm" {
  alias = "intake"
  features {}
  resource_provider_registrations = "none"
  tenant_id                       = var.tenant_id
  subscription_id                 = var.subscriptions.intake
}
