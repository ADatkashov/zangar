terraform {
  required_version = ">= 1.9.0, < 2.0.0"
  required_providers {
    neon   = { source = "kislerdm/neon", version = "0.18.0" }
    render = { source = "render-oss/render", version = "1.9.1" }
  }
  # Remote state backend is intentionally unconfigured until the owner selects one (see README).
  # CI validates with `init -backend=false`; plan/apply require `-backend-config` for the chosen backend.
  backend "s3" {}
}
