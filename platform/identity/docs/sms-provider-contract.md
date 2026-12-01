# SMS provider contract (no real provider connected)

Implement `kz.zangar.identity.otp.SmsProvider`: `id()`, `send(e164, text)` (throw `SmsException` on failure: the caller fails closed and removes the code). Rules: never log the text or the number; use timeouts and bounded retries; idempotency per send; delivery receipts are optional; credentials only from the secret store. Register the provider id in `SmsProviders.validate` (it currently accepts only `fake` and rejects everything else at startup). A comparison of Kazakhstan providers and the owner's choice are tracked in NEXT_TASK.md.
