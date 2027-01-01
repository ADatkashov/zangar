package kz.zangar.identity.otp;

import static org.junit.jupiter.api.Assertions.*;

import java.time.Clock;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;

/** Base limit: 5 SMS per phone per hour; 50 for synthetic numbers on DEV; a bounded elevation on local. */
class OtpSendLimitTest {
    private static final String SYNTHETIC = "+77019990001";
    private static final String REAL = "+77011234567";
    private final MutableClock clock = new MutableClock();

    private OtpService service(String env) {
        List<String> sent = new ArrayList<>();
        return new OtpService(new MemoryStore(clock), new SmsProvider() {
            public String id() { return "t"; }
            public void send(String to, String text) { sent.add(text); }
        }, new OtpService.Hasher("0123456789abcdef0123456789abcdef".getBytes()), clock, TestNumbers.none(), env);
    }

    private OtpConfig elevated(long secondsAhead) {
        return OtpConfig.from(Map.of("otp.resend.cooldown", "0", "otp.rate.ip.hour", "1000",
                "otp.elevated.phone.hour", "20", "otp.elevated.until", Long.toString(clock.millis() / 1000 + secondsAhead)));
    }

    private int sends(OtpService s, String phone, OtpConfig cfg) {
        int n = 0;
        while (n < 100 && s.issue(phone, "ip", cfg, true, OtpMessages.Language.EN) == OtpService.SendResult.SENT) n++;
        return n;
    }

    @Test void baseLimitIsFiveAndConfigurationCannotRaiseIt() {
        assertEquals(5, OtpConfig.defaults().sendsPerPhonePerHour());
        assertEquals(5, OtpConfig.from(Map.of("otp.rate.phone.hour", "50")).sendsPerPhonePerHour());
        assertEquals(2, OtpConfig.from(Map.of("otp.rate.phone.hour", "2")).sendsPerPhonePerHour());
        assertEquals(5, sends(service("dev"), REAL, OtpConfig.from(Map.of("otp.resend.cooldown", "0", "otp.rate.phone.hour", "50"))));
    }

    @Test void aSyntheticNumberOnDevAlwaysHasFiftyAndNothingElseDoes() {
        OtpConfig plain = OtpConfig.from(Map.of("otp.resend.cooldown", "0", "otp.rate.ip.hour", "1000"));
        assertEquals(50, sends(service("dev"), SYNTHETIC, plain));
        assertEquals(5, sends(service("dev"), REAL, plain), "a real subscriber keeps the base limit on DEV too");
        for (String env : new String[]{"local", "prod", "test", "", null}) {
            assertEquals(5, sends(service(env), SYNTHETIC, plain), "env " + env);
        }
    }

    @Test void failedChecksAreCappedPerNumberHoweverManyCodesAreSent() {
        OtpService s = service("dev");
        OtpConfig cfg = OtpConfig.from(Map.of("otp.resend.cooldown", "0", "otp.rate.ip.hour", "1000"));
        int invalidOrDead = 0;
        for (int code = 0; code < 6; code++) {
            assertEquals(OtpService.SendResult.SENT, s.issue(SYNTHETIC, "ip", cfg, true, OtpMessages.Language.EN));
            for (int i = 0; i < 5; i++) {
                OtpService.VerifyResult r = s.verify(SYNTHETIC, "not a code", cfg);
                if (r != OtpService.VerifyResult.EXPIRED_OR_MISSING) invalidOrDead++;
            }
        }
        assertEquals(26, invalidOrDead, "25 counted checks, then one refusal that kills the code");
        clock.advanceSeconds(3601);
        s.issue(SYNTHETIC, "ip", cfg, true, OtpMessages.Language.EN);
        assertEquals(OtpService.VerifyResult.INVALID, s.verify(SYNTHETIC, "not a code", cfg), "the budget returns after an hour");
    }

    @Test void successfulChecksDoNotSpendTheFailedCheckBudget() {
        OtpService s = new OtpService(new MemoryStore(clock), new SmsProvider() {
            public String id() { return "t"; }
            public void send(String to, String text) { }
        }, new OtpService.Hasher("0123456789abcdef0123456789abcdef".getBytes()), clock,
                TestNumbers.parse("dev", SYNTHETIC, "424242"), "dev");
        OtpConfig cfg = OtpConfig.from(Map.of("otp.resend.cooldown", "0", "otp.rate.ip.hour", "1000"));
        for (int i = 0; i < 40; i++) {
            assertEquals(OtpService.SendResult.SENT, s.issue(SYNTHETIC, "ip", cfg, true, OtpMessages.Language.EN));
            assertEquals(OtpService.VerifyResult.OK, s.verify(SYNTHETIC, "424242", cfg));
        }
    }

    @Test void elevationAppliesToSyntheticNumbersOnLocalOnly() {
        assertEquals(20, sends(service("local"), SYNTHETIC, elevated(3600)));
        assertEquals(5, sends(service("local"), REAL, elevated(3600)));
        for (String env : new String[]{"prod", "test", "", null}) {
            assertEquals(5, sends(service(env), SYNTHETIC, elevated(3600)), "env " + env);
        }
    }

    @Test void elevationEndsByItselfAndCannotBeOpenEnded() {
        assertEquals(5, sends(service("local"), SYNTHETIC, elevated(0)), "expired");
        assertEquals(5, sends(service("local"), SYNTHETIC, elevated(OtpConfig.MAX_ELEVATION_SECONDS + 1)), "too far ahead");
        OtpService s = service("local");
        OtpConfig cfg = elevated(600);
        for (int i = 0; i < 5; i++) assertEquals(OtpService.SendResult.SENT, s.issue(SYNTHETIC, "ip", cfg, true, OtpMessages.Language.EN));
        clock.advanceSeconds(601);
        assertEquals(OtpService.SendResult.RATE_LIMITED, s.issue(SYNTHETIC, "ip", cfg, true, OtpMessages.Language.EN));
    }

    @Test void malformedElevationIsIgnored() {
        assertEquals(5, OtpConfig.from(Map.of("otp.elevated.phone.hour", "20", "otp.elevated.until", "soon"))
                .phoneSendLimit(SYNTHETIC, "local", Clock.systemUTC().millis()));
        assertEquals(50, OtpConfig.from(Map.of("otp.elevated.phone.hour", "999")).elevatedSendsPerPhonePerHour());
    }
}
