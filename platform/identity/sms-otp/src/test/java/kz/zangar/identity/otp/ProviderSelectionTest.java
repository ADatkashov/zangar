package kz.zangar.identity.otp;

import static org.junit.jupiter.api.Assertions.*;
import java.util.Map;
import java.util.function.Function;
import org.junit.jupiter.api.Test;

/**
 * Startup selection rules: a real provider is allowed in every environment ONLY with its secret present (fail closed,
 * never a silent fall back to fake), fake stays non-production, and stray vendor secrets abort startup.
 */
class ProviderSelectionTest {
    private static Function<String, String> env(Map<String, String> m) { return m::get; }

    @Test void knownProvidersValidateFakeStaysNonProduction() {
        assertDoesNotThrow(() -> SmsProviders.validate("prod", "autocall", null));
        assertDoesNotThrow(() -> SmsProviders.validate("prod", "mobizon", null));
        assertDoesNotThrow(() -> SmsProviders.validate("dev", "autocall", null));
        assertThrows(IllegalStateException.class, () -> SmsProviders.validate("prod", "fake", null));
        assertThrows(IllegalStateException.class, () -> SmsProviders.validate(null, "fake", null));
        assertThrows(IllegalStateException.class, () -> SmsProviders.validate("prod", "carrier-pigeon", null));
        assertThrows(IllegalStateException.class, () -> SmsProviders.validate("prod", "autocall", "123456"),
                "the global fixed-code bypass stays forbidden for real providers too");
    }

    @Test void autocallRequiresARealToken() {
        assertThrows(IllegalStateException.class, () -> Settings.parseAutocall(env(Map.of())), "missing token must abort startup");
        assertThrows(IllegalStateException.class, () -> Settings.parseAutocall(env(Map.of("ZANGAR_AUTOCALL_TOKEN", "unset-autocall-token"))));
        assertThrows(IllegalStateException.class, () -> Settings.parseAutocall(env(Map.of("ZANGAR_AUTOCALL_TOKEN", "short"))));
        var ok = Settings.parseAutocall(env(Map.of("ZANGAR_AUTOCALL_TOKEN", "0123456789abcdef0123456789abcdef")));
        assertEquals("sms", ok.channel());
        assertFalse(ok.fallbackSms());
    }

    @Test void autocallChannelAndFallbackRules() {
        var tg = Settings.parseAutocall(env(Map.of(
                "ZANGAR_AUTOCALL_TOKEN", "0123456789abcdef0123456789abcdef",
                "ZANGAR_OTP_CHANNEL", "telegram",
                "ZANGAR_OTP_CHANNEL_FALLBACK", "sms")));
        assertEquals("telegram", tg.channel());
        assertTrue(tg.fallbackSms());

        assertThrows(IllegalStateException.class, () -> Settings.parseAutocall(env(Map.of(
                "ZANGAR_AUTOCALL_TOKEN", "0123456789abcdef0123456789abcdef",
                "ZANGAR_OTP_CHANNEL_FALLBACK", "sms"))), "fallback requires telegram");
        assertThrows(IllegalStateException.class, () -> Settings.parseAutocall(env(Map.of(
                "ZANGAR_AUTOCALL_TOKEN", "0123456789abcdef0123456789abcdef",
                "ZANGAR_OTP_CHANNEL_FALLBACK", "whatsapp"))), "only sms fallback exists");
        assertThrows(IllegalStateException.class, () -> Settings.parseAutocall(env(Map.of(
                "ZANGAR_AUTOCALL_TOKEN", "0123456789abcdef0123456789abcdef",
                "ZANGAR_OTP_CHANNEL", "carrier-pigeon"))));
        assertThrows(IllegalStateException.class, () -> Settings.parseAutocall(env(Map.of(
                "ZANGAR_AUTOCALL_TOKEN", "0123456789abcdef0123456789abcdef",
                "ZANGAR_OTP_CHANNEL", "telegram",
                "ZANGAR_AUTOCALL_BRAND", "ZANGAR"))), "brand on a non-sms channel would be silently ignored");
    }

    @Test void mobizonRequiresARealKey() {
        assertThrows(IllegalStateException.class, () -> Settings.parseMobizon(env(Map.of())));
        assertThrows(IllegalStateException.class, () -> Settings.parseMobizon(env(Map.of("ZANGAR_MOBIZON_API_KEY", "unset-key"))));
        var ok = Settings.parseMobizon(env(Map.of(
                "ZANGAR_MOBIZON_API_KEY", "0123456789abcdef0123456789abcdef",
                "ZANGAR_MOBIZON_FROM", "ZANGAR")));
        assertEquals("ZANGAR", ok.from());
    }

    @Test void factoryBuildsTheSelectedProviderOnly() {
        var hasher = new OtpService.Hasher("0123456789abcdef0123456789abcdef".getBytes());
        var fake = new Settings("dev", "fake", hasher, TestNumbers.none(), false, null, null);
        assertEquals("fake", SmsProviders.create(fake, new MemoryStore(new MutableClock())).id());
        var ac = new Settings("prod", "autocall", hasher, TestNumbers.none(), false,
                new AutocallSmsProvider.Config("0123456789abcdef0123456789abcdef", "sms", false, null, "ru", null), null);
        assertEquals("autocall", SmsProviders.create(ac, new MemoryStore(new MutableClock())).id());
        var mob = new Settings("prod", "mobizon", hasher, TestNumbers.none(), false, null,
                new MobizonSmsProvider.Config("0123456789abcdef0123456789abcdef", null, null));
        assertEquals("mobizon", SmsProviders.create(mob, new MemoryStore(new MutableClock())).id());
    }
}
