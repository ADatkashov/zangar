package com.zangar.homeservices.settings.application;

import com.zangar.homeservices.notifications.domain.PushProvider;
import com.zangar.homeservices.settings.application.IntegrationModels.Integration;
import com.zangar.homeservices.settings.application.IntegrationModels.Integrations;
import com.zangar.homeservices.settings.infrastructure.IntegrationActivityRepository;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.core.env.Environment;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Integration status for Control (slot 115), derived from real configuration and real activity. Never returns a URL, key or
 * secret, only booleans, provider names and counts. Statuses: connected, sandbox (a mock/demo provider), not_configured,
 * external (managed outside this service, not observable here), not_available (the capability does not exist).
 */
@Service
public class IntegrationsService {
    private final IntegrationActivityRepository activity;
    private final Environment env;
    private final ObjectProvider<PushProvider> push;

    IntegrationsService(IntegrationActivityRepository activity, Environment env, ObjectProvider<PushProvider> push) {
        this.activity = activity;
        this.env = env;
        this.push = push;
    }

    @Transactional(readOnly = true)
    public Integrations integrations() {
        List<Integration> items = List.of(maps(), payments(), push(), photos(), identity(),
                new Integration("sms", "external", "identity-provider", null, null, "Sign-in codes are sent by the identity provider; usage is not observable here"),
                new Integration("email", "not_configured", null, null, null, "No email provider is connected"),
                new Integration("api_webhooks", "not_available", null, null, null, "No public API keys or outbound webhooks exist"));
        Map<String, Long> counts = new LinkedHashMap<>();
        for (String s : List.of("connected", "sandbox", "not_configured", "external", "not_available")) counts.put(s, 0L);
        items.forEach(i -> counts.merge(i.status(), 1L, Long::sum));
        return new Integrations(items, counts);
    }

    private Integration maps() {
        boolean kunde = env.containsProperty("zangar.geo.kunde-search-url") && env.containsProperty("zangar.geo.kunde-routing-url");
        return new Integration("maps", kunde ? "connected" : "sandbox", kunde ? "kunde-maps" : "osm-public", null, null,
                kunde ? "Geocoding and routing use the platform maps service" : "Public OpenStreetMap services (demo, not for production)");
    }

    private Integration payments() {
        String provider = env.getProperty("zangar.payments.provider", "none");
        String status = "none".equals(provider) ? "not_configured" : "mock".equals(provider) ? "sandbox" : "connected";
        boolean webhook = !env.getProperty("zangar.payments.webhook-secret", "").isBlank();
        long today = activity.paymentsToday();
        return new Integration("payments", status, provider, today, activity.lastPaymentAt(),
                webhook ? "Signed provider webhook is enabled" : "Provider webhook is disabled (no signing key configured)");
    }

    private Integration push() {
        boolean on = push.getIfAvailable() != null;
        long today = activity.pushesAcceptedToday();
        return new Integration("push", on ? "connected" : "not_configured", "fcm", today, activity.lastPushAt(),
                on ? "Firebase Cloud Messaging sender is active" : "Push sender is disabled in this environment");
    }

    private Integration photos() {
        String provider = env.getProperty("zangar.photos.provider", "none");
        return new Integration("photo_storage", "none".equals(provider) ? "not_configured" : "connected", provider, null, null,
                "none".equals(provider) ? "Photo uploads are refused until storage is configured" : "Private object storage for work and dispute photos");
    }

    private Integration identity() {
        boolean admin = !env.getProperty("zangar.identity-admin.base-url", "").isBlank();
        boolean oidc = !env.getProperty("zangar.security.issuer", "").isBlank();
        return new Integration("identity", oidc ? "connected" : "not_configured", "keycloak", null, null,
                admin ? "Token validation and account-security admin API are configured" : "Token validation is configured; account-security admin API is not");
    }
}
