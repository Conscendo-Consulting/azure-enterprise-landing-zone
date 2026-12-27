variable "subscription_id" {
  type        = string
  description = "Existing, dedicated sandbox subscription approved by the platform owner."
  validation {
    condition     = can(regex("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", var.subscription_id))
    error_message = "Use a lowercase subscription UUID."
  }
}

variable "team_group_id" {
  type        = string
  description = "Object ID of the workload team's Microsoft Entra security group."
  validation {
    condition     = can(regex("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", var.team_group_id))
    error_message = "Use a lowercase group UUID."
  }
}

variable "workload" {
  type    = string
  default = "claims"
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,19}$", var.workload))
    error_message = "Use 3 to 20 lowercase alphanumeric characters starting with a letter."
  }
}

variable "network" {
  type        = string
  description = "IPAM-approved, aligned /24 within 10.0.0.0/8."
  validation {
    condition     = can(cidrnetmask(var.network)) && startswith(var.network, "10.") && endswith(var.network, "/24") && try(cidrsubnet(var.network, 0, 0) == var.network, false)
    error_message = "Provide a canonical 10.x.y.0/24 network."
  }
}

locals {
  name = "${var.workload}-sandbox"
  tags = { workload = var.workload, environment = "sandbox", managed_by = "terraform" }
}

output "baseline" {
  value = {
    subscription_id = var.subscription_id
    group_id        = var.team_group_id
    name            = local.name
    tags            = local.tags
    network         = var.network
    subnet          = try(cidrsubnet(var.network, 2, 0), null)
  }
}
