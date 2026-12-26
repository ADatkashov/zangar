package kz.zangar.identity.otp;

import static org.junit.jupiter.api.Assertions.*;

import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import org.junit.jupiter.api.Test;

/** The narrow non-production test-number list. It must never become the global OTP bypass that SmsProviders forbids. */
class TestNumbersTest {
    static final String SYN = "+77019990001";
    static final String REAL = "+77011234567";

    OtpService service(TestNumbers tn, List<String> sent) {
        MutableClock clock = new MutableClock();
        return new OtpService(new MemoryStore(clock), new SmsProvider() {
            public String id() { return "t"; }
            public void send(String to, String text) { sent.add(text); }
        }, new OtpService.Hasher("0123456789abcdef0123456789abcdef".getBytes()), clock, tn);
    }

    @Test void listedSyntheticNumberGetsTheFixedCodeAndItWorksOnce() {
        List<String> sent = new CopyOnWriteArrayList<>();
        OtpService s = service(TestNumbers.parse("dev", SYN, "424242"), sent);
        OtpConfig cfg = OtpConfig.defaults();
        assertEquals(OtpService.SendResult.SENT, s.issue(SYN, "ip", cfg, true, OtpMessages.Language.EN));
        assertEquals(OtpService.VerifyResult.OK, s.verify(SYN, "424242", cfg));
        assertEquals(OtpService.VerifyResult.EXPIRED_OR_MISSING, s.verify(SYN, "424242", cfg), "single use even for test numbers");
    }

    @Test void anyOtherNumberKeepsARandomCodeAndTheFixedCodeFails() {
        List<String> sent = new CopyOnWriteArrayList<>();
        OtpService s = service(TestNumbers.parse("dev", SYN, "424242"), sent);
        OtpConfig cfg = OtpConfig.defaults();
        s.issue(REAL, "ip", cfg, true, OtpMessages.Language.EN);
        assertEquals(OtpService.VerifyResult.INVALID, s.verify(REAL, "424242", cfg), "the fixed code must not work for a normal number");
    }

    @Test void attemptLimitStillAppliesToTestNumbers() {
        OtpService s = service(TestNumbers.parse("dev", SYN, "424242"), new CopyOnWriteArrayList<>());
        OtpConfig cfg = OtpConfig.defaults();
        s.issue(SYN, "ip", cfg, true, OtpMessages.Language.EN);
        OtpService.VerifyResult last = null;
        for (int i = 0; i < cfg.maxAttempts(); i++) last = s.verify(SYN, "000000", cfg);
        assertEquals(OtpService.VerifyResult.TOO_MANY_ATTEMPTS, last);
        assertEquals(OtpService.VerifyResult.EXPIRED_OR_MISSING, s.verify(SYN, "424242", cfg), "a dead code stays dead");
    }

    @Test void resendCooldownStillAppliesToTestNumbers() {
        OtpService s = service(TestNumbers.parse("dev", SYN, "424242"), new CopyOnWriteArrayList<>());
        OtpConfig cfg = OtpConfig.defaults();
        assertEquals(OtpService.SendResult.SENT, s.issue(SYN, "ip", cfg, true, OtpMessages.Language.EN));
        assertEquals(OtpService.SendResult.COOLDOWN, s.issue(SYN, "ip", cfg, true, OtpMessages.Language.EN));
    }

    @Test void notConfiguredMeansDisabledAndBlankIsAccepted() {
        assertFalse(TestNumbers.parse("prod", null, null).enabled());
        assertFalse(TestNumbers.parse("prod", "", " ").enabled());
        assertFalse(TestNumbers.parse(null, null, null).enabled());
    }

    @Test void refusedInProductionAndInAnUnknownEnvironment() {
        for (String env : new String[] {"prod", "production", "staging", "", null}) {
            assertThrows(IllegalStateException.class, () -> TestNumbers.parse(env, SYN, "424242"), "env=" + env);
        }
    }

    @Test void refusedWhenNumbersAreNotSyntheticOrCodeIsMalformedOrOnlyOneIsSet() {
        assertThrows(IllegalStateException.class, () -> TestNumbers.parse("dev", REAL, "424242"), "a real-looking number");
        assertThrows(IllegalStateException.class, () -> TestNumbers.parse("dev", SYN + "," + REAL, "424242"), "one bad number in the list");
        assertThrows(IllegalStateException.class, () -> TestNumbers.parse("dev", SYN, "12345"), "short code");
        assertThrows(IllegalStateException.class, () -> TestNumbers.parse("dev", SYN, "12345a"), "non-digit code");
        assertThrows(IllegalStateException.class, () -> TestNumbers.parse("dev", SYN, null), "numbers without a code");
        assertThrows(IllegalStateException.class, () -> TestNumbers.parse("dev", null, "424242"), "code without numbers");
    }

    @Test void theGlobalFixedCodeBypassIsStillForbiddenEverywhere() {
        assertThrows(IllegalStateException.class, () -> SmsProviders.validate("dev", "fake", "123456"));
        assertThrows(IllegalStateException.class, () -> SmsProviders.validate("local", "fake", "123456"));
    }
}
