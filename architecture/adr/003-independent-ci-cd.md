# ADR-003: Independent CI/CD

Status: Proposed
Date: 2026-12-01

Context: Unrelated changes must not trigger unrelated builds or deployments.

Decision: Maintain an explicit component dependency graph; detect changed paths and transitive affected consumers. Unknown paths fail closed or trigger broader validation. Use reusable workflows with per-component jobs, immutable artifact digests, independent environment locks and deployment permissions. A stable required gate checks expected job results, not merely workflow success. Full regression runs separately; critical compatibility and security checks remain mandatory.

Alternatives: Always build all components is simple but slow. Independent repositories provide isolation but increase early coordination.

Consequences: Shared changes can legitimately require broader tests. A shared change must not automatically redeploy unrelated services. Database changes must preserve rollback compatibility.

Verification: Taxi-only changes do not build or deploy Food; shared contract changes test affected consumers; failed mandatory jobs block release; rollback changes only the target service.
