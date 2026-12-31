# A group of identical stateless container hosts. Releases do not go through Terraform: cloud-init installs
# infrastructure/deploy, and the pipeline runs `deploy.sh release <service> <image@sha256>` host by host.

variable "name" { type = string }
variable "folder_id" { type = string }
variable "zone" { type = string }
variable "network_id" { type = string }
variable "subnet_id" { type = string }
variable "security_group_id" { type = string }
variable "services" {
  description = "Services this group runs (names from infrastructure/deploy/services.conf)."
  type        = list(string)
}
variable "cores" { type = number }
variable "memory_gb" { type = number }
variable "min_size" { type = number }
variable "max_size" {
  description = "Equal to min_size = fixed size; larger = CPU autoscaling."
  type        = number
  validation {
    condition     = var.max_size >= 1
    error_message = "max_size must be at least 1."
  }
}
variable "ssh_public_key" { type = string }
variable "secret_ids" {
  description = "Lockbox secret per service; the group's service account may read only these."
  type        = map(string)
}
variable "tls_secret_id" {
  description = "Lockbox secret with the hosts' TLS certificate and key."
  type        = string
}
variable "environment" { type = string }
variable "monitoring_address" {
  description = "Private address of the monitoring host. Empty = no traces or logs are sent."
  type        = string
  default     = ""
}
variable "disk_gb" {
  type    = number
  default = 30
}

locals {
  deploy_dir = "${path.module}/../../../../deploy"
  cloud_init = templatefile("${path.module}/cloud-init.yaml.tftpl", {
    ssh_public_key = var.ssh_public_key
    files = { for f in ["compose.yaml", "services.conf", "compose.identity.yaml", "deploy.sh", "boot.sh", "fetch-secrets.sh", "registry-login.sh", "tls-proxy.sh", "otel-agent.sh",
      "compose.telemetry.yaml"] :
    f => base64encode(file("${local.deploy_dir}/${f}")) }
    services = var.services
    secrets  = var.secret_ids
    tls      = var.tls_secret_id
    # ZANGAR-SRE's agent settings, installed next to the scripts.
    agent_properties = base64encode(file("${local.deploy_dir}/../observability/java-agent.properties"))
    monitoring_ip    = var.monitoring_address
    environment      = var.environment
  })
}

variable "image_id" {
  description = "Pinned OS image. Empty = latest Ubuntu 24.04, which replaces hosts whenever a new image appears."
  type        = string
  default     = ""
}
variable "wait_for_services" {
  description = "After the first release: a rolling update waits until new hosts pass the load balancer health checks."
  type        = bool
  default     = false
}

data "yandex_compute_image" "ubuntu" {
  count  = var.image_id == "" ? 1 : 0
  family = "ubuntu-2404-lts"
}

resource "yandex_iam_service_account" "runtime" {
  name = "${var.name}-runtime"
}

resource "yandex_iam_service_account" "manager" {
  name = "${var.name}-manager"
}

resource "yandex_resourcemanager_folder_iam_member" "manager" {
  for_each  = toset(["compute.editor", "vpc.user", "alb.editor", "iam.serviceAccounts.user"])
  folder_id = var.folder_id
  role      = each.value
  member    = "serviceAccount:${yandex_iam_service_account.manager.id}"
}

resource "yandex_lockbox_secret_iam_member" "read" {
  for_each  = var.secret_ids
  secret_id = each.value
  role      = "lockbox.payloadViewer"
  member    = "serviceAccount:${yandex_iam_service_account.runtime.id}"
}

resource "yandex_lockbox_secret_iam_member" "tls" {
  secret_id = var.tls_secret_id
  role      = "lockbox.payloadViewer"
  member    = "serviceAccount:${yandex_iam_service_account.runtime.id}"
}

resource "yandex_compute_instance_group" "this" {
  name                = var.name
  service_account_id  = yandex_iam_service_account.manager.id
  deletion_protection = false # stateless hosts; data lives in PostgreSQL and object storage

  instance_template {
    platform_id        = "standard-v3"
    service_account_id = yandex_iam_service_account.runtime.id
    resources {
      cores  = var.cores
      memory = var.memory_gb
    }
    boot_disk {
      initialize_params {
        image_id = var.image_id != "" ? var.image_id : data.yandex_compute_image.ubuntu[0].id
        type     = "network-ssd"
        size     = var.disk_gb
      }
    }
    network_interface {
      network_id         = var.network_id
      subnet_ids         = [var.subnet_id]
      security_group_ids = [var.security_group_id]
      nat                = false
    }
    metadata = {
      user-data = local.cloud_init
    }
    # IMDS v1-style access only; containers are additionally blocked from it on the host.
    metadata_options {
      gce_http_endpoint = 1
      gce_http_token    = 1
      aws_v1_http_token = 2
    }
  }

  allocation_policy {
    zones = [var.zone]
  }

  scale_policy {
    dynamic "fixed_scale" {
      for_each = var.max_size > var.min_size ? [] : [1]
      content {
        size = var.min_size
      }
    }
    dynamic "auto_scale" {
      for_each = var.max_size > var.min_size ? [1] : []
      content {
        initial_size           = var.min_size
        min_zone_size          = var.min_size
        max_size               = var.max_size
        measurement_duration   = 120
        warmup_duration        = 240
        stabilization_duration = 600
        cpu_utilization_target = 60
      }
    }
  }

  # Host replacement one at a time, new one first.
  deploy_policy {
    startup_duration = 300
    max_expansion    = 1
    max_unavailable  = 0
  }

  health_check {
    interval = 15
    timeout  = 5
    tcp_options {
      port = 22
    }
  }

  application_load_balancer {
    target_group_name = var.name
    # False during the first bootstrap, when nothing is released yet and no host can be healthy.
    ignore_health_checks = !var.wait_for_services
  }

  depends_on = [yandex_resourcemanager_folder_iam_member.manager]
}

output "instance_group_id" { value = yandex_compute_instance_group.this.id }
output "target_group_id" { value = yandex_compute_instance_group.this.application_load_balancer[0].target_group_id }
output "services" { value = var.services }
output "runtime_service_account_id" { value = yandex_iam_service_account.runtime.id }
