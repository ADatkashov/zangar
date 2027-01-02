# Independently deployable backend on Render, run from a container image.
# Release ownership: Terraform owns infrastructure (plan, region, health check, env var names, scaling).
# The deployment pipeline owns the running image tag/digest; runtime_source is therefore ignored after creation.
terraform {
  required_version = ">= 1.12.0, < 2.0.0"
  required_providers {
    render = { source = "render-oss/render", version = "1.9.1" }
  }
}

variable "name" { type = string }
variable "region" {
  type    = string
  default = "frankfurt"
}
variable "plan" {
  description = "Free infrastructure policy: only the free plan is accepted. A paid plan needs an owner decision and a changed module."
  type        = string
  default     = "free"
  validation {
    condition     = var.plan == "free"
    error_message = "Only the Render free plan is allowed (free infrastructure policy)."
  }
}
variable "image_url" { type = string }
variable "initial_image_tag" {
  type    = string
  default = "bootstrap"
}
variable "health_check_path" {
  type    = string
  default = "/actuator/health/readiness"
}
variable "num_instances" {
  type    = number
  default = 1
}
variable "env_vars" {
  description = "Non-secret configuration values"
  type        = map(string)
  default     = {}
}
variable "secret_env_vars" {
  description = "Secret values supplied from sensitive variables; they land in Terraform state. Prefer Render env groups managed out of band for production."
  type        = map(string)
  default     = {}
  sensitive   = true
}
variable "registry_credential_id" {
  type    = string
  default = null
}

resource "render_web_service" "this" {
  # Render rejects this setting on free-tier services (found by the first apply, run 47391070031); Spring still shuts down gracefully.
  name                       = var.name
  plan                       = var.plan
  region                     = var.region
  num_instances              = var.num_instances
  health_check_path          = var.health_check_path
  max_shutdown_delay_seconds = var.plan == "free" ? null : 30

  runtime_source = {
    image = {
      image_url              = var.image_url
      tag                    = var.initial_image_tag
      registry_credential_id = var.registry_credential_id
    }
  }

  env_vars = merge(
    { for k, v in var.env_vars : k => { value = v } },
    { for k, v in nonsensitive(var.secret_env_vars) : k => { value = v } }
  )

  lifecycle {
    # env var VALUES are owned by the deploy/provision workflows (DB_PASSWORD is rotated straight into Render and must never be
    # reverted by `terraform apply`); only the NAMES and initial values come from here.
    ignore_changes = [runtime_source, env_vars]
    # A running service is never removed by a plan: taking one down is a deliberate change of this module.
    prevent_destroy = true
  }
}

output "service_id" { value = render_web_service.this.id }
output "url" { value = render_web_service.this.url }
