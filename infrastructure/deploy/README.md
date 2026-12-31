# Host-side release scripts (docs/infrastructure/DEPLOYMENT.md)

`deploy.sh release|rollback|status <service>`; services and ports: `services.conf`; secrets: `fetch-secrets.sh`.
`boot.sh` runs on a new host and starts the image named by each service's Lockbox entry `ZANGAR_IMAGE`.
`compose.identity.yaml` publishes Keycloak's cluster ports (7800, 57800).
