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
  description = "Render plan for Keycloak. No default on purpose: choosing a paid plan is an owner decision."
  type        = string
  default     = null
  validation {
    condition     = var.render_plan == null || contains(["standard", "pro", "pro_plus"], coalesce(var.render_plan, "standard"))
    error_message = "Keycloak needs at least the 2 GB `standard` plan; free/starter are refused."
  }
}
variable "image_url" {
  description = "Registry path of the Identity image (pinned by tag/digest by the deploy pipeline)."
  type        = string
  default     = ""
}
variable "public_hostname" {
  description = "Public https URL Keycloak is served from (becomes KC_HOSTNAME and the token issuer). Changing it changes every issuer."
  type        = string
  default     = ""
}
