package kz.zangar.identity.otp;

import java.io.IOException;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Mobizon.kz SMS API (https://mobizon.kz/integration/api): {@code POST https://api.mobizon.kz/service/message/sendsmsmessage}
 * with form parameters {@code recipient} (international format WITHOUT '+'), {@code text}, optional {@code from}
 * (alpha name) and {@code apiKey}. The key travels in the POST body, never in a URL (URLs end up in proxy/error logs).
 * Response is JSON {@code {"code":0,"data":{...},"message":""}}; {@code code} 0 = sent, 100 = queued in background.
 *
 * <p>Sender identity is the operator-side question, not this class: the default shared signer needs no registration but
 * does not reach Beeline; a registered own alpha name (Plan 2, monthly per-operator fee, up to ~30 days registration)
 * enables all operators and the cheaper verification tariff — see {@code docs/sms-providers-kazakhstan.md}. Whatever
 * {@code from} is configured is sent as-is; this provider makes no delivery promise.</p>
 *
 * <p>{@link #idempotent()} is false (no documented server-side dedupe), so ambiguous failures are never auto-retried.
 * The API key comes only from the secret store ({@code ZANGAR_MOBIZON_API_KEY}), is IP-allow-listed vendor-side, and
 * never appears in exceptions or metrics.</p>
 */
public final class MobizonSmsProvider implements SmsProvider {
    public static final String ID = "mobizon";
    public static final String DEFAULT_URL = "https://api.mobizon.kz/service/message/sendsmsmessage";

    public record Config(String apiKey, String from, String url) {
        public Config {
            if (apiKey == null || apiKey.isBlank()) throw new IllegalStateException("ZANGAR_MOBIZON_API_KEY is required for the mobizon provider");
            if (url == null || url.isBlank()) url = DEFAULT_URL;
            if (!url.startsWith("https://")) throw new IllegalStateException("ZANGAR_MOBIZON_URL must be https");
        }
    }

    private static final Pattern CODE_FIELD = Pattern.compile("\"code\"\\s*:\\s*(-?\\d+)");
    static final Set<Integer> ACCEPTED = Set.of(0, 100); // 0 = sent, 100 = accepted into the background queue

    private final Config cfg;
    private final VendorHttp.Transport http;

    public MobizonSmsProvider(Config cfg) { this(cfg, VendorHttp.jdk()); }

    MobizonSmsProvider(Config cfg, VendorHttp.Transport http) { this.cfg = cfg; this.http = http; }

    @Override public String id() { return ID; }
    @Override public boolean idempotent() { return false; }

    @Override public void send(String e164, String text) throws SmsException { submit(UUID.randomUUID().toString(), e164, text); }

    @Override public String submit(String idempotencyKey, String e164, String text) throws SmsException {
        String recipient = e164.startsWith("+") ? e164.substring(1) : e164;
        StringBuilder body = new StringBuilder();
        body.append(VendorHttp.form("recipient", recipient));
        body.append('&').append(VendorHttp.form("text", text));
        if (cfg.from() != null && !cfg.from().isBlank()) body.append('&').append(VendorHttp.form("from", cfg.from()));
        body.append('&').append(VendorHttp.form("apiKey", cfg.apiKey()));
        VendorHttp.Result r;
        try {
            r = http.post(cfg.url(), "application/x-www-form-urlencoded", body.toString(), java.util.Map.of("Accept", "application/json"));
        } catch (IOException e) {
            throw VendorHttp.failure("mobizon delivery failed", e);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw VendorHttp.failure("mobizon delivery interrupted");
        }
        if (r.status() < 200 || r.status() >= 300) throw VendorHttp.failure("mobizon rejected the send (status " + r.status() + ")");
        Matcher m = r.body() == null ? null : CODE_FIELD.matcher(r.body());
        if (m == null || !m.find()) throw VendorHttp.failure("mobizon returned no result code");
        int code;
        try { code = Integer.parseInt(m.group(1)); } catch (NumberFormatException e) { throw VendorHttp.failure("mobizon returned no result code"); }
        if (!ACCEPTED.contains(code)) throw VendorHttp.failure("mobizon rejected the send (result " + code + ")");
        String mid = VendorHttp.jsonField(r.body(), "messageId");
        return mid != null ? mid : idempotencyKey;
    }

    /** Optional in the contract; Mobizon status polling (message/getmessage) is not wired — webhooks/reports own truth. */
    @Override public DeliveryStatus status(String messageId) { return DeliveryStatus.UNKNOWN; }
}
