variable "neon_region" {
  type    = string
  default = "aws-eu-central-1"
}
variable "backends" {
  description = "Backends that need a logical database in DEV. Only implemented backends; no empty placeholders."
  type        = list(string)
  default     = ["home-services"]
}
variable "deployed_backends" {
  description = "Backends to host on Render, keyed by name."
  type        = map(object({ image_url = string }))
  default     = {}
}
variable "oidc_issuer" {
  type    = string
  default = ""
}
