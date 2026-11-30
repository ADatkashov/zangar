terraform {
  required_version = ">= 1.12.0, < 2.0.0"
  required_providers {
    neon   = { source = "kislerdm/neon", version = "0.18.0" }
    render = { source = "render-oss/render", version = "1.9.1" }
  }
  # State: HCP Terraform (free tier), execution mode "local" (plans/applies run in GitHub Actions; HCP stores
  # state, locks it and keeps versions). See ADR 005. Organization comes from TF_CLOUD_ORGANIZATION.
  cloud {
    workspaces {
      name = "zangar-dev"
    }
  }
}
