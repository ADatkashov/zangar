# Domain boundaries — approved target
Authority: MASTER_STRATEGY.md, 2026-12-01. Target, not implemented topology.
| Backend | Owned products and domain |
|---|---|
| taxi | Taxi: trips, dispatch, fares |
| delivery | Delivery: shipments and fulfillment |
| food | Food: restaurant menus and orders |
| commerce | Shopping, Groceries, Flowers & Gifts: retail catalog, inventory, fulfillment and returns; separate internal modules |
| home-services | Home Services: quotes, appointments, work and disputes |
| beauty | Beauty: salon appointments |
| education | Education: courses and enrollment |
| auto | Auto: vehicles and service work |
| health | Health: restricted bookings and data |
| entertainment | Events and Leisure: ticketing, attendance and reservations; separate internal modules |

Each backend owns its database, migrations, release, rollback and contracts. No universal order, booking or catalog. Commerce and Entertainment are internally modular; extraction requires an approved ADR and evidence.
## Platform capabilities
Identity: established OIDC, local resource authorization. Geography: reference data, local coverage ownership. Organizations: shared identifiers and membership, local partner records. Payments: provider orchestration and reconciliation, no own processing. Notifications: asynchronous adapters. Media: object storage and scoped access. Flags: feature-flags platform service (ADR-023), fail-closed evaluation. Audit: durable domain events. Maps: external project/provider contract. Gateway: edge infrastructure when needed. Search: local PostgreSQL initially. No standalone service is implied by a capability name.
## CI fixtures
Geography remains a disposable pilot, explicitly marked scope: fixture. Production dependencies on fixtures are forbidden. Feature Flags graduated to a production platform service (ADR-023); its first declared consumer is Beauty, through the versioned HTTP contract in `services/feature-flags/api/openapi.yaml`. Actual platform dependencies are added with contracts, not speculative synchronous calls.
## Next
Verify foundation and choose first real business vertical for technical acceptance, not commercial launch. See NEXT_TASK.md.
