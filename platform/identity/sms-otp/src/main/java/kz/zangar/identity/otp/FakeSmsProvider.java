package kz.zangar.identity.otp;

import java.util.Map;

/**
 * LOCAL/DEV/TEST only (enforced by {@link SmsProviders}). Keeps the last message per number in the shared store for 5 minutes so
 * that automated tests can read it through the admin-protected test endpoint. It never logs, never exposes metrics and has no
 * public API: the message text is only reachable by {@link TestSmsResourceProvider} after an admin bearer token check.
 */
public final class FakeSmsProvider implements SmsProvider {
    static final String KEY_PREFIX = "zangar-fake-sms:";
    private final AtomicStore store;
    private final OtpService.Hasher ids;

    public FakeSmsProvider(AtomicStore store, OtpService.Hasher ids) {
        this.store = store;
        this.ids = ids;
    }

    @Override public String id() { return "fake"; }

    @Override public void send(String e164, String text) {
        store.put(KEY_PREFIX + ids.id(e164), 300, Map.of("text", text, "to", e164));
    }

    public Map<String, String> last(String e164) {
        return store.get(KEY_PREFIX + ids.id(e164));
    }
}
