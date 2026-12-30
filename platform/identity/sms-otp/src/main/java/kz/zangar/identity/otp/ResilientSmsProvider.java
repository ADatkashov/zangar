package kz.zangar.identity.otp;

import java.time.Clock;
import java.util.Set;
import java.util.concurrent.*;
import java.util.function.UnaryOperator;

/**
 * Production wrapper around any {@link SmsProvider}: destination allow-list and spend limits (SMS pumping / cost control),
 * duplicate suppression, timeout, bounded retry, circuit breaker. Fails closed: any refusal throws {@link SmsProvider.SmsException}
 * and {@link OtpService} removes the freshly issued code.
 */
public final class ResilientSmsProvider implements SmsProvider {
    public record Policy(Set<String> allowedPrefixes, int maxPerHour, int maxPerPrefixPerHour, long timeoutMillis, int maxAttempts,
                         long backoffMillis, int breakerFailures, long breakerOpenMillis, long duplicateWindowSeconds) {
        public static Policy defaults() {
            return new Policy(Set.of("+7"), 200, 150, 5000, 3, 200, 5, 30_000, 120);
        }

        /** Spend and destination limits are configuration (ZANGAR_SMS_*), bounded so a typo cannot disable protection. */
        public static Policy fromEnv(java.util.function.Function<String, String> env) {
            Policy d = defaults();
            Set<String> prefixes = d.allowedPrefixes();
            String pf = env.apply("ZANGAR_SMS_ALLOWED_PREFIXES");
            if (pf != null && !pf.isBlank()) prefixes = Set.of(pf.split("\\s*,\\s*"));
            return new Policy(prefixes, bounded(env.apply("ZANGAR_SMS_MAX_PER_HOUR"), d.maxPerHour(), 1, 10_000),
                    bounded(env.apply("ZANGAR_SMS_MAX_PER_PREFIX_HOUR"), d.maxPerPrefixPerHour(), 1, 10_000),
                    d.timeoutMillis(), d.maxAttempts(), d.backoffMillis(), d.breakerFailures(), d.breakerOpenMillis(), d.duplicateWindowSeconds());
        }

        private static int bounded(String v, int def, int min, int max) {
            try { return v == null ? def : Math.max(min, Math.min(max, Integer.parseInt(v.strip()))); } catch (NumberFormatException e) { return def; }
        }
    }

    private final SmsProvider delegate;
    private final AtomicStore store;
    private final UnaryOperator<String> opaqueId;   // keyed hash (OtpService.Hasher::id): the store never sees a number
    private final Clock clock;
    private final Policy p;
    private final SmsObserver obs;
    /** Process-wide state (one circuit and one thread pool per Keycloak node), shared by the per-request provider instances. */
    public static final class Shared {
        final ExecutorService pool = Executors.newCachedThreadPool(r -> { Thread t = new Thread(r, "sms-send"); t.setDaemon(true); return t; });
        int consecutiveFailures;
        long openUntil;
        boolean probing;
    }

    private final Shared sh;

    public ResilientSmsProvider(SmsProvider delegate, AtomicStore store, UnaryOperator<String> opaqueId, Clock clock, Policy p, SmsObserver obs) {
        this(delegate, store, opaqueId, clock, p, obs, new Shared());
    }

    public ResilientSmsProvider(SmsProvider delegate, AtomicStore store, UnaryOperator<String> opaqueId, Clock clock, Policy p, SmsObserver obs, Shared shared) {
        this.delegate = delegate; this.store = store; this.opaqueId = opaqueId; this.clock = clock; this.p = p; this.obs = obs == null ? SmsObserver.NOOP : obs; this.sh = shared;
    }

    @Override public String id() { return delegate.id(); }
    @Override public boolean idempotent() { return delegate.idempotent(); }
    @Override public DeliveryStatus status(String messageId) { return delegate.status(messageId); }

    @Override public void send(String e164, String text) throws SmsException { submit(opaqueId.apply(e164 + "|" + text), e164, text); }

    @Override public String submit(String key, String e164, String text) throws SmsException {
        if (p.allowedPrefixes().stream().noneMatch(e164::startsWith)) { obs.record(id(), "rejected_destination"); throw new SmsException("destination not allowed", null); }
        String idem = "sms-idem:" + key;
        if (!store.putIfAbsent(idem, p.duplicateWindowSeconds())) { obs.record(id(), "duplicate_suppressed"); return key; }   // repeated request: no second SMS
        try {
            if (!budget("all", p.maxPerHour()) || !budget("pfx:" + prefix(e164), p.maxPerPrefixPerHour())) {
                obs.record(id(), "rate_limited_budget");
                throw new SmsException("spend limit reached", null);
            }
            boolean probe = admit();
            String messageId;
            try {
                messageId = attempts(key, e164, text);
                ok();
            } finally {
                // An interrupted send records neither success nor failure; without this the half-open circuit never probes again.
                if (probe) release();
            }
            obs.record(id(), "sent");
            return messageId;
        } catch (SmsException e) {
            store.take(idem);   // the send did not happen (or is not provable): allow a deliberate later retry
            throw e;
        }
    }

    private String attempts(String key, String e164, String text) throws SmsException {
        SmsException last = null;
        for (int i = 1; i <= p.maxAttempts(); i++) {
            try {
                Future<String> f = sh.pool.submit(() -> delegate.submit(key, e164, text));
                try {
                    return f.get(p.timeoutMillis(), TimeUnit.MILLISECONDS);
                } catch (TimeoutException t) {
                    f.cancel(true);
                    obs.record(id(), "timeout");
                    // A timeout is ambiguous (the provider may have accepted): retry only if the provider deduplicates by key.
                    last = new SmsException("provider timeout", t, delegate.idempotent());
                } catch (ExecutionException x) {
                    last = x.getCause() instanceof SmsException se ? se : new SmsException("provider error", x.getCause());
                } catch (InterruptedException ie) {
                    Thread.currentThread().interrupt();
                    throw new SmsException("interrupted", ie);
                }
            } catch (RejectedExecutionException r) {
                last = new SmsException("sender saturated", r);
            }
            if (!last.retryable() || i == p.maxAttempts()) break;
            obs.record(id(), "retried");
            try { Thread.sleep(p.backoffMillis() * i); } catch (InterruptedException ie) { Thread.currentThread().interrupt(); throw new SmsException("interrupted", ie); }
        }
        fail();
        obs.record(id(), "failed");
        throw last;
    }

    // ---- circuit breaker (per instance: protects this Keycloak node's threads) ----
    private boolean admit() throws SmsException {
        synchronized (sh) {
            long now = clock.millis();
            if (sh.consecutiveFailures >= p.breakerFailures()) {
                if (now < sh.openUntil || sh.probing) { obs.record(id(), "circuit_open"); throw new SmsException("circuit open", null); }
                sh.probing = true;   // half-open: exactly one probe
                return true;
            }
            return false;
        }
    }
    private void release() { synchronized (sh) { sh.probing = false; } }
    private void ok() { synchronized (sh) { sh.consecutiveFailures = 0; sh.probing = false; } }
    private void fail() { synchronized (sh) { sh.consecutiveFailures++; sh.probing = false; if (sh.consecutiveFailures >= p.breakerFailures()) sh.openUntil = clock.millis() + p.breakerOpenMillis(); } }

    // ---- spend limits: hour buckets in the shared store (all Keycloak nodes count together) ----
    private boolean budget(String scope, int limit) {
        long hour = clock.millis() / 3_600_000L;
        for (int i = 0; i < Math.min(limit, 10_000); i++) if (store.putIfAbsent("sms-budget:" + scope + ":" + hour + ":" + i, 3700)) return true;
        return false;
    }
    private static String prefix(String e164) { return e164.length() > 3 ? e164.substring(0, 3) : e164; }
}
