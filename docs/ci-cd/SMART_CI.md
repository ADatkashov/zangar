# Smart CI: what runs for a change

## Mechanism

GitHub path filters decide which workflows start, and the required gate (`scripts/required_ci_workflows.py`)
reads the same filters to decide which must pass. There is no second selector, so "smart" means the filters
are correct. `scripts/ci/graph.py` derives what each path-filtered workflow really reads, and
`tests/test_ci_graph.py` fails when a filter misses something.

Derived from: the workflow's commands and `working-directory`, composite actions, called scripts and their
imports, Dockerfile `COPY` sources, compose build contexts and mounts, pubspec path dependencies (transitive),
relative `../` references (Gradle, Dart tests, Java tests), OpenAPI contracts of the backends an app is built
against, and `architecture/service-registry.yaml` for service pipelines. See [DEPENDENCY_GRAPH.md](DEPENDENCY_GRAPH.md).

Limits: the analysis is static and heuristic. A path built at run time is invisible unless listed in
`graph.DECLARED`; a passing test means no *derived* dependency is missed, not that none exists. Entries in
`graph.EXEMPT` are deliberate and carry a reason.

## Commands

```
python scripts/ci/graph.py check            # inputs not covered by their filter
python scripts/ci/graph.py impact PATH...   # affected workflows; unknown paths select every PR workflow
python scripts/ci/graph.py doc --write docs/ci-cd/DEPENDENCY_GRAPH.md
```

`impact` is an advisory tool with a safe fallback. It does not drive the gate. A new top-level component that no
filter mentions starts only the unfiltered workflows (Architecture Gate, Secret scan) until a filter is added.

## Concurrency

Path-filtered pipelines of backends, packages, images, identity and Terraform use one rule: a newer run of the
same PR cancels the older one; every other run (main, tag, schedule, manual) has its own group, so it is never
cancelled and never replaced while queued (GitHub drops an older *pending* run of a shared group even with
`cancel-in-progress: false`). Deploy and provisioning workflows keep their serialised groups.

Measured 2026-12-08 to 2026-12-29 (run history), PR runs that kept running after a newer commit on the same
branch had started a new run, in workflows changed here:

| Workflow | Runs affected | Overlap minutes |
|---|---|---|
| home-services | 56 | 167 |
| home-services-image | 48 | 57 |
| business-design | 7 | 14 |
| beauty, identity-image, beauty-ops, feature-flags(-image) | 16 | about 18 |

The minutes are an upper bound of what cancellation saves. No push and pull_request runs of the same commit
were duplicated: push triggers are limited to `main`.

## Fan-out changes made

Filters that missed real inputs: package pipelines now run for their transitive dependencies; Beauty Ops for
the whole image build; Home Services for `docs/database/PARTITIONING.md` (read by a test); Home Services and
Beauty for the Feature Flags contract (declared dependency); Identity and Identity Extended for the Spring
template they compile; image and Control Web Identity filters for files they copy or import.

Narrowed: Markdown under a service, the template or `platform/identity` (except `contract/`) no longer starts
builds. Identity, security and contract changes still fan out (asserted in `tests/test_ci_graph.py`).

Replayed over the 53 first-parent changes on main in that window, the added runs are: app-lock +4, maps-launcher,
phone-signin, beauty-api and workspaces +3 each, control-web-identity +2, home-services +1.

## Open items (owned by other streams)

- `control-app.yml` misses `services/home-services/gradlew` and `gradle/wrapper/**` (the web job builds with
  them), `services/feature-flags/api/openapi.yaml`, and `docs/control/captures/ctrl-access-denied-light.png`.
- `ios.yml` lists two contracts but not the Feature Flags one, which Control consumes.
- App and iOS filters are broader than needed: `packages/*/test/**` (keep `zangar_app_lock` and `zangar_chat`
  `test/support/**` for the app pipelines), `apps/<app>/ios/**` in the Android app pipelines, and Markdown in
  `apps/` and `packages/` starting app builds.

Known coverage limit: `zangar_calendar` and `zangar_device` have no tests and no package pipeline.
