package com.zangar.homeservices.operators.api.control;

import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.HashMap;
import java.util.Map;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;
import tools.jackson.databind.ObjectMapper;

@RestController
class MonitoringController {
    private static final Map<String, String> QUERIES = withSlo(Map.ofEntries(
        Map.entry("home", "min(up{job=\"home-services\"})"),
        Map.entry("beauty", "min(up{job=\"beauty\"})"),
        Map.entry("identity", "min(up{job=\"zangar-identity\"})"),
        Map.entry("bff", "min(up{job=\"control-bff\"})"),
        Map.entry("db", "min(pg_up)"),
        Map.entry("p95", "histogram_quantile(0.95,sum by(le)(rate(http_server_requests_seconds_bucket{job=~\"home-services|beauty\"}[5m])))"),
        Map.entry("alerts", "count(ALERTS{alertstate=\"firing\"}) or vector(0)"),
        Map.entry("critical", "count(ALERTS{alertstate=\"firing\",severity=\"critical\"}) or vector(0)"),
        Map.entry("warning", "count(ALERTS{alertstate=\"firing\",severity=\"warning\"}) or vector(0)"),
        Map.entry("sessions", "sum(zangar_realtime_sessions)"),
        Map.entry("listener", "min(zangar_realtime_listener_up)"),
        Map.entry("outbox", "max(notifications_outbox_oldest_seconds)"),
        Map.entry("queue", "sum(notifications_outbox_pending)"),
        Map.entry("push", "sum(increase(notifications_push_total{result=\"FAILED\"}[15m]))"),
        Map.entry("sms", "sum(increase(zangar_sms_events_total{outcome=\"failed\"}[15m]))"),
        Map.entry("providers", "min(zangar_provider_up)"),
        Map.entry("client", "sum(increase(zangar_mobile_crashes_total{app=\"client\"}[15m]))"),
        Map.entry("business", "sum(increase(zangar_mobile_crashes_total{app=\"business\"}[15m]))"),
        Map.entry("pro", "sum(increase(zangar_mobile_crashes_total{app=\"pro\"}[15m]))"),
        Map.entry("control", "sum(increase(zangar_mobile_crashes_total{app=\"control\"}[15m]))"),
        Map.entry("day", "100 * min(avg_over_time(up{job=\"home-services\"}[24h]))")
    ));
    /** Availability and remaining error budget over 30 days, from the recording rules in slo.yml. */
    private static Map<String, String> withSlo(Map<String, String> queries) {
        var all = new HashMap<>(queries);
        Map.of("home", "home-services", "beauty", "beauty", "bff", "control-bff", "flags", "feature-flags",
                "core", "platform-core").forEach((key, job) -> {
            all.put("avail_" + key, "100 * (1 - job:slo_errors:ratio_rate30d{job=\"" + job + "\"})");
            all.put("budget_" + key, "100 * job:slo_error_budget_remaining:ratio30d{job=\"" + job + "\"}");
        });
        return Map.copyOf(all);
    }

    private static final String QUERY = QUERIES.entrySet().stream()
        .map(e -> "label_replace((" + e.getValue() + "),\"signal\",\"" + e.getKey() + "\",\"\",\".*\")")
        .collect(Collectors.joining(" or "));
    private final ObjectMapper mapper;
    private final String base;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(1)).build();
    private Snapshot cached;
    private long expires;

    MonitoringController(ObjectMapper mapper, @Value("${ZANGAR_PROMETHEUS_URL:}") String base) {
        this.mapper = mapper;
        this.base = base;
    }

    record Snapshot(boolean configured, Map<String, Double> values) {}

    @GetMapping("/api/v1/control/monitoring")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'AUDIT_READ')")
    public synchronized Snapshot overview() {
        if (base.isBlank()) return new Snapshot(false, Map.of());
        if (cached != null && System.nanoTime() - expires < 0) return cached;
        cached = new Snapshot(true, Map.of());
        try {
            var uri = URI.create(base + "/api/v1/query?query=" + URLEncoder.encode(QUERY, StandardCharsets.UTF_8));
            var request = HttpRequest.newBuilder(uri).timeout(Duration.ofSeconds(3)).GET().build();
            var response = http.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() == 200) {
                var root = mapper.readTree(response.body());
                var values = new HashMap<String, Double>();
                if ("success".equals(root.path("status").asString())) {
                    for (var row : root.path("data").path("result")) {
                        String key = row.path("metric").path("signal").asString();
                        double value = Double.parseDouble(row.path("value").path(1).asString());
                        if (QUERIES.containsKey(key) && Double.isFinite(value)) values.put(key, value);
                    }
                }
                cached = new Snapshot(true, Map.copyOf(values));
            }
        } catch (InterruptedException interrupted) {
            Thread.currentThread().interrupt();
        } catch (java.io.IOException | RuntimeException ignored) {
            // Unavailable or malformed upstream means unknown. Never forward its response.
        }
        expires = System.nanoTime() + Duration.ofSeconds(15).toNanos();
        return cached;
    }
}
