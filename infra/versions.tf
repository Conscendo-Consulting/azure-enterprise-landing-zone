terraform {
  required_version = ">= 1.12.2, < 2.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
  }
}
provider "azurerm" {
  features {}
  subscription_id                 = local.zone.subscription_id
  resource_provider_registrations = "none"
}
