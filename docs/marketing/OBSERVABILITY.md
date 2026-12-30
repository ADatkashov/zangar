# Marketing metrics

Micrometer counters of Home Services, scraped from `/actuator/prometheus`. Tag values are fixed sets from code: no subject, id,
campaign, city or text. Counters are per instance and restart at zero.

| Prometheus name | Tags | Counts |
|---|---|---|
| `zangar_marketing_automation_runs_total` | `result`: completed, failed | runs of one enabled scenario (failed: the run itself threw) |
| `zangar_marketing_automation_jobs_total` | `outcome`: sent, task, skipped, deferred, failed, dead | job results; `dead` is a new dead letter |
| `zangar_marketing_message_dry_runs_total` | `channel`, `result`: ready, blocked | message provider dry runs (ad dry runs are not counted) |
| `zangar_marketing_ai_agent_tasks_total` | `agent`, `status` | stored agent tasks |
| `zangar_marketing_ai_agent_reviews_total` | `agent`, `decision` | human verdicts on drafts |
| `zangar_marketing_spend_gate_refusals_total` | `reason` (first blocker code) | refused launches and resumes, also from the scheduler |

## Alert suggestions
Not added to `monitoring/alerts.yml` and not loaded anywhere: no scraper is deployed for Home Services. Thresholds are starting
points to tune once there is traffic.

| Alert | Expression | Severity |
|---|---|---|
| New dead letter | `increase(zangar_marketing_automation_jobs_total{outcome="dead"}[15m]) > 0` | warning |
| Automation runs fail | `increase(zangar_marketing_automation_runs_total{result="failed"}[15m]) > 2` | warning |
| Delivery mostly fails | `increase(zangar_marketing_automation_jobs_total{outcome="failed"}[30m]) > 20` | warning |
| Agent tasks fail | `increase(zangar_marketing_ai_agent_tasks_total{status="FAILED"}[30m]) > 3` | info |
| Repeated spend-gate refusals | `increase(zangar_marketing_spend_gate_refusals_total[1h]) > 10` | info: someone keeps trying to start paid spend |

A missing-runs alert needs the automation flag state too (the flag and worker are off by default), so none is suggested.
