# ADR-002: Database ownership and placement

Status: Proposed
Date: 2026-12-01

Context: Independent product scaling and future company separation require exclusive data ownership.

Decision: Each stateful service owns its database, application and migration roles, schema history, connection budget and restore plan. No cross-service SQL or foreign keys. Start with separate logical databases on shared PostgreSQL infrastructure if economical; support migration to dedicated clusters via configuration. Separate logical databases do not guarantee physical failure isolation or independent PITR.

Alternatives: Shared schema simplifies joins but couples releases and ownership. Dedicated clusters from day one maximize isolation but increase costs.

Consequences: Cross-domain reads use APIs or projections; distributed workflows require consistency policies. Choose partition and shard keys per domain based on workload, locality and legal constraints. Read replicas do not scale writes. Use expand-contract migrations.

Verification: Credentials cannot access another service database; migration and restore rehearsals; load tests establish scaling thresholds.
