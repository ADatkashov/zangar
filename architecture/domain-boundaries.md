# Domain boundaries — proposed production topology
Date: 2026-12-01

The owner requires independent business evolution, teams, data and releases. A capability is not automatically a deployable service. This review covers all 23 entries in the initial registry; that registry remains a candidate inventory and CI fixture until topology decisions are implemented.

| Candidate | Proposed boundary | Rationale |
|---|---|---|
| taxi | Independent business | Ride lifecycle, dispatch, pricing |
| delivery | Independent business | Shipment lifecycle and fulfillment |
| food | Independent business | Restaurant ordering |
| groceries | Independent business | Grocery inventory and fulfillment |
| shopping | Independent business | Retail commerce |
| home-services | Independent business | Quotes, bookings, work completion |
| health | Independent business | Health bookings and restricted data |
| beauty | Independent business | Salon bookings |
| education | Independent business | Courses and enrollment |
| events | Independent business | Ticketing and attendance |
| leisure | Independent business | Leisure reservations |
| auto | Independent business | Vehicle services |
| flowers-gifts | Independent business | Gift commerce |
| identity | Shared platform capability | Prefer established OIDC provider; resource authorization stays local |
| geography | Platform reference-data module initially | Countries/cities and codes; each business owns its coverage and zones |
| organizations | Platform boundary candidate | Shared organization identifiers and membership; business-specific partner records stay local |
| payments | Independent platform boundary | Payment orchestration and reconciliation; regulated provider integration, no assumed wallet |
| notifications | Shared asynchronous capability | Delivery adapters and preferences; separate worker when justified |
| media | Shared storage capability | Object storage and scoped access; custom service only if required |
| feature-flags | Configuration capability | Evaluate established flag tooling; product availability owned by each business; no mandatory synchronous lookup |
| audit | Cross-cutting capability | Each owner emits durable audit events; central collection is not a synchronous dependency |
| maps | Independent external platform | zangar-maps; routing/geocoding contracts |
| gateway | Infrastructure edge | Routing and rate limiting; no business data |

## Decision rules
Business domains remain independently deployable even if they reuse protocols or infrastructure. Do not create a shared commerce database or mandatory shared business library. Platform modules must have explicit ownership, contracts and extraction criteria. Prefer established infrastructure over bespoke clones. Extract a platform service only for demonstrated ownership, security, scaling, reliability or release needs. Shared physical infrastructure remains a shared failure domain.

## Pilot treatment
Geography and Feature Flags are disposable technical pilots, not approved production service boundaries. Preserve them and the database fixture to validate build and isolation mechanics. Do not expand their business functionality or migrate them to production. No production dependency on either pilot.

## Follow-up
Record product scope and ownership, choose first real business vertical for foundation acceptance (not a launch commitment), design identity and organization contracts, and verify CI before production implementation. Update the machine-readable registry and validators together when topology is finalized.
