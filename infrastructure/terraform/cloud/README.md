# Yandex Cloud Kazakhstan (STAGE/PROD target, ADR-026). Not applied.

`modules/stack` = network, app and identity instance groups, PostgreSQL, buckets, load balancer, Lockbox containers.
`modules/gitlab` = GitLab, runners, registry. Roots: `../environments/kz-{dev,stage,prod,platform}`.

Checks (no credentials): `terraform validate` in each root, `terraform test` in `modules/{stack,network,postgres,gitlab}`.
A plan needs `owner_approved_spend=true` and real credentials; no workflow plans or applies these roots.
