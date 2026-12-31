# Self-managed GitLab: its own VPC, one server with a separate data disk, and runner hosts that hold no route
# to the application environments. Server and runner software: infrastructure/gitlab/{server,runner}.

variable "owner_approved_spend" {
  description = "These resources are billed. Set true only after the owner approved the budget."
  type        = bool
  default     = false
}
variable "folder_id" { type = string }
variable "zone" {
  type    = string
  default = "kz1-a"
  validation {
    condition     = startswith(var.zone, "kz1-")
    error_message = "Repositories and CI logs may contain personal data: keep GitLab in Kazakhstan."
  }
}
variable "allowed_cidrs" {
  description = "Networks that may open the GitLab web UI and Git over SSH. Must be listed explicitly."
  type        = list(string)
  validation {
    condition     = length(var.allowed_cidrs) > 0
    error_message = "List who may reach GitLab."
  }
}
variable "admin_cidrs" {
  description = "Networks that may SSH to the hosts for administration (port 2222 on the server, 22 on runners)."
  type        = list(string)
  validation {
    condition     = alltrue([for c in var.admin_cidrs : can(cidrhost(c, 0)) && tonumber(split("/", c)[1]) >= 24])
    error_message = "admin_cidrs must be /24 or narrower."
  }
}
variable "ssh_public_key" { type = string }
variable "server_cores" {
  type    = number
  default = 8
  validation {
    condition     = var.server_cores >= 4
    error_message = "GitLab needs at least 4 vCPU."
  }
}
variable "server_memory_gb" {
  type    = number
  default = 16
  validation {
    condition     = var.server_memory_gb >= 8
    error_message = "GitLab needs at least 8 GB (16 GB is the documented baseline)."
  }
}
variable "hostname" {
  description = "Public host name of GitLab. Runners resolve it to the internal address."
  type        = string
}
variable "data_disk_gb" {
  type    = number
  default = 200
}
variable "runner_count" {
  type    = number
  default = 1
}
variable "runner_cores" {
  type    = number
  default = 8
}
variable "runner_memory_gb" {
  type    = number
  default = 16
}

locals {
  server_ip = "10.90.0.10"
}

variable "puller_service_account_ids" {
  description = "runtime_service_account_ids of the environments that pull images (may live in other folders)."
  type        = list(string)
  default     = []
}

resource "terraform_data" "spend_guard" {
  lifecycle {
    precondition {
      condition     = var.owner_approved_spend
      error_message = "This plan creates billed cloud resources. It needs the owner's budget approval (owner_approved_spend=true)."
    }
  }
}

data "yandex_compute_image" "ubuntu" {
  family = "ubuntu-2404-lts"
}

resource "yandex_vpc_network" "this" {
  name = "zangar-platform"
}

resource "yandex_vpc_gateway" "nat" {
  name = "zangar-platform-nat"
  shared_egress_gateway {}
}

resource "yandex_vpc_route_table" "egress" {
  name       = "zangar-platform-egress"
  network_id = yandex_vpc_network.this.id
  static_route {
    destination_prefix = "0.0.0.0/0"
    gateway_id         = yandex_vpc_gateway.nat.id
  }
}

resource "yandex_vpc_subnet" "server" {
  name           = "zangar-platform-server"
  zone           = var.zone
  network_id     = yandex_vpc_network.this.id
  v4_cidr_blocks = ["10.90.0.0/24"]
}

resource "yandex_vpc_subnet" "runners" {
  name           = "zangar-platform-runners"
  zone           = var.zone
  network_id     = yandex_vpc_network.this.id
  v4_cidr_blocks = ["10.90.1.0/24"]
  route_table_id = yandex_vpc_route_table.egress.id
}

resource "yandex_vpc_security_group" "server" {
  name       = "zangar-gitlab"
  network_id = yandex_vpc_network.this.id

  dynamic "ingress" {
    for_each = toset(["80", "443", "22"])
    content {
      protocol       = "TCP"
      port           = tonumber(ingress.value)
      v4_cidr_blocks = var.allowed_cidrs
    }
  }
  ingress {
    description    = "host administration"
    protocol       = "TCP"
    port           = 2222
    v4_cidr_blocks = var.admin_cidrs
  }
  ingress {
    description    = "runners poll jobs, clone and push images"
    protocol       = "TCP"
    port           = 443
    v4_cidr_blocks = ["10.90.1.0/24"]
  }
  ingress {
    description    = "certificate issuance (ACME HTTP-01)"
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    protocol       = "TCP"
    port           = 443
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    description    = "name resolution"
    protocol       = "UDP"
    port           = 53
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    description    = "time synchronisation"
    protocol       = "UDP"
    port           = 123
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    description    = "administration of the runners"
    protocol       = "TCP"
    port           = 22
    v4_cidr_blocks = ["10.90.1.0/24"]
  }
}

resource "yandex_vpc_security_group" "runners" {
  name       = "zangar-runners"
  network_id = yandex_vpc_network.this.id

  ingress {
    description    = "administration through the server subnet only"
    protocol       = "TCP"
    port           = 22
    v4_cidr_blocks = ["10.90.0.0/24"]
  }
  egress {
    protocol       = "TCP"
    port           = 443
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    description    = "name resolution"
    protocol       = "UDP"
    port           = 53
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    description    = "time synchronisation"
    protocol       = "UDP"
    port           = 123
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_vpc_address" "server" {
  name                = "zangar-gitlab"
  deletion_protection = true
  external_ipv4_address {
    zone_id = var.zone
  }
}

resource "yandex_compute_disk" "data" {
  name = "zangar-gitlab-data"
  zone = var.zone
  type = "network-ssd"
  size = var.data_disk_gb

  lifecycle {
    prevent_destroy = true
  }
}

resource "yandex_compute_instance" "server" {
  name                      = "zangar-gitlab"
  zone                      = var.zone
  platform_id               = "standard-v3"
  allow_stopping_for_update = true

  resources {
    cores  = var.server_cores
    memory = var.server_memory_gb
  }
  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      type     = "network-ssd"
      size     = 50
    }
  }
  secondary_disk {
    disk_id     = yandex_compute_disk.data.id
    device_name = "gitlab-data"
    auto_delete = false
  }
  network_interface {
    subnet_id          = yandex_vpc_subnet.server.id
    ip_address         = local.server_ip
    security_group_ids = [yandex_vpc_security_group.server.id]
    nat                = true
    nat_ip_address     = yandex_vpc_address.server.external_ipv4_address[0].address
  }
  metadata = {
    user-data = templatefile("${path.module}/server.yaml.tftpl", { ssh_public_key = var.ssh_public_key })
  }

  lifecycle {
    # A newer base image must not replace a running GitLab server.
    ignore_changes = [boot_disk[0].initialize_params[0].image_id]
  }
}

resource "yandex_compute_snapshot_schedule" "data" {
  name             = "zangar-gitlab-data"
  disk_ids         = [yandex_compute_disk.data.id]
  retention_period = "168h"
  schedule_policy {
    expression = "0 20 * * *" # 01:00 in Almaty
  }
}

resource "yandex_compute_instance" "runner" {
  count       = var.runner_count
  name        = "zangar-runner-${count.index + 1}"
  zone        = var.zone
  platform_id = "standard-v3"

  resources {
    cores  = var.runner_cores
    memory = var.runner_memory_gb
  }
  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      type     = "network-ssd"
      size     = 100
    }
  }
  network_interface {
    subnet_id          = yandex_vpc_subnet.runners.id
    security_group_ids = [yandex_vpc_security_group.runners.id]
    nat                = false
  }
  metadata = {
    user-data = templatefile("${path.module}/runner.yaml.tftpl", {
      ssh_public_key = var.ssh_public_key, hostname = var.hostname, server_ip = local.server_ip
    })
  }

  lifecycle {
    ignore_changes = [boot_disk[0].initialize_params[0].image_id]
  }
}

# Cloud Registry: Yandex is sunsetting the older Container Registry.
resource "yandex_cloudregistry_registry" "this" {
  name      = "zangar"
  folder_id = var.folder_id
  kind      = "DOCKER"
  type      = "LOCAL"
}

# The only writer of images. Its key is created out of band and stored as a protected CI variable.
resource "yandex_iam_service_account" "pusher" {
  name = "zangar-image-pusher"
}

resource "yandex_cloudregistry_registry_iam_binding" "pusher" {
  registry_id = yandex_cloudregistry_registry.this.id
  role        = "cloud-registry.artifacts.pusher"
  members     = ["serviceAccount:${yandex_iam_service_account.pusher.id}"]
}

resource "yandex_cloudregistry_registry_iam_binding" "puller" {
  count       = length(var.puller_service_account_ids) > 0 ? 1 : 0
  registry_id = yandex_cloudregistry_registry.this.id
  role        = "cloud-registry.artifacts.puller"
  members     = [for id in var.puller_service_account_ids : "serviceAccount:${id}"]
}

# Identity of backup.sh: uploads and encrypts. storage.uploader can also list and overwrite, but not delete, and
# without a decrypter role it cannot read encrypted objects. Its static key is created out of band.
resource "yandex_iam_service_account" "backup" {
  name = "zangar-gitlab-backup"
}

resource "yandex_storage_bucket_iam_binding" "backup" {
  bucket  = module.backup.bucket_names["gitlab-backups"]
  role    = "storage.uploader"
  members = ["serviceAccount:${yandex_iam_service_account.backup.id}"]
}

resource "yandex_kms_symmetric_key_iam_binding" "backup" {
  symmetric_key_id = module.backup.kms_key_id
  role             = "kms.keys.encrypter"
  members          = ["serviceAccount:${yandex_iam_service_account.backup.id}"]
}

module "backup" {
  source      = "../storage"
  name_prefix = "zangar-platform"
  buckets = {
    gitlab-backups = { noncurrent_days = 35, expire_days = 90, lock_days = 14 }
  }
}

output "server_address" { value = yandex_vpc_address.server.external_ipv4_address[0].address }
output "registry_id" { value = yandex_cloudregistry_registry.this.id }
