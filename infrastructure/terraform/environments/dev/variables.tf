variable "neon_region" {
  type    = string
  default = "aws-eu-central-1"
}
variable "backends" {
  description = "Backends that need a logical database in DEV. Only implemented backends; no empty placeholders."
  type        = list(string)
  default     = ["home-services", "beauty", "feature-flags"]
}
variable "isolated_backends" {
  description = "Backends whose database lives in a Neon project of its own (Free plan projects, no extra cost)."
  type        = set(string)
  default     = ["beauty", "feature-flags"]
}
variable "deployed_backends" {
  description = "Backends to host on Render, keyed by name."
  type        = map(object({ image_url = string, image_tag = optional(string, "bootstrap") }))
  default     = {}
}
variable "oidc_issuer" {
  type    = string
  default = ""
}
variable "registry_credential_id" {
  description = "Render registry credential (rgc-...) for pulling the private GHCR package. Not a secret itself."
  type        = string
  default     = null
}
