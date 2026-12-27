package kz.zangar.identity.otp;

import java.io.IOException;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * AutoCall.kz OTP API (https://autocall.kz/en/integrations): one endpoint per channel —
 * {@code POST https://autocall.kz/api/v1/otp/{sms|telegram|whatsapp}} with a Bearer token.
 *
 * <p>Keycloak stays authoritative: {@link OtpService} generates the 6-digit code, stores only its HMAC and verifies
 * locally. This provider passes that code to the vendor ({@code code} field, 4–8 digits) — exactly as a plain SMS text
 * would carry it — and never calls the vendor's check endpoint. The vendor templates the message itself: SMS goes from
 * the pre-registered {@code AUTOCALL} sender (brand name travels in the text), Telegram from the official Gateway bot,
 * WhatsApp from the customer's own connected WhatsApp Business number.</p>
 *
 * <p>Fallback: with channel {@code telegram} and fallback enabled, a synchronous {@code 422 no_telegram} (certainly not
 * delivered, certainly not charged) is retried once on the {@code sms} channel with the SAME code. WhatsApp
 * {@code no_whatsapp} arrives asynchronously via webhook, so no synchronous fallback is possible there; the send is
 * reported accepted and the operator (or a future webhook receiver) owns the SMS fallback. {@link #idempotent()} is
 * false: {@code custom_id} (= the resend-proof idempotency key from {@link ResilientSmsProvider}) is sent for vendor
 * tracing, but server-side deduplication semantics are not documented, so ambiguous failures are never auto-retried.</p>
 *
 * <p>The token comes only from the secret store ({@code ZANGAR_AUTOCALL_TOKEN}); it is sent as a Bearer header and
 * never logged. Numbers/codes never appear in exceptions (see {@link VendorHttp}).</p>
 */
public final class AutocallSmsProvider implements SmsProvider {
    public static final String ID = "autocall";
    public static final String DEFAULT_BASE_URL = "https://autocall.kz/api/v1";
    public static final Set<String> CHANNELS = Set.of("sms", "telegram", "whatsapp");

    public record Config(String token, String channel, boolean fallbackSms, String brand, String language, String baseUrl) {
        public Config {
            if (token == null || token.isBlank()) throw new IllegalStateException("ZANGAR_AUTOCALL_TOKEN is required for the autocall provider");
            if (channel == null || !CHANNELS.contains(channel)) throw new IllegalStateException("ZANGAR_OTP_CHANNEL must be sms, telegram or whatsapp");
            if (fallbackSms && !"telegram".equals(channel)) throw new IllegalStateException("ZANGAR_OTP_CHANNEL_FALLBACK=sms is only valid with ZANGAR_OTP_CHANNEL=telegram");
            if (language == null || language.isBlank()) language = "ru";
            if (!Set.of("ru", "kk", "en").contains(language)) throw new IllegalStateException("ZANGAR_AUTOCALL_LANGUAGE must be ru, kk or en");
            if (baseUrl == null || baseUrl.isBlank()) baseUrl = DEFAULT_BASE_URL;
            if (!baseUrl.startsWith("https://")) throw new IllegalStateException("ZANGAR_AUTOCALL_BASE_URL must be https");
        }
    }

    private final Config cfg;
    private final VendorHttp.Transport http;

    public AutocallSmsProvider(Config cfg) { this(cfg, VendorHttp.jdk()); }

    AutocallSmsProvider(Config cfg, VendorHttp.Transport http) { this.cfg = cfg; this.http = http; }

    @Override public String id() { return ID; }
    @Override public boolean idempotent() { return false; }

    /** Direct sends (bypassing {@link ResilientSmsProvider}) get a random tracing id — never the number itself. */
    @Override public void send(String e164, String text) throws SmsException { submit(UUID.randomUUID().toString(), e164, text); }

    @Override public String submit(String idempotencyKey, String e164, String text) throws SmsException {
        String code = VendorHttp.extractCode(text);
        if (code == null) throw VendorHttp.failure("otp text carries no 6-digit code");
        // The vendor writes the message itself: ask for the language of our text, the configured one for any other text.
        OtpMessages.Language textLanguage = OtpMessages.languageOfCodeText(text);
        String language = textLanguage == null ? cfg.language() : textLanguage.tag();
        try {
            VendorHttp.Result r = attempt(cfg.channel(), idempotencyKey, e164, code, language);
            if (isNoTelegram(r) && cfg.fallbackSms()) {
                // Synchronously proven undeliverable and uncharged: same code via SMS, no second Keycloak record.
                r = attempt("sms", idempotencyKey, e164, code, language);
            }
            return accepted(r);
        } catch (IOException e) {
            throw VendorHttp.failure("autocall delivery failed", e);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw VendorHttp.failure("autocall delivery interrupted");
        }
    }

    private VendorHttp.Result attempt(String channel, String key, String e164, String code, String language) throws IOException, InterruptedException {
        Map<String, String> headers = Map.of("Authorization", "Bearer " + cfg.token(), "Accept", "application/json");
        StringBuilder body = new StringBuilder("{");
        body.append("\"number\":\"").append(VendorHttp.jsonEscape(e164)).append('"');
        body.append(",\"code\":\"").append(code).append('"');
        body.append(",\"custom_id\":\"").append(VendorHttp.jsonEscape(key)).append('"');
        body.append(",\"language\":\"").append(language).append('"');
        if ("sms".equals(channel) && cfg.brand() != null && !cfg.brand().isBlank()) {
            body.append(",\"brand\":\"").append(VendorHttp.jsonEscape(cfg.brand())).append('"');
        }
        body.append('}');
        return http.post(cfg.baseUrl() + "/otp/" + channel, "application/json", body.toString(), headers);
    }

    private static boolean isNoTelegram(VendorHttp.Result r) {
        return r.status() == 422 && r.body() != null && r.body().contains("no_telegram");
    }

    private static String accepted(VendorHttp.Result r) throws SmsException {
        if (r.status() >= 200 && r.status() < 300) {
            String id = VendorHttp.jsonField(r.body(), "id");
            return id != null ? id : "autocall-accepted";
        }
        // Fixed message only: a vendor body may echo the number/code. 422 no_telegram without fallback lands here too.
        throw VendorHttp.failure("autocall rejected the send (status " + r.status() + ")");
    }

    /** Vendor order id -> status polling is optional in the contract; delivery webhooks own the truth. */
    @Override public DeliveryStatus status(String messageId) { return DeliveryStatus.UNKNOWN; }
}
