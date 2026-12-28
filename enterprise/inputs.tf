variable "tenant_id" {
  type = string
  validation {
    condition     = can(regex("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", var.tenant_id))
    error_message = "Supply the approved tenant UUID."
  }
}

variable "subscriptions" {
  type = object({ management = string, connectivity = string, identity = string, claims = string, intake = string })
  validation {
    condition     = length(toset(values(var.subscriptions))) == 5 && alltrue([for id in values(var.subscriptions) : can(regex("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", id))])
    error_message = "Supply five distinct lowercase subscription UUIDs."
  }
}
variable "groups" {
  type = object({ claims = string, intake = string })
  validation {
    condition     = var.groups.claims != var.groups.intake && alltrue([for id in values(var.groups) : can(regex("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", id))])
    error_message = "Use separate Entra security group UUIDs."
  }
}
variable "environment" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev", "test", "prod"], var.environment)
    error_message = "Use dev, test or prod."
  }
}
variable "prefix" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,11}$", var.prefix))
    error_message = "Use 3 to 12 lowercase letters and digits starting with a letter."
  }
}
variable "pool" {
  type = string
  validation {
    condition     = try(startswith(var.pool, "10.") && endswith(var.pool, "/16") && cidrsubnet(var.pool, 0, 0) == var.pool, false)
    error_message = "Reserve an aligned 10.x.0.0/16 through IPAM."
  }
}
variable "parent_group" {
  type = string
  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{1,80}$", var.parent_group)) && lower(var.parent_group) != lower(var.tenant_id)
    error_message = "Name an approved non-root management group."
  }
}
variable "move_subscriptions" {
  type    = bool
  default = false
}
variable "profile" {
  type    = string
  default = "isolated"
  validation {
    condition     = contains(["isolated", "inspected"], var.profile)
    error_message = "Choose isolated or inspected."
  }
}
variable "location" {
  description = "Azure region for one state. Rehearse recovery in another region with a separate state and prefix."
  type        = string
  default     = "eastus2"
  validation {
    condition     = can(regex("^[a-z]+[a-z0-9]*$", var.location))
    error_message = "Use the short region name, such as eastus2 or centralus."
  }
}
variable "enforced_controls" {
  description = "Rules that block in the applications group. The rest only report. Add one at a time after its findings are reviewed."
  type        = set(string)
  default     = []
  nullable    = false
  validation {
    condition     = length(setsubtract(var.enforced_controls, ["public-ip", "storage", "anonymous-blob", "vault"])) == 0
    error_message = "Name rules from public-ip, storage, anonymous-blob and vault. The diagnostics rule only audits."
  }
}
variable "rule_test" {
  description = "Optional separate subscription where the named rules block before the applications group enforces them."
  type        = object({ subscription_id = string, controls = set(string) })
  default     = null
  validation {
    condition = var.rule_test == null ? true : try(
      can(regex("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", var.rule_test.subscription_id)) &&
      !contains(values(var.subscriptions), var.rule_test.subscription_id) &&
      length(var.rule_test.controls) > 0 &&
    length(setsubtract(var.rule_test.controls, ["public-ip", "storage", "anonymous-blob", "vault"])) == 0, false)
    error_message = "Use a sixth subscription and name at least one rule from public-ip, storage, anonymous-blob and vault."
  }
}
variable "revision" {
  description = "Git commit of the reviewed source, recorded on each assignment."
  type        = string
  default     = "unrecorded"
  nullable    = false
  validation {
    condition     = (var.revision == "unrecorded" && !var.enforce_policies && length(var.enforced_controls) == 0) || can(regex("^[0-9a-f]{40}$", var.revision))
    error_message = "Set revision to the reviewed 40-character Git SHA before enforcing application rules."
  }
}
variable "enforce_policies" {
  description = "True blocks with every rule at once. Leave false to enforce rule by rule with enforced_controls."
  type        = bool
  default     = false
  nullable    = false
}
locals {
  name      = "${var.prefix}-${var.environment}"
  location  = var.location
  tags      = { environment = var.environment, managed_by = "terraform", platform = var.prefix }
  inspected = var.profile == "inspected"
  ranges    = { for i, k in ["hub", "claims", "intake"] : k => try(cidrsubnet(var.pool, 8, i), null) }
}
