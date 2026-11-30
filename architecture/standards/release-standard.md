# Independent release standard

Service Package is a manual packaging workflow, not a production deployment. It builds exactly one registered service using its own Docker context, smoke-tests the container and exports an image archive, checksum and image ID. The archive checksum is not an OCI registry manifest digest.

Future release workflows must publish to a scoped registry repository and record the immutable registry digest, source SHA, contract versions and migration compatibility. Deployment selects one service and environment, uses a service/environment concurrency lock and least-privilege credentials. Rollback selects the previous verified digest of that service only; database rollback is not automatic and requires expand-contract compatibility. Record readiness and deployment outcomes. No implicit deployment of consumers.

Acceptance: package both pilots separately; deploy both; release one; verify the other retains its digest and remains healthy; roll back the first; repeat with the other unavailable. Production credentials and paid infrastructure require separate authorization.
