terraform {
  required_version = ">= 1.12.0, < 2.0.0"
  required_providers {
    neon = { source = "kislerdm/neon", version = "0.18.0" }
  }
}

variable "name" { type = string }
variable "region_id" { type = string }
variable "pg_version" {
  type    = number
  default = 17
}
variable "history_retention_seconds" {
  type    = number
  default = 21600 # 6h; check plan limit before raising
}
variable "store_password" {
  description = "Neon `store_password`. Must be \"yes\" when Terraform manages a role whose password is read back (Keycloak needs it); with \"no\" the provider's role refresh can fail with HTTP 412."
  type        = string
  default     = "no"
}
variable "suspend_timeout_seconds" {
  description = "null = keep the plan default. The Neon Free plan rejects any explicit value (HTTP 412 'modifying the suspend interval is not permitted', found by the first real Identity apply)."
  type        = number
  default     = null
}
variable "autoscaling_limit_min_cu" {
  type    = number
  default = 0.25
}
variable "autoscaling_limit_max_cu" {
  type    = number
  default = 0.25
}

resource "neon_project" "this" {
  name                      = var.name
  region_id                 = var.region_id
  pg_version                = var.pg_version
  history_retention_seconds = var.history_retention_seconds
  autoscaling_limit_min_cu  = var.autoscaling_limit_min_cu
  autoscaling_limit_max_cu  = var.autoscaling_limit_max_cu
  suspend_timeout_seconds   = var.suspend_timeout_seconds
  store_password            = var.store_password

  lifecycle {
    prevent_destroy = true
  }
}

output "project_id" { value = neon_project.this.id }
output "default_branch_id" { value = neon_project.this.default_branch_id }
output "database_host" { value = neon_project.this.database_host }
output "database_host_pooler" { value = neon_project.this.database_host_pooler }
