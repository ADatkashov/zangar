package com.zangar.homeservices.account.application;

import com.zangar.homeservices.account.application.AccountSecurityService.SessionView;
import com.zangar.homeservices.account.infrastructure.DataExportRepository;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.shared.Shards;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** The signed-in person's own data as one document. {@code subject} is always the token subject. */
@Service
public class DataExportService {
    private static final List<String> NOT_INCLUDED = List.of(
            "Data of other people, including replies and messages written by staff, companies and specialists",
            "Photo and file contents (only their description is listed)",
            "Sign-in data held by the identity service other than current sessions, for example the phone number",
            "Data of other ZANGAR services, for example beauty appointments",
            "Security and audit logs, and records of work as a company member, specialist or operator");

    public record Export(int format, String service, String generatedAt, Map<String, List<JsonNode>> data,
                         List<SessionView> sessions, List<String> notIncluded) {}

    private final DataExportRepository repository;
    private final AccountSecurityService security;
    private final Shards shards;
    private final SecurityEvents events;
    private final ObjectMapper json;
    private final Clock clock;
    private final TransactionTemplate transaction;
    private final int perDay;

    DataExportService(DataExportRepository repository, AccountSecurityService security, Shards shards, SecurityEvents events,
                      ObjectMapper json, Clock clock, PlatformTransactionManager transactions,
                      @Value("${zangar.data-export.per-day:3}") int perDay) {
        this.repository = repository;
        this.security = security;
        this.shards = shards;
        this.events = events;
        this.json = json;
        this.clock = clock;
        this.transaction = new TransactionTemplate(transactions);
        this.perDay = perDay;
    }

    public Export export(String subject, String sessionId) {
        OffsetDateTime now = OffsetDateTime.ofInstant(clock.instant(), ZoneOffset.UTC);
        requireWholeDomain();
        claim(subject, now);
        Map<String, List<JsonNode>> data = new LinkedHashMap<>();
        add(data, repository.personData(subject));
        // A shard that cannot answer fails the export: a partial file would look complete.
        shards.each(() -> repository.cityData(subject)).forEach(found -> add(data, found));
        return new Export(1, "home-services", now.toInstant().toString(), data, sessions(subject, sessionId), NOT_INCLUDED);
    }

    /** An instance that cannot reach every shard would hand out a partial file that looks complete. */
    private void requireWholeDomain() {
        if (repository.onReadCopy() || !shards.codes().containsAll(repository.peerShards())) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "export_unavailable", "The export cannot be made here");
        }
    }

    /** Counted and recorded before anything is read: an attempt that fails later still counts. */
    private void claim(String subject, OffsetDateTime now) {
        transaction.executeWithoutResult(t -> {
            if (repository.exportsSince(subject, now.minus(Duration.ofDays(1))) >= perDay) {
                throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "export_rate_limited", "Try again tomorrow");
            }
            repository.exported(subject, now);
            events.record(SecurityEvents.Event.of(SecurityEvents.Type.DATA_EXPORTED, "account.data_export", "account", subject));
        });
    }

    private void add(Map<String, List<JsonNode>> data, Map<String, String> arrays) {
        arrays.forEach((name, array) -> {
            List<JsonNode> rows = data.computeIfAbsent(name, k -> new ArrayList<>());
            json.readTree(array).forEach(rows::add);
        });
    }

    /** null, not an empty list, when Identity cannot be asked. */
    private List<SessionView> sessions(String subject, String sessionId) {
        try {
            return security.sessions(subject, sessionId);
        } catch (ApiException e) {
            return null;
        }
    }
}
