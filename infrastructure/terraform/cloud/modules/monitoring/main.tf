# One host for the monitoring stack (infrastructure/observability, owned by ZANGAR-SRE): separate from the app
# hosts, no public address, data on its own disk. The stack is copied by infrastructure/deploy/monitoring-release.sh.

variable "name" { type = string }
variable "folder_id" { type = string }
variable "zone" { type = string }
variable "subnet_id" { type = string }
variable "security_group_id" { type = string }
variable "ssh_public_key" { type = string }
variable "image_id" {
  type    = string
  default = ""
}
variable "secret_id" {
  description = "Lockbox secret with GRAFANA_PASSWORD."
  type        = string
}
variable "instance_group_ids" {
  description = "Groups to scrape: keys apps and identity."
  type        = map(string)
}
variable "address" {
  description = "Fixed private address: app hosts send traces and logs to it."
  type        = string
}
variable "disk_gb" {
  description = "Container images, Prometheus and Grafana data. Not yet measured."
  type        = number
  default     = 50
}

locals {
  deploy_dir = "${path.module}/../../../../deploy"
  cloud_init = templatefile("${path.module}/cloud-init.yaml.tftpl", {
    ssh_public_key = var.ssh_public_key
    files = { for f in ["fetch-secrets.sh", "monitoring-targets.sh", "monitoring-up.sh", "monitoring-compose.yaml",
      "monitoring-otlp.yaml", "monitoring-otlp-tls.yaml"] :
    f => base64encode(file("${local.deploy_dir}/${f}")) }
    secret_id = var.secret_id
    groups    = join(" ", [for k, v in var.instance_group_ids : "${k}=${v}"])
  })
}

data "yandex_compute_image" "ubuntu" {
  count  = var.image_id == "" ? 1 : 0
  family = "ubuntu-2404-lts"
}

resource "yandex_iam_service_account" "this" {
  name = var.name
}

# Read-only listing of the instance groups' hosts.
resource "yandex_resourcemanager_folder_iam_member" "discovery" {
  folder_id = var.folder_id
  role      = "compute.auditor"
  member    = "serviceAccount:${yandex_iam_service_account.this.id}"
}

resource "yandex_lockbox_secret_iam_member" "read" {
  secret_id = var.secret_id
  role      = "lockbox.payloadViewer"
  member    = "serviceAccount:${yandex_iam_service_account.this.id}"
}

# Scripts and group ids reach a host only on its first boot: a change replaces the host (the data disk stays).
resource "terraform_data" "user_data" {
  input = sha256(local.cloud_init)
}

# Outlives the host: replacing the VM keeps the Prometheus and Grafana volumes.
resource "yandex_compute_disk" "data" {
  name = "${var.name}-data"
  zone = var.zone
  type = "network-ssd"
  size = var.disk_gb
}

resource "yandex_compute_instance" "this" {
  name               = var.name
  zone               = var.zone
  platform_id        = "standard-v3"
  service_account_id = yandex_iam_service_account.this.id

  resources {
    cores  = 2
    memory = 4
  }
  boot_disk {
    initialize_params {
      image_id = var.image_id != "" ? var.image_id : data.yandex_compute_image.ubuntu[0].id
      type     = "network-ssd"
      size     = 20
    }
  }
  secondary_disk {
    disk_id     = yandex_compute_disk.data.id
    device_name = "monitoring"
  }
  network_interface {
    subnet_id          = var.subnet_id
    ip_address         = var.address
    security_group_ids = [var.security_group_id]
    nat                = false
  }
  metadata = {
    user-data = local.cloud_init
  }
  metadata_options {
    gce_http_endpoint = 1
    gce_http_token    = 1
    aws_v1_http_token = 2
  }

  lifecycle {
    ignore_changes       = [boot_disk[0].initialize_params[0].image_id]
    replace_triggered_by = [terraform_data.user_data]
  }
}

output "address" { value = yandex_compute_instance.this.network_interface[0].ip_address }
