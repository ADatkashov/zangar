# Generative AI providers

One provider answers per environment (OpenAI, Anthropic or Gemini); otherwise the offline mock does. There is no silent fallback
from a live provider to the mock. Every call of the campaign assistant and the AI Tower goes through `AiGateway`, so its input
limit, retries and circuit breaker apply.

## Extra settings
| Variable | Default |
|---|---|
| `ZANGAR_AI_MAX_OUTPUT_TOKENS` | 4000 |
| `ZANGAR_AI_TIMEOUT` | PT60S |

## Gates, all of them
- Flag `marketing.ai`. **It is forced off in PROD** (unchanged); lifting that is a separate owner decision.
- Monthly limit `monthlyLimitMicroUsd` in Control AI settings. **0 (default) refuses every paid call.**
- Before each call, including retries, the worst case (one token per character of input plus the maximum output) is reserved in
  `mkt_provider_usage`; it is corrected to the real usage, returned on a plain 4xx and kept when the outcome is unknown.
- Phone numbers, e-mail addresses and key-like strings are removed from the user text before it leaves the service. This is a
  pattern filter, not a guarantee: names and addresses in a brief are sent as written. Legal review of the data transfer is needed.
- Results stay drafts that need human approval.

Changing provider or model needs a restart. The tests use a local stub only; no test makes a paid call.
