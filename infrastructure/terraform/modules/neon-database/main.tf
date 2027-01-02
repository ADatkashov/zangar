# One logical database per business backend, owned by a dedicated migration role.
# Runtime (application) roles are NOT created here: roles created through the Neon API/Terraform
# become members of neon_superuser. The least-privilege runtime role is created by
# infrastructure/scripts/neon-bootstrap.sql executed as the migration role. See infrastructure-standard.md.
terraform {
  required_version = ">= 1.12.0, < 2.0.0"
  required_providers {
    neon = { source = "kislerdm/neon", version = "0.18.0" }
  }
}

variable "project_id" { type = string }
variable "branch_id" { type = string }
variable "service" {
  type        = string
  description = "Backend name, e.g. home-services"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,30}$", var.service))
    error_message = "service must be lowercase kebab-case."
  }
}

variable "database_name" {
  type        = string
  default     = null
  description = "Physical database name when it is not zangar_<service> (ADR-024: platform_db)."
}

locals {
  slug = replace(var.service, "-", "_")
}

resource "neon_role" "migration_owner" {
  project_id = var.project_id
  branch_id  = var.branch_id
  name       = "${local.slug}_migrator"
}

resource "neon_database" "this" {
  project_id = var.project_id
  branch_id  = var.branch_id
  name       = coalesce(var.database_name, "zangar_${local.slug}")
  owner_name = neon_role.migration_owner.name

  lifecycle {
    prevent_destroy = true
  }
}

output "database_name" { value = neon_database.this.name }
output "migration_role" { value = neon_role.migration_owner.name }
output "app_role_name" { value = "${local.slug}_app" }
output "migration_password" {
  value     = neon_role.migration_owner.password
  sensitive = true
}
