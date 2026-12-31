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
variable "image_id" {
  description = "Pinned OS image of the app hosts (required for prod)."
  type        = string
  default     = ""
}
variable "wait_for_services" {
  description = "Set true after the first release of this environment."
  type        = bool
  default     = false
}
variable "monitoring" {
  description = "A separate host for the monitoring stack. Without it nothing collects this environment's metrics."
  type        = bool
  default     = false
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

  # Same databases and role names as scripts/ci/migrations.py. platform_db has one migrator and a runtime role per
  # service (ADR-025).
  databases = {
    zangar_home_services = { owner = "home_services_migrator", apps = ["home_services_app"] }
    zangar_beauty        = { owner = "beauty_migrator", apps = ["beauty_app"] }
    platform_db          = { owner = "platform_migrator", apps = ["flags_app", "platform_core_app"] }
    keycloak             = { owner = "keycloak_migrator", apps = ["keycloak_app"] }
  }

  # The TLS proxy on every host (infrastructure/deploy/tls-proxy.sh): what the load balancer and monitoring reach.
  tls_ports = { for s, p in local.ports : s => p + 1000 }

  # A fixed address in the app subnet: the app hosts need it before the monitoring host exists.
  monitoring_address = "${var.cidr_prefix}.1.250"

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
      condition     = !local.prod || var.image_id != ""
      error_message = "prod pins its OS image (image_id), so a new upstream image cannot replace hosts by surprise."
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
  service_ports = [for s in concat(local.app_services, local.identity_services) : local.tls_ports[s]]
}

# Empty containers only. Values are added out of band (console or `yc lockbox secret add-version`), never here.
resource "yandex_lockbox_secret" "service" {
  for_each            = toset(concat(local.app_services, local.identity_services))
  name                = "${local.name}-${each.key}"
  deletion_protection = local.prod
}

resource "yandex_lockbox_secret" "tls" {
  name                = "${local.name}-tls"
  deletion_protection = local.prod
}

module "apps" {
  source             = "../app-group"
  name               = "${local.name}-apps"
  folder_id          = var.folder_id
  zone               = var.zone
  network_id         = module.network.network_id
  subnet_id          = module.network.subnet_ids.app
  security_group_id  = module.network.security_group_ids.app
  services           = local.app_services
  secret_ids         = { for s in local.app_services : s => yandex_lockbox_secret.service[s].id }
  cores              = var.size.app_cores
  memory_gb          = var.size.app_memory_gb
  min_size           = var.size.app_min
  max_size           = var.size.app_max
  ssh_public_key     = var.ssh_public_key
  image_id           = var.image_id
  wait_for_services  = var.wait_for_services
  tls_secret_id      = yandex_lockbox_secret.tls.id
  environment        = var.environment
  monitoring_address = var.monitoring ? local.monitoring_address : ""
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
  image_id          = var.image_id
  wait_for_services = var.wait_for_services
  tls_secret_id     = yandex_lockbox_secret.tls.id
  environment       = var.environment
}

resource "yandex_lockbox_secret" "monitoring" {
  count               = var.monitoring ? 1 : 0
  name                = "${local.name}-monitoring"
  deletion_protection = local.prod
}

module "monitoring" {
  count              = var.monitoring ? 1 : 0
  source             = "../monitoring"
  name               = "${local.name}-monitoring"
  folder_id          = var.folder_id
  zone               = var.zone
  subnet_id          = module.network.subnet_ids.app
  security_group_id  = module.network.security_group_ids.monitoring
  ssh_public_key     = var.ssh_public_key
  image_id           = var.image_id
  secret_id          = yandex_lockbox_secret.monitoring[0].id
  address            = local.monitoring_address
  instance_group_ids = { apps = module.apps.instance_group_id, identity = module.identity.instance_group_id }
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
      host            = "id", port = local.tls_ports["identity"], health_path = "/health/ready"
      target_group_id = module.identity.target_group_id
      prefixes        = ["/realms/", "/resources/"]
      hidden_prefixes = ["/realms/master"]
    }
    feature-flags = {
      host            = "flags", port = local.tls_ports["feature-flags"], health_path = "/actuator/health/readiness"
      target_group_id = module.apps.target_group_id
      prefixes        = ["/"]
      hidden_prefixes = ["/actuator", "/v3/api-docs", "/swagger-ui"]
    }
    home-services = {
      host            = "home", port = local.tls_ports["home-services"], health_path = "/actuator/health/readiness"
      target_group_id = module.apps.target_group_id
      prefixes        = ["/"]
      hidden_prefixes = ["/actuator", "/v3/api-docs", "/swagger-ui"]
    }
    beauty = {
      host            = "beauty", port = local.tls_ports["beauty"], health_path = "/actuator/health/readiness"
      target_group_id = module.apps.target_group_id
      prefixes        = ["/"]
      hidden_prefixes = ["/actuator", "/v3/api-docs", "/swagger-ui"]
    }
  }
}

data "yandex_compute_image" "bastion" {
  count  = length(var.admin_cidrs) > 0 ? 1 : 0
  family = "ubuntu-2404-lts"
}

# The only way in for operators; created only when admin networks are listed.
resource "yandex_compute_instance" "bastion" {
  count       = length(var.admin_cidrs) > 0 ? 1 : 0
  name        = "${local.name}-bastion"
  zone        = var.zone
  platform_id = "standard-v3"

  resources {
    cores         = 2
    memory        = 2
    core_fraction = 20
  }
  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.bastion[0].id
      type     = "network-ssd"
      size     = 20
    }
  }
  network_interface {
    subnet_id          = module.network.subnet_ids.public
    security_group_ids = [module.network.security_group_ids.bastion]
    nat                = true
  }
  metadata = {
    ssh-keys = "ubuntu:${var.ssh_public_key}"
  }

  lifecycle {
    ignore_changes = [boot_disk[0].initialize_params[0].image_id]
  }
}

output "bastion_address" { value = one(yandex_compute_instance.bastion[*].network_interface[0].nat_ip_address) }
output "runtime_service_account_ids" {
  description = "Give these to kz-platform (puller_service_account_ids) so the hosts can pull images."
  value       = [module.apps.runtime_service_account_id, module.identity.runtime_service_account_id]
}
output "monitoring_address" { value = one(module.monitoring[*].address) }
output "public_address" { value = module.edge.public_address }
output "database_cluster_id" { value = module.database.cluster_id }
output "bucket_names" { value = module.storage.bucket_names }
