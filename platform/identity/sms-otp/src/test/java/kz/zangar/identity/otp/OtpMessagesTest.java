package kz.zangar.identity.otp;

import static org.junit.jupiter.api.Assertions.*;

import java.util.Map;
import kz.zangar.identity.otp.OtpMessages.Language;
import org.junit.jupiter.api.Test;

class OtpMessagesTest {
    /** The six-digit code must stay extractable from, and alone in, every language. */
    @Test void everyLanguageHasItsOwnTextWithTheCodeInIt() {
        Map<Language, String> expected = Map.of(
                Language.RU, "ZANGAR: код 042517. Никому его не сообщайте.",
                Language.KK, "ZANGAR: код 042517. Оны ешкімге айтпаңыз.",
                Language.EN, "ZANGAR: 042517. Do not share this code.");
        assertEquals(Language.values().length, expected.size());
        expected.forEach((language, text) -> {
            assertEquals(text, OtpMessages.code(language, "042517"));
            assertEquals("042517", VendorHttp.extractCode(text));
            assertEquals(1, text.split("\\d+", -1).length - 1, "one run of digits only: " + text);
            assertEquals(language, OtpMessages.languageOfCodeText(text));
        });
    }

    @Test void everyTextFitsOneSmsSegment() {
        for (Language l : Language.values()) {
            for (String text : new String[]{OtpMessages.code(l, "000000"), OtpMessages.phoneChanged(l)}) {
                boolean latin = text.chars().allMatch(ch -> ch < 128);
                assertTrue(text.length() <= (latin ? 160 : 70), l + " " + text.length() + ": " + text);
            }
        }
    }

    @Test void languagePreferenceAndFallback() {
        assertEquals(Language.KK, OtpMessages.choose("kk", "ru", "ru"));
        assertEquals(Language.EN, OtpMessages.choose("fr en-US ru", "kk", "ru"), "first supported ui_locales tag wins");
        assertEquals(Language.EN, OtpMessages.choose(null, "en", "ru"));
        assertEquals(Language.KK, OtpMessages.choose("fr", "kk", "ru"), "unsupported ui_locales: what Keycloak resolved");
        assertEquals(Language.KK, OtpMessages.choose(" ", null, "kk"), "nothing known: the realm default");
        assertEquals(Language.RU, OtpMessages.choose(null, "de", "de"));
        assertEquals(Language.EN, OtpMessages.choose("x".repeat(100), "en", "ru"), "oversized input is ignored");
    }

    @Test void foreignTextsHaveNoLanguage() {
        assertNull(OtpMessages.languageOfCodeText("ZANGAR: 123456"));
        assertNull(OtpMessages.languageOfCodeText("no code"));
    }

    @Test void autocallAsksTheVendorForTheLanguageOfTheText() throws Exception {
        var cfg = new AutocallSmsProvider.Config("0123456789abcdef0123456789abcdef", "sms", false, null, "ru", null);
        for (Language l : Language.values()) {
            StubTransport h = new StubTransport().respond(201, "{\"id\":1}");
            new AutocallSmsProvider(cfg, h).submit("k", "+77010000000", OtpMessages.code(l, "123456"));
            assertTrue(h.calls.get(0).body().contains("\"language\":\"" + l.tag() + "\""), h.calls.get(0).body());
            assertTrue(h.calls.get(0).body().contains("\"code\":\"123456\""));
        }
        StubTransport h = new StubTransport().respond(201, "{\"id\":1}");
        new AutocallSmsProvider(cfg, h).submit("k", "+77010000000", "ZANGAR: 123456");
        assertTrue(h.calls.get(0).body().contains("\"language\":\"ru\""), "other texts use the configured language");
    }
}
