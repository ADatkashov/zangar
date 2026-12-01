terraform {
  required_version = ">= 1.12.0, < 2.0.0"
  required_providers {
    neon   = { source = "kislerdm/neon", version = "0.18.0" }
    render = { source = "render-oss/render", version = "1.9.1" }
  }
  # Separate HCP Terraform workspace = separate state, lock and access from Home Services / other backends (ADR-005, ADR-007).
  cloud {
    workspaces {
      name = "zangar-identity-dev"
    }
  }
}
