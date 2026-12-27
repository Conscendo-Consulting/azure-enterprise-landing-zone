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
  features {
    subscription { prevent_cancellation_on_destroy = true }
  }
  resource_provider_registrations = "none"
  tenant_id                       = var.tenant_id
  subscription_id                 = var.bootstrap_subscription
}
