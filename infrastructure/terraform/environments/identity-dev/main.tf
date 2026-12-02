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
  source                 = "../../modules/render-identity-service"
  count                  = var.deploy_keycloak ? 1 : 0
  name                   = "zangar-identity-dev"
  plan                   = var.render_plan
  image_url              = var.image_repository
  initial_image_tag      = var.image_tag
  registry_credential_id = var.registry_credential_id # read-only credential for the PRIVATE ghcr.io package (created in Render by the owner)
  health_check_path      = "/health/ready"            # DB-aware readiness (503 when PostgreSQL is down; /realms/master stays 200 in that case). Health is on the public port by build option; /metrics stays on the unpublished management port 9000
  env_vars = {
    # TLS certificate AND host name are verified against the JVM trust store.
    KC_DB_URL = "jdbc:postgresql://${module.neon.database_host}/${module.database.database_name}?sslmode=verify-full&sslfactory=org.postgresql.ssl.DefaultJavaSSLFactory"
    # Least-privilege runtime role created by SQL (finding F12): NEVER module.database.role_name (neon_superuser member).
    KC_DB_USERNAME      = "keycloak_app"
    KC_DB_SCHEMA        = "keycloak"
    KC_HOSTNAME         = var.public_hostname
    KC_HTTP_ENABLED     = "true" # TLS terminates at the Render edge
    KC_PROXY_HEADERS    = "xforwarded"
    KC_HOSTNAME_STRICT  = "true"
    # Render Free = 512 MB RAM, 0.1 CPU, sleeps after 15 min idle. JVM budget is verified by tests/test_free_tier.py (compose.free.yml mirrors it).
    # PORT: Render routes to $PORT (default 10000); Keycloak listens on 8080. ZANGAR_ENV=dev enables the fake SMS provider (refused outside local/dev/test).
    KC_DB_POOL_INITIAL_SIZE  = "1"
    KC_DB_POOL_MIN_SIZE      = "1"
    KC_DB_POOL_MAX_SIZE      = "5"
    KC_HTTP_POOL_MAX_THREADS = "24"
    MALLOC_ARENA_MAX         = "2"
    JAVA_OPTS                = "-XX:+UseSerialGC -XX:MetaspaceSize=64m -XX:MaxMetaspaceSize=112m -XX:ReservedCodeCacheSize=40m -XX:MaxDirectMemorySize=32m -Xss384k -XX:TieredStopAtLevel=1 -XX:+ExitOnOutOfMemoryError -Dfile.encoding=UTF-8 -Dsun.stdout.encoding=UTF-8 -Dsun.err.encoding=UTF-8 -Dstdout.encoding=UTF-8 -Dstderr.encoding=UTF-8 -Djava.security.egd=file:/dev/urandom"
    JAVA_OPTS_KC_HEAP        = "-Xms48m -Xmx176m"
    PORT                     = "8080"
    ZANGAR_ENV               = "dev"
    ZANGAR_SMS_PROVIDER      = "fake"
  }
  secret_env_vars = {
    # Placeholders: the rotate / Render Secrets workflows write the real values straight into Render (never into state).
    KC_DB_PASSWORD    = "unset-run-identity-db-provision-rotate"
    ZANGAR_OTP_PEPPER = "unset-run-identity-render-secrets"
    # Admin Console / Admin REST / master realm answer 404 unless this header secret is presented (fail closed while it is a placeholder).
    ZANGAR_ADMIN_EDGE_SECRET = "unset-run-identity-render-secrets"
  }
  # KC_BOOTSTRAP_ADMIN_USERNAME/PASSWORD are deliberately NOT in Terraform state: set once as Render secrets, removed after bootstrap (docs/runbooks).
}
