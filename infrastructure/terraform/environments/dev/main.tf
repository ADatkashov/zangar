# DEV environment. One Neon project (shared physical compute, explicit shared failure domain),
# one logical database + migration owner per backend, one Render service per deployed backend.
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

module "database" {
  source     = "../../modules/neon-database"
  for_each   = toset(var.backends)
  project_id = module.neon.project_id
  branch_id  = module.neon.default_branch_id
  service    = each.key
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
  # Names + non-secret values. DB_URL/DB_USER/DB_PASSWORD are placeholders: the real values are written by the Home Services provision/deploy
  # workflows (Render API) and are ignored by Terraform afterwards, so no secret ever enters Terraform state.
  env_vars = {
    SERVICE_NAME         = each.key
    OIDC_ISSUER          = var.oidc_issuer
    OIDC_AUDIENCE        = "zangar-api"
    OIDC_JWK_SET_URI     = "${var.oidc_issuer}/protocol/openid-connect/certs"
    OIDC_ALLOWED_CLIENTS = "zangar-client,zangar-business"
    DB_URL               = "set-by-workflow"
    DB_USER              = "set-by-workflow"
    DB_PASSWORD          = "set-by-workflow"
  }
}
