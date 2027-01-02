# Integration: Google Gemini

Status: adapter written without access to an account and verified only against a local stub. Endpoint, fields and API version must be checked against the vendor's current documentation before the first real call.

`generateContent`; thinking tokens are counted as output.

| Variable | Meaning |
|---|---|
| `ZANGAR_AI_ENABLED` | `true` |
| `ZANGAR_AI_PROVIDER` | `gemini` |
| `ZANGAR_GEMINI_API_KEY` | secret |
| `ZANGAR_AI_MODEL` | model id from the vendor, no default |
| `ZANGAR_AI_INPUT_MICRO_USD_PER_MTOK` | current input price, micro-USD per million tokens, required |
| `ZANGAR_AI_OUTPUT_MICRO_USD_PER_MTOK` | current output price, required |
| `ZANGAR_GEMINI_BASE_URL` | default `https://generativelanguage.googleapis.com/v1beta` |

Common rules, budget gate and limits: [INTEGRATION_AI.md](INTEGRATION_AI.md).
