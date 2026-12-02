package kz.zangar.identity.otp;

import io.micrometer.core.instrument.Metrics;

/**
 * Prometheus metrics (Keycloak's /metrics on the management port). Labels are fixed enums only: never phone numbers, user ids,
 * IP addresses, codes or free text, so cardinality is bounded and no personal data can leak through monitoring.
 */
public final class OtpMetrics {
    private OtpMetrics() {}

    public static void request(OtpService.SendResult r) {
        Metrics.counter("zangar_otp_requests_total", "result", r.name().toLowerCase()).increment();
    }

    public static void verification(OtpService.VerifyResult r) {
        Metrics.counter("zangar_otp_verifications_total", "result", r.name().toLowerCase()).increment();
    }

    /** SmsObserver for the resilience layer: provider id (fixed set) and outcome (fixed set). */
    public static final SmsObserver SMS = (provider, outcome) ->
            Metrics.counter("zangar_sms_events_total", "provider", provider, "outcome", outcome).increment();
}
