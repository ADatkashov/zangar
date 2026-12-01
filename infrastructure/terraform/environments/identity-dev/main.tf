# ZANGAR Identity Platform, DEV. Own Neon project, own database/role, own Render service, own state.
# Nothing here references kunde-dev, zangar-dev (Home Services) or any other project.
provider "neon" {}   # NEON_API_KEY from environment
provider "render" {} # RENDER_API_KEY and RENDER_OWNER_ID from environment

module "neon" {
  source    = "../../modules/neon-project"
  name      = "zangar-identity-dev"
  region_id = var.neon_region
  # Keycloak needs the role password and the provider reads it back on refresh: storage must be on (neon HTTP 412 otherwise).
  store_password = "yes"
  # Keycloak writes sessions/events continuously: do not let the compute scale to 0 while serving logins is a cost decision
  # for the owner; the Neon free defaults (0.25 CU, 5 min suspend) are kept and their effect on cold start is documented.
}

module "database" {
  source     = "../../modules/identity-database"
  project_id = module.neon.project_id
  branch_id  = module.neon.default_branch_id
}

# Render service only after owner approval of a paid plan (var.deploy_keycloak).
module "render" {
  source            = "../../modules/render-service"
  count             = var.deploy_keycloak ? 1 : 0
  name              = "zangar-identity-dev"
  plan              = var.render_plan
  image_url         = var.image_repository
  initial_image_tag = var.image_tag
  health_check_path = "/health/ready" # DB-aware readiness (503 when PostgreSQL is down; /realms/master stays 200 in that case). Health is on the public port by build option; /metrics stays on the unpublished management port 9000
  env_vars = {
    KC_DB_URL           = "jdbc:postgresql://${module.neon.database_host}/${module.database.database_name}?sslmode=require"
    KC_DB_USERNAME      = module.database.role_name
    KC_HOSTNAME         = var.public_hostname
    KC_HTTP_ENABLED     = "true" # TLS terminates at the Render edge
    KC_PROXY_HEADERS    = "xforwarded"
    KC_HOSTNAME_STRICT  = "true"
    KC_DB_POOL_MAX_SIZE = "10"
  }
  secret_env_vars = {
    KC_DB_PASSWORD = module.database.role_password
  }
  # KC_BOOTSTRAP_ADMIN_USERNAME/PASSWORD are deliberately NOT in Terraform state: set once as Render secrets, removed after bootstrap (docs/runbooks).
}
