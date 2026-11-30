# ADR-001: Independent services and shared platform

Status: Proposed
Date: 2026-12-01

Context: Products must evolve into independent teams and potentially legal entities without synchronized releases.

Decision: Use independently buildable and deployable service boundaries with explicit contracts and exclusive data ownership. Start in a monorepo; allow later repository extraction. Shared platform services are independently versioned.

Alternatives: Modular monolith reduces operational overhead but does not provide independent runtime deployments. Immediate polyrepo increases coordination and setup cost.

Consequences: Distributed failure handling, contract compatibility, operational ownership and observability are required. Do not provision every service upfront.

Verification: Two services can build, deploy, scale and roll back separately; one service failure does not prevent unrelated operations.
