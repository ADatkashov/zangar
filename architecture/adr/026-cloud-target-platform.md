# ADR-026. Целевая облачная платформа: регион в Казахстане, контейнеры на виртуальных машинах

Status: proposed (ZANGAR-CLOUD, 2026-12-30). Provider choice, spending and any apply need the owner's approval.
Current DEV on Render/Neon (ADR-005, infrastructure standard) stays unchanged; this ADR adds a target for STAGE/PROD
and would amend MASTER_STRATEGY's "Render + Neon are the initial providers" for them only after the owner agrees.

## Context
Law of Kazakhstan 94-V art. 12 requires personal data to be stored in a database located in Kazakhstan. Render and
Neon have no region there. The workload is four Java services and Keycloak.

## Options (checked 2026-12-30; details in docs/infrastructure/CLOUD_PROVIDERS.md)
1. Yandex Cloud, region kz1 (Karaganda): managed PostgreSQL, load balancer, registry, secrets and KMS present in the
   region's endpoint list; maintained Terraform provider. One availability zone. Highest VM price of the three.
2. Servercore (Almaty): cheaper compute; its Terraform support and VAT treatment are unconfirmed.
3. PS Cloud (Almaty, Astana): OpenStack Terraform provider; managed services and current prices need a written quote.
4. Hetzner: no Kazakhstan region; unusable for personal data.

## Decision
- STAGE and PROD on option 1. Option 2 or 3 is the candidate second site for encrypted backups, after a quote.
- Containers on instance groups (Docker Compose per service), not Kubernetes: five deployables do not justify a
  control plane (53 000–91 000 ₸/month plus nodes and skills). Releases by immutable digest, host by host, with
  automatic return to the previous image (`infrastructure/deploy`).
- Reconsider Kubernetes when two of these hold: more than 10 deployables; more than 8 app hosts; services need
  separate autoscaling; a named person operates the cluster.
- The application load balancer is the API gateway (TLS, host routing, per-IP rate limit). Services keep validating
  JWTs. No separate gateway product.
- Managed PostgreSQL, one cluster per environment, a database and two roles per service (ADR-002, ADR-024).
  Geo-shards become additional clusters when measurements justify them.
- One environment = one VPC, one state, one folder. GitLab and runners have their own VPC.
- Images stay deployable from any OCI registry and services use plain PostgreSQL and S3 APIs, so the provider can be
  changed by rewriting `infrastructure/terraform/cloud`, not the services.

## International expansion
One stack per country or region, with its own data and identity realm settings, chosen by data-residency law; global
registry data follows ADR-025. No cross-region database replication of personal data without legal review. The `kz1`
zone check in the stack module is deliberate and is lifted per country by a reviewed change.

## Consequences
- A zone outage stops PROD until restore or provider recovery: there is one zone.
- Provider concentration and foreign-ownership risk of the chosen provider must be accepted by the owner.
- Running two platforms (free DEV on Render/Neon, KZ for STAGE/PROD) means STAGE is the first place where
  cloud-specific behaviour is tested.
