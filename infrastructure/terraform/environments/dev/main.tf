# DEV environment. Database per domain: one logical database + migration owner per backend, one Render service per deployed backend.
# Backends in var.isolated_backends get their own Neon project (own compute, restore window, monitoring and roles); the others share
# the `zangar-dev` project (explicit shared failure domain).
# TEST/PROD are separate directories with separate state; not created yet.

provider "neon" {}   # NEON_API_KEY from environment
provider "render" {} # RENDER_API_KEY and RENDER_OWNER_ID from environment

module "neon" {
  source    = "../../modules/neon-project"
  name      = "zangar-dev"
  region_id = var.neon_region
  # Neon rejects "no" (HTTP 400 "opting out of storing passwords is not supported yet", found by the first dev apply, run 47283805065).
  store_password = "yes"
}

module "neon_isolated" {
  source         = "../../modules/neon-project"
  for_each       = var.isolated_backends
  name           = "zangar-${each.key}-dev"
  region_id      = var.neon_region
  store_password = "yes"
}

module "database" {
  source     = "../../modules/neon-database"
  for_each   = toset(var.backends)
  project_id = contains(var.isolated_backends, each.key) ? module.neon_isolated[each.key].project_id : module.neon.project_id
  branch_id  = contains(var.isolated_backends, each.key) ? module.neon_isolated[each.key].default_branch_id : module.neon.default_branch_id
  service    = each.key
  # ADR-024: global data, feature flags included, lives in platform_db; only the feature-flags service connects to the flag tables.
  database_name = each.key == "platform" ? "platform_db" : null
}

# Render services are created only for backends that have a published image (var.deployed_backends).
module "render" {
  source            = "../../modules/render-service"
  for_each          = var.deployed_backends
  name              = "zangar-dev-${each.key}"
  plan              = "free" # the module refuses anything else
  image_url         = each.value.image_url
  initial_image_tag = each.value.image_tag
  health_check_path = "/actuator/health/readiness"

  registry_credential_id = var.registry_credential_id
  # Non-secret values only. The database settings (DB_URL, DB_USER and the runtime password) are never in Terraform or its state: the
  # backend's own DB workflow (Home Services DB, Beauty DB; mode rotate; none exists yet for platform_db) writes them to the service through the Render API.
  env_vars = {
    SERVICE_NAME         = each.key
    OIDC_ISSUER          = var.oidc_issuer
    OIDC_AUDIENCE        = "zangar-api"
    OIDC_JWK_SET_URI     = "${var.oidc_issuer}/protocol/openid-connect/certs"
    OIDC_ALLOWED_CLIENTS = "zangar-client,zangar-business,zangar-pro,zangar-control,zangar-control-web"
  }
}
