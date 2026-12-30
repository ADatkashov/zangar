# One complete application environment (dev, stage or prod) in Yandex Cloud Kazakhstan.

variable "environment" {
  type = string
  validation {
    condition     = contains(["dev", "stage", "prod"], var.environment)
    error_message = "environment must be dev, stage or prod."
  }
}
variable "owner_approved_spend" {
  description = "These resources are billed. Set true only after the owner approved the budget (docs/infrastructure/COST_MODEL.md)."
  type        = bool
  default     = false
}
variable "folder_id" { type = string }
variable "zone" {
  type    = string
  default = "kz1-a"
  validation {
    condition     = startswith(var.zone, "kz1-")
    error_message = "Personal data of Kazakhstan users stays in Kazakhstan (Law 94-V, art. 12)."
  }
}
variable "cidr_prefix" { type = string }
variable "admin_cidrs" {
  type    = list(string)
  default = []
}
variable "ssh_public_key" { type = string }
variable "domain" { type = string }
variable "certificate_id" {
  type    = string
  default = ""
}
variable "size" {
  description = "Capacity of this environment."
  type = object({
    app_cores      = number
    app_memory_gb  = number
    app_min        = number
    app_max        = number
    id_cores       = number
    id_memory_gb   = number
    id_count       = number
    db_preset      = string
    db_disk_gb     = number
    db_disk_max_gb = number
    db_hosts       = number
    backup_days    = number
  })
}

locals {
  name = "zangar-${var.environment}"
  prod = var.environment == "prod"

  ports = { for line in split("\n", file("${path.module}/../../../../deploy/services.conf")) :
    split(" ", replace(line, "/\\s+/", " "))[0] => tonumber(split(" ", replace(line, "/\\s+/", " "))[1])
  if line != "" && !startswith(line, "#") }

  # database => service slug. Mirrors architecture/service-registry.yaml for implemented services.
  databases = {
    zangar_home_services = "home_services"
    zangar_beauty        = "beauty"
    platform_db          = "platform" # feature-flags and platform-core (ADR-024, ADR-025)
    keycloak             = "keycloak"
  }

  app_services      = ["home-services", "beauty", "feature-flags", "platform-core"]
  identity_services = ["identity"]
}

resource "terraform_data" "spend_guard" {
  lifecycle {
    precondition {
      condition     = var.owner_approved_spend
      error_message = "This plan creates billed cloud resources. It needs the owner's budget approval (owner_approved_spend=true)."
    }
    precondition {
      condition     = var.environment == "dev" || var.certificate_id != ""
      error_message = "stage and prod serve HTTPS only: certificate_id is required."
    }
    precondition {
      condition     = !local.prod || (var.size.app_min >= 2 && var.size.id_count >= 2 && var.size.db_hosts >= 2 && var.size.backup_days >= 14)
      error_message = "prod needs at least 2 app hosts, 2 identity hosts, 2 database hosts and 14 days of backups."
    }
  }
}

module "network" {
  source        = "../network"
  name          = local.name
  zone          = var.zone
  cidr_prefix   = var.cidr_prefix
  admin_cidrs   = var.admin_cidrs
  service_ports = [for s in concat(local.app_services, local.identity_services) : local.ports[s]]
}

# Empty containers only. Values are added out of band (console or `yc lockbox secret add-version`), never here.
resource "yandex_lockbox_secret" "service" {
  for_each            = toset(concat(local.app_services, local.identity_services))
  name                = "${local.name}-${each.key}"
  deletion_protection = local.prod
}

module "apps" {
  source            = "../app-group"
  name              = "${local.name}-apps"
  folder_id         = var.folder_id
  zone              = var.zone
  network_id        = module.network.network_id
  subnet_id         = module.network.subnet_ids.app
  security_group_id = module.network.security_group_ids.app
  services          = local.app_services
  secret_ids        = { for s in local.app_services : s => yandex_lockbox_secret.service[s].id }
  cores             = var.size.app_cores
  memory_gb         = var.size.app_memory_gb
  min_size          = var.size.app_min
  max_size          = var.size.app_max
  ssh_public_key    = var.ssh_public_key
}

# Identity keeps its own hosts: its failure and release are independent of the business services (ADR-007).
module "identity" {
  source            = "../app-group"
  name              = "${local.name}-identity"
  folder_id         = var.folder_id
  zone              = var.zone
  network_id        = module.network.network_id
  subnet_id         = module.network.subnet_ids.app
  security_group_id = module.network.security_group_ids.app
  services          = local.identity_services
  secret_ids        = { for s in local.identity_services : s => yandex_lockbox_secret.service[s].id }
  cores             = var.size.id_cores
  memory_gb         = var.size.id_memory_gb
  min_size          = var.size.id_count
  max_size          = var.size.id_count
  ssh_public_key    = var.ssh_public_key
}

module "database" {
  source              = "../postgres"
  name                = local.name
  environment         = local.prod ? "PRODUCTION" : "PRESTABLE"
  zone                = var.zone
  network_id          = module.network.network_id
  subnet_id           = module.network.subnet_ids.data
  security_group_id   = module.network.security_group_ids.db
  preset              = var.size.db_preset
  disk_gb             = var.size.db_disk_gb
  disk_limit_gb       = var.size.db_disk_max_gb
  host_count          = var.size.db_hosts
  backup_retain_days  = var.size.backup_days
  deletion_protection = local.prod
  databases           = local.databases
}

module "storage" {
  source      = "../storage"
  name_prefix = local.name
  buckets = {
    media   = {}
    backups = { noncurrent_days = 35, expire_days = local.prod ? 365 : 30, lock_days = local.prod ? 14 : null }
  }
}

module "edge" {
  source            = "../edge"
  name              = local.name
  zone              = var.zone
  network_id        = module.network.network_id
  subnet_id         = module.network.subnet_ids.public
  security_group_id = module.network.security_group_ids.edge
  domain            = var.domain
  certificate_id    = var.certificate_id
  routes = {
    identity = {
      host            = "id", port = local.ports["identity"], health_path = "/health/ready"
      target_group_id = module.identity.target_group_id
      prefixes        = ["/realms/", "/resources/"]
      hidden_prefixes = ["/realms/master"]
    }
    home-services = {
      host            = "home", port = local.ports["home-services"], health_path = "/actuator/health/readiness"
      target_group_id = module.apps.target_group_id
      prefixes        = ["/"]
      hidden_prefixes = ["/actuator"]
    }
    beauty = {
      host            = "beauty", port = local.ports["beauty"], health_path = "/actuator/health/readiness"
      target_group_id = module.apps.target_group_id
      prefixes        = ["/"]
      hidden_prefixes = ["/actuator"]
    }
  }
}

output "public_address" { value = module.edge.public_address }
output "database_cluster_id" { value = module.database.cluster_id }
output "bucket_names" { value = module.storage.bucket_names }
