# Self-managed GitLab, runners and container registry. Nothing here is applied: it needs the owner's budget approval.
provider "yandex" { # YC_TOKEN or YC_SERVICE_ACCOUNT_KEY_FILE from the environment
  folder_id        = var.folder_id
  zone             = "kz1-a"
  endpoint         = "api.yandexcloud.kz:443"
  storage_endpoint = "https://storage.yandexcloud.kz"
}

variable "folder_id" { type = string }
variable "ssh_public_key" { type = string }
variable "hostname" { type = string }
variable "allowed_cidrs" { type = list(string) }
variable "admin_cidrs" { type = list(string) }
variable "puller_service_account_ids" {
  type    = list(string)
  default = []
}
variable "owner_approved_spend" {
  type    = bool
  default = false
}

module "gitlab" {
  source               = "../../cloud/modules/gitlab"
  owner_approved_spend = var.owner_approved_spend
  folder_id            = var.folder_id
  ssh_public_key       = var.ssh_public_key
  hostname             = var.hostname
  allowed_cidrs        = var.allowed_cidrs
  admin_cidrs          = var.admin_cidrs

  puller_service_account_ids = var.puller_service_account_ids
}

output "server_address" { value = module.gitlab.server_address }
output "registry_id" { value = module.gitlab.registry_id }
