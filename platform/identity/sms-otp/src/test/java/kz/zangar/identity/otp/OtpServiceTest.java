package kz.zangar.identity.otp;

import static org.junit.jupiter.api.Assertions.*;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class OtpServiceTest {
    static final String PHONE = "+77011234567";
    MutableClock clock;
    MemoryStore store;
    List<String> sent;
    OtpService svc;
    OtpConfig cfg = OtpConfig.defaults();
    boolean smsFails;

    @BeforeEach void setUp() {
        clock = new MutableClock();
        store = new MemoryStore(clock);
        sent = new CopyOnWriteArrayList<>();
        smsFails = false;
        svc = new OtpService(store, new SmsProvider() {
            public String id() { return "t"; }
            public void send(String to, String text) throws SmsException {
                if (smsFails) throw new SmsException("down", null);
                sent.add(text);
            }
        }, new OtpService.Hasher("0123456789abcdef0123456789abcdef".getBytes()), clock);
    }

    String lastCode() { return sent.get(sent.size() - 1).replaceAll(".*?(\\d{6}).*", "$1"); }

    @Test void codeHasConfiguredLengthAndDefaultsMatchOwnerSettings() {
        assertEquals(6, cfg.length()); assertEquals(120, cfg.ttlSeconds()); assertEquals(60, cfg.resendCooldownSeconds()); assertEquals(5, cfg.maxAttempts());
        assertEquals(OtpService.SendResult.SENT, svc.issue(PHONE, "1.1.1.1", cfg, true, OtpMessages.Language.EN));
        assertTrue(lastCode().matches("\\d{6}"));
    }

    @Test void codeIsNeverStoredInPlainTextAndKeysHoldNoPhone() {
        svc.issue(PHONE, "1.1.1.1", cfg, true, OtpMessages.Language.EN);
        String code = lastCode();
        String dump = store.dump();
        assertFalse(dump.contains(code), "plain code in store");
        assertFalse(dump.contains("7011234567"), "phone in store keys/values");
        assertFalse(dump.contains("1.1.1.1"), "ip in store keys/values");
    }

    @Test void validCodeWorksOnceThenReplayFails() {
        svc.issue(PHONE, "ip", cfg, true, OtpMessages.Language.EN);
        String c = lastCode();
        assertEquals(OtpService.VerifyResult.OK, svc.verify(PHONE, c, cfg));
        assertEquals(OtpService.VerifyResult.EXPIRED_OR_MISSING, svc.verify(PHONE, c, cfg), "replay must fail");
    }

    @Test void expiredCodeIsRejected() {
        svc.issue(PHONE, "ip", cfg, true, OtpMessages.Language.EN);
        String c = lastCode();
        clock.advanceSeconds(121);
        assertEquals(OtpService.VerifyResult.EXPIRED_OR_MISSING, svc.verify(PHONE, c, cfg));
    }

    @Test void bruteForceKillsTheCodeAfterMaxAttempts() {
        svc.issue(PHONE, "ip", cfg, true, OtpMessages.Language.EN);
        String right = lastCode();
        String wrong = right.equals("000000") ? "000001" : "000000";
        for (int i = 0; i < 4; i++) assertEquals(OtpService.VerifyResult.INVALID, svc.verify(PHONE, wrong, cfg));
        assertEquals(OtpService.VerifyResult.TOO_MANY_ATTEMPTS, svc.verify(PHONE, wrong, cfg));
        assertEquals(OtpService.VerifyResult.EXPIRED_OR_MISSING, svc.verify(PHONE, right, cfg), "even the right code is dead after the limit");
    }

    @Test void malformedInputCountsAsAnAttemptAndNeverMatches() {
        svc.issue(PHONE, "ip", cfg, true, OtpMessages.Language.EN);
        assertEquals(OtpService.VerifyResult.INVALID, svc.verify(PHONE, "12ab56", cfg));
        assertEquals(OtpService.VerifyResult.INVALID, svc.verify(PHONE, null, cfg));
    }

    @Test void resendRespectsCooldownAndInvalidatesThePreviousCode() {
        assertEquals(OtpService.SendResult.SENT, svc.issue(PHONE, "ip", cfg, true, OtpMessages.Language.EN));
        String first = lastCode();
        assertEquals(OtpService.SendResult.COOLDOWN, svc.issue(PHONE, "ip", cfg, true, OtpMessages.Language.EN));
        clock.advanceSeconds(61);
        assertEquals(OtpService.SendResult.SENT, svc.issue(PHONE, "ip", cfg, true, OtpMessages.Language.EN));
        String second = lastCode();
        if (!first.equals(second)) assertEquals(OtpService.VerifyResult.INVALID, svc.verify(PHONE, first, cfg), "old code must be invalid");
        assertEquals(OtpService.VerifyResult.OK, svc.verify(PHONE, second, cfg));
    }

    @Test void perPhoneHourlyLimitStopsSmsBombing() {
        OtpConfig c = new OtpConfig(6, 120, 0, 5, 3, 1000, true, "7");
        for (int i = 0; i < 3; i++) assertEquals(OtpService.SendResult.SENT, svc.issue(PHONE, "ip" + i, c, true, OtpMessages.Language.EN));
        assertEquals(OtpService.SendResult.RATE_LIMITED, svc.issue(PHONE, "ipX", c, true, OtpMessages.Language.EN));
        assertEquals(3, sent.size(), "no SMS may be sent past the limit");
        clock.advanceSeconds(3601);
        assertEquals(OtpService.SendResult.SENT, svc.issue(PHONE, "ip", c, true, OtpMessages.Language.EN));
    }

    @Test void perIpHourlyLimitStopsAnEnumerationSweep() {
        OtpConfig c = new OtpConfig(6, 120, 0, 5, 50, 4, true, "7");
        int ok = 0, limited = 0;
        for (int i = 0; i < 10; i++) {
            OtpService.SendResult r = svc.issue("+7701000" + String.format("%04d", i), "6.6.6.6", c, true, OtpMessages.Language.EN);
            if (r == OtpService.SendResult.SENT) ok++; else if (r == OtpService.SendResult.RATE_LIMITED) limited++;
        }
        assertEquals(4, ok); assertEquals(6, limited);
    }

    @Test void refusedByTheAddressLimitLeavesTheNumbersCooldownAndQuotaUntouched() {
        OtpConfig c = new OtpConfig(6, 120, 60, 5, 2, 1, true, "7");
        assertEquals(OtpService.SendResult.SENT, svc.issue("+77010000001", "6.6.6.6", c, true, OtpMessages.Language.EN));
        for (int i = 0; i < 3; i++) {
            assertEquals(OtpService.SendResult.RATE_LIMITED, svc.issue(PHONE, "6.6.6.6", c, true, OtpMessages.Language.EN));
        }
        assertEquals(OtpService.SendResult.SENT, svc.issue(PHONE, "1.1.1.1", c, true, OtpMessages.Language.EN), "no cooldown left behind");
        clock.advanceSeconds(61);
        assertEquals(OtpService.SendResult.SENT, svc.issue(PHONE, "2.2.2.2", c, true, OtpMessages.Language.EN), "full hourly quota");
    }

    @Test void concurrentVerificationOfTheRightCodeSucceedsExactlyOnce() throws Exception {
        svc.issue(PHONE, "ip", cfg, true, OtpMessages.Language.EN);
        String c = lastCode();
        ExecutorService pool = Executors.newFixedThreadPool(64);
        CyclicBarrier gate = new CyclicBarrier(64);
        List<Future<OtpService.VerifyResult>> fs = new ArrayList<>();
        for (int i = 0; i < 64; i++) fs.add(pool.submit(() -> { gate.await(); return svc.verify(PHONE, c, cfg); }));
        int ok = 0;
        for (var f : fs) if (f.get() == OtpService.VerifyResult.OK) ok++;
        pool.shutdown();
        assertEquals(1, ok, "a code must be usable exactly once even under parallel requests");
    }

    @Test void parallelGuessingCannotExceedTheAttemptBudget() throws Exception {
        svc.issue(PHONE, "ip", cfg, true, OtpMessages.Language.EN);
        String right = lastCode();
        ExecutorService pool = Executors.newFixedThreadPool(200);
        CyclicBarrier gate = new CyclicBarrier(200);
        AtomicInteger evaluated = new AtomicInteger();
        List<Future<?>> fs = new ArrayList<>();
        for (int i = 0; i < 200; i++) {
            final String guess = String.format("%06d", (Integer.parseInt(right) + 1 + i) % 1_000_000);
            fs.add(pool.submit(() -> {
                gate.await();
                var r = svc.verify(PHONE, guess, cfg);
                if (r == OtpService.VerifyResult.INVALID || r == OtpService.VerifyResult.TOO_MANY_ATTEMPTS) evaluated.incrementAndGet();
                return r;
            }));
        }
        for (var f : fs) f.get();
        pool.shutdown();
        assertTrue(evaluated.get() <= cfg.maxAttempts(), "guesses evaluated: " + evaluated.get());
    }

    @Test void deliveryFailureFailsClosedAndLeavesNoUsableCode() {
        smsFails = true;
        assertEquals(OtpService.SendResult.DELIVERY_FAILED, svc.issue(PHONE, "ip", cfg, true, OtpMessages.Language.EN));
        assertEquals(OtpService.VerifyResult.EXPIRED_OR_MISSING, svc.verify(PHONE, "123456", cfg));
    }

    @Test void decoyRecordIsIndistinguishableButNeverSendsOrMatches() {
        assertEquals(OtpService.SendResult.SENT, svc.issue(PHONE, "ip", cfg, false, OtpMessages.Language.EN));
        assertTrue(sent.isEmpty(), "unknown numbers must not receive SMS");
        for (int i = 0; i < 1000; i += 7) assertNotEquals(OtpService.VerifyResult.OK, svc.verify(PHONE, String.format("%06d", i), cfg));
    }

    @Test void configIsBoundedAndParsedSafely() {
        OtpConfig c = OtpConfig.from(java.util.Map.of("otp.length", "99", "otp.ttl", "abc", "otp.max.attempts", "0", "otp.allow.registration", "false"));
        assertEquals(10, c.length()); assertEquals(120, c.ttlSeconds()); assertEquals(1, c.maxAttempts()); assertFalse(c.allowRegistration());
    }

    @Test void phoneNormalization() {
        assertEquals("+77011234567", PhoneNumbers.normalize("8 (701) 123-45-67", "7"));
        assertEquals("+77011234567", PhoneNumbers.normalize("+7 701 123 45 67", "7"));
        assertEquals("+77011234567", PhoneNumbers.normalize("7011234567", "7"));
        assertEquals("+77011234567", PhoneNumbers.normalize("007 701 123 4567", "7"));
        assertEquals("+998901234567", PhoneNumbers.normalize("+998 90 123 45 67", "7"));
        for (String bad : new String[]{null, "", "abc", "+0123456789", "123", "+7701123456789012345", "+7 701; DROP", "8".repeat(40)})
            assertNull(PhoneNumbers.normalize(bad, "7"), String.valueOf(bad));
        assertFalse(PhoneNumbers.mask("+77011234567").contains("7011234"));
    }

    @Test void fakeProviderIsRejectedOutsideLocalDevTest() {
        assertDoesNotThrow(() -> SmsProviders.validate("local", "fake", null));
        assertDoesNotThrow(() -> SmsProviders.validate("dev", "fake", null));
        assertDoesNotThrow(() -> SmsProviders.validate("test", "fake", null));
        for (String env : new String[]{"prod", "production", "", null, "staging", "PROD "})
            assertThrows(IllegalStateException.class, () -> SmsProviders.validate(env, "fake", null), String.valueOf(env));
        assertThrows(IllegalStateException.class, () -> SmsProviders.validate("dev", "fake", "123456"), "fixed-code bypass must never start");
        assertThrows(IllegalStateException.class, () -> SmsProviders.validate("dev", "real-gateway", null));
        assertFalse(SmsProviders.fakeAllowed("prod", "fake"));
    }

    @Test void pepperMustBeStrong() {
        assertThrows(IllegalArgumentException.class, () -> new OtpService.Hasher(new byte[8]));
    }
}
