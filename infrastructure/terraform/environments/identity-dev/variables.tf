variable "neon_region" {
  type    = string
  default = "aws-eu-central-1"
}
variable "deploy_keycloak" {
  description = "Create the Render web service. false until the owner approves a paid Render plan (Keycloak does not fit the free 512 MB tier) and an image is published."
  type        = bool
  default     = false
}
variable "render_plan" {
  description = "Render plan for Keycloak. Strategy (ADR-007 update 2026-12-02): FREE infrastructure only at this stage. Paid plans are refused here; adding one needs a code change that the owner approves separately."
  type        = string
  default     = "free"
  validation {
    condition     = var.render_plan == "free"
    error_message = "Only the Render `free` plan is allowed at this stage (owner decision: no paid infrastructure without separate written approval)."
  }
}
variable "image_repository" {
  description = "Bare registry path without tag or digest, e.g. ghcr.io/adatkashov/zangar-identity. The tag is a separate input because Render appends it."
  type        = string
  default     = ""
  validation {
    condition     = !can(regex("[@]|:[^/]+$", var.image_repository))
    error_message = "image_repository must not contain a tag or digest."
  }
}
variable "image_tag" {
  description = "Initial image tag only (the deploy pipeline pins the running digest afterwards; runtime_source is ignored by Terraform)."
  type        = string
  default     = "bootstrap"
}
variable "public_hostname" {
  description = "Public https URL Keycloak is served from (becomes KC_HOSTNAME and the token issuer). Changing it changes every issuer."
  type        = string
  default     = ""
}
variable "registry_credential_id" {
  description = "Render registry credential id for pulling the private GHCR image (owner creates it in Render; no PAT in Git or state)."
  type        = string
  default     = null
}
variable "otp_pepper" {
  description = "Secret pepper for OTP hashing (>= 32 chars). Required when deploy_keycloak is true."
  type        = string
  default     = null
  sensitive   = true
  validation {
    condition     = var.otp_pepper == null || length(coalesce(var.otp_pepper, "")) >= 32
    error_message = "otp_pepper must be at least 32 characters."
  }
}
