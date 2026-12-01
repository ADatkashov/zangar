# Keycloak's own database inside the DEDICATED Neon project of the Identity Platform.
# Isolation comes from the separate Neon project (physical), not from role grants inside a shared project.
# The role is the database owner and is the ONLY identity Keycloak uses; no business role exists in this project.
terraform {
  required_version = ">= 1.12.0, < 2.0.0"
  required_providers {
    neon = { source = "kislerdm/neon", version = "0.18.0" }
  }
}

variable "project_id" { type = string }
variable "branch_id" { type = string }
variable "database_name" {
  type    = string
  default = "keycloak"
}
variable "role_name" {
  type    = string
  default = "keycloak_db_user"
}

resource "neon_role" "keycloak" {
  project_id = var.project_id
  branch_id  = var.branch_id
  name       = var.role_name
}

resource "neon_database" "keycloak" {
  project_id = var.project_id
  branch_id  = var.branch_id
  name       = var.database_name
  owner_name = neon_role.keycloak.name

  lifecycle {
    prevent_destroy = true
  }
}

output "database_name" { value = neon_database.keycloak.name }
output "role_name" { value = neon_role.keycloak.name }
output "role_password" {
  value     = neon_role.keycloak.password
  sensitive = true
}
