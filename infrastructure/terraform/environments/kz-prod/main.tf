# ZANGAR PROD in Yandex Cloud Kazakhstan. Nothing here is applied: it needs the owner's budget approval.
provider "yandex" { # YC_TOKEN or YC_SERVICE_ACCOUNT_KEY_FILE from the environment
  folder_id        = var.folder_id
  zone             = "kz1-a"
  endpoint         = "api.yandexcloud.kz:443"
  storage_endpoint = "https://storage.yandexcloud.kz"
}

variable "folder_id" { type = string }
variable "ssh_public_key" { type = string }
variable "domain" { type = string }
variable "certificate_id" {
  type    = string
  default = ""
}
variable "admin_cidrs" {
  type    = list(string)
  default = []
}
variable "image_id" {
  type    = string
  default = ""
}
variable "wait_for_services" {
  type    = bool
  default = false
}
variable "owner_approved_spend" {
  type    = bool
  default = false
}

module "stack" {
  source               = "../../cloud/modules/stack"
  environment          = "prod"
  owner_approved_spend = var.owner_approved_spend
  folder_id            = var.folder_id
  cidr_prefix          = "10.30"
  ssh_public_key       = var.ssh_public_key
  domain               = var.domain
  certificate_id       = var.certificate_id
  admin_cidrs          = var.admin_cidrs
  image_id             = var.image_id
  wait_for_services    = var.wait_for_services
  monitoring           = true
  size                 = { app_cores = 4, app_memory_gb = 8, app_min = 2, app_max = 6, id_cores = 2, id_memory_gb = 4, id_count = 2, db_preset = "s3-c2-m8", db_disk_gb = 100, db_disk_max_gb = 500, db_hosts = 2, backup_days = 35 }
}

output "public_address" { value = module.stack.public_address }
output "monitoring_address" { value = module.stack.monitoring_address }
output "bastion_address" { value = module.stack.bastion_address }
output "runtime_service_account_ids" { value = module.stack.runtime_service_account_ids }
