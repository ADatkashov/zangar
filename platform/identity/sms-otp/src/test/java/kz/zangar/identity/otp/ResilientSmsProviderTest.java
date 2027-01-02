package kz.zangar.identity.otp;

import static org.junit.jupiter.api.Assertions.*;
import java.util.*;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class ResilientSmsProviderTest {
    /** Scripted provider: each call pops the next behaviour. */
    static final class Scripted implements SmsProvider {
        final Deque<String> script = new ArrayDeque<>();
        final AtomicInteger calls = new AtomicInteger();
        final Set<String> seenKeys = new HashSet<>();
        boolean idempotent;
        public String id() { return "scripted"; }
        public boolean idempotent() { return idempotent; }
        public void send(String t, String x) { }
        @Override public String submit(String key, String to, String text) throws SmsException {
            calls.incrementAndGet();
            String b = script.isEmpty() ? "ok" : script.poll();
            switch (b) {
                case "ok": seenKeys.add(key); return "m-" + key;
                case "retryable": throw new SmsException("503", null, true);
                case "fatal": throw new SmsException("bad", null, false);
                case "hang": try { Thread.sleep(5000); } catch (InterruptedException e) { Thread.currentThread().interrupt(); } return "late";
                default: throw new IllegalStateException(b);
            }
        }
    }

    MutableClock clock; MemoryStore store; Scripted inner; List<String> events; OtpService.Hasher h;

    @BeforeEach void setUp() {
        clock = new MutableClock(); store = new MemoryStore(clock); inner = new Scripted(); events = new ArrayList<>();
        h = new OtpService.Hasher("0123456789abcdef0123456789abcdef".getBytes());
    }

    ResilientSmsProvider p(ResilientSmsProvider.Policy pol) {
        return new ResilientSmsProvider(inner, store, h::id, clock, pol, (prov, o) -> events.add(o));
    }
    ResilientSmsProvider.Policy pol(int perHour, int perPrefix, long timeout, int attempts, int breaker) {
        return new ResilientSmsProvider.Policy(Set.of("+7"), perHour, perPrefix, timeout, attempts, 1, breaker, 30_000, 120);
    }

    @Test void repeatedIdenticalRequestSendsOnlyOneSms() throws Exception {
        var s = p(pol(100, 100, 1000, 3, 5));
        s.send("+70000000001", "ZANGAR: 111111"); s.send("+70000000001", "ZANGAR: 111111");
        assertEquals(1, inner.calls.get());
        assertTrue(events.contains("duplicate_suppressed"));
    }

    @Test void destinationOutsideAllowListIsRejectedBeforeAnySpend() {
        var s = p(pol(100, 100, 1000, 3, 5));
        assertThrows(SmsProvider.SmsException.class, () -> s.send("+998901234567", "ZANGAR: 1"));
        assertEquals(0, inner.calls.get());
        assertTrue(events.contains("rejected_destination"));
    }

    @Test void globalHourlyBudgetStopsSmsPumpingAndResetsNextHour() throws Exception {
        var s = p(pol(3, 100, 1000, 1, 5));
        for (int i = 0; i < 3; i++) s.send("+7000000000" + i, "ZANGAR: " + i);
        assertThrows(SmsProvider.SmsException.class, () -> s.send("+70000000009", "ZANGAR: 9"));
        assertEquals(3, inner.calls.get());
        clock.advanceSeconds(3600);
        s.send("+70000000009", "ZANGAR: 9");
        assertEquals(4, inner.calls.get());
    }

    @Test void perPrefixBudgetLimitsOneDestinationRange() throws Exception {
        var s = p(pol(100, 2, 1000, 1, 5));
        s.send("+70000000001", "a"); s.send("+70000000002", "b");
        assertThrows(SmsProvider.SmsException.class, () -> s.send("+70000000003", "c"));
    }

    @Test void retriesOnlyWhenProviderProvesNotAccepted() throws Exception {
        var s = p(pol(100, 100, 1000, 3, 5));
        inner.script.add("retryable"); inner.script.add("retryable");
        s.send("+70000000001", "x");
        assertEquals(3, inner.calls.get());
        inner.script.add("fatal");
        assertThrows(SmsProvider.SmsException.class, () -> s.send("+70000000002", "y"));
        assertEquals(4, inner.calls.get());   // fatal: no retry
    }

    @Test void timeoutIsNotRetriedWithoutProviderIdempotencyAndFailsClosed() {
        var s = p(pol(100, 100, 50, 3, 5));
        inner.script.add("hang");
        assertThrows(SmsProvider.SmsException.class, () -> s.send("+70000000001", "x"));
        assertEquals(1, inner.calls.get());
        assertTrue(events.contains("timeout"));
    }

    @Test void timeoutIsRetriedWhenProviderDeduplicatesByKey() throws Exception {
        inner.idempotent = true;
        var s = p(pol(100, 100, 50, 3, 5));
        inner.script.add("hang");
        s.send("+70000000001", "x");
        assertEquals(2, inner.calls.get());
        assertEquals(1, inner.seenKeys.size());
    }

    @Test void failedSendCanBeRetriedLaterBecauseMarkerIsRemoved() throws Exception {
        var s = p(pol(100, 100, 1000, 1, 50));
        inner.script.add("fatal");
        assertThrows(SmsProvider.SmsException.class, () -> s.send("+70000000001", "x"));
        s.send("+70000000001", "x");
        assertEquals(2, inner.calls.get());
    }

    @Test void circuitOpensAfterConsecutiveFailuresThenHalfOpenProbeCloses() throws Exception {
        var s = p(pol(1000, 1000, 1000, 1, 3));
        for (int i = 0; i < 3; i++) { inner.script.add("fatal"); int n = i; assertThrows(SmsProvider.SmsException.class, () -> s.send("+7000000010" + n, "x")); }
        int before = inner.calls.get();
        assertThrows(SmsProvider.SmsException.class, () -> s.send("+70000000199", "x"));
        assertEquals(before, inner.calls.get());          // open: provider not called
        assertTrue(events.contains("circuit_open"));
        clock.advanceSeconds(31);
        s.send("+70000000198", "x");                       // half-open probe succeeds
        s.send("+70000000197", "x");                       // closed again
        assertEquals(before + 2, inner.calls.get());
    }

    @Test void neverExposesNumberOrCodeInStoreKeysOrEvents() throws Exception {
        var s = p(pol(100, 100, 1000, 1, 5));
        s.send("+70000000001", "ZANGAR: 424242");
        String dump = store.dump() + events;
        assertFalse(dump.contains("70000000001") || dump.contains("424242"), dump);
    }

    @Test void policyFromEnvIsBoundedAndKeepsProtectionWhenMisconfigured() {
        var p = ResilientSmsProvider.Policy.fromEnv(k -> switch (k) {
            case "ZANGAR_SMS_MAX_PER_HOUR" -> "-5";
            case "ZANGAR_SMS_MAX_PER_PREFIX_HOUR" -> "garbage";
            case "ZANGAR_SMS_ALLOWED_PREFIXES" -> "+7, +996";
            default -> null; });
        assertEquals(1, p.maxPerHour());                    // clamped to the minimum, never 0/negative = never "unlimited"
        assertEquals(150, p.maxPerPrefixPerHour());         // unparsable -> safe default
        assertEquals(Set.of("+7", "+996"), p.allowedPrefixes());
        assertEquals(Set.of("+7"), ResilientSmsProvider.Policy.fromEnv(k -> null).allowedPrefixes());
    }

    @Test void metricsRecordFixedLabelsOnly() {
        OtpMetrics.SMS.record("scripted", "sent");
        OtpMetrics.request(OtpService.SendResult.SENT);
        OtpMetrics.verification(OtpService.VerifyResult.INVALID);
        var names = io.micrometer.core.instrument.Metrics.globalRegistry.getMeters().stream()
                .filter(m -> m.getId().getName().startsWith("zangar_")).toList();
        assertFalse(names.isEmpty());
        for (var m : names) m.getId().getTags().forEach(t -> assertTrue(t.getValue().matches("[a-z_]+"), t.getValue()));
    }

    @Test void interruptedProbeDoesNotLeaveTheCircuitOpenForGood() throws Exception {
        var s = p(pol(100, 100, 5000, 1, 1));
        inner.script.add("retryable");
        assertThrows(SmsProvider.SmsException.class, () -> s.send("+70000000001", "a"));   // opens the circuit
        clock.advanceSeconds(31);
        inner.script.add("hang");
        Thread.currentThread().interrupt();                                                // the half-open probe is interrupted
        assertThrows(SmsProvider.SmsException.class, () -> s.send("+70000000001", "b"));
        assertTrue(Thread.interrupted());
        s.send("+70000000001", "c");                                                       // the next probe is admitted
        assertEquals("sent", events.get(events.size() - 1));
    }
}
