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
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.Semaphore;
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
            "Security and audit logs, and records of work as a company member, specialist or operator",
            "Anti-fraud signals and review cases about the account, and the operators' decisions on them",
            "Staff notes, internal restriction reasons and which staff member decided",
            "Verification documents, their descriptions and storage keys, and the step-by-step verification history",
            "Verification requests of a company that other people submitted",
            "Usage analytics and past consent changes, stored under a one-way code instead of the account id",
            "Which notifications were read");
    private static final String NO_SESSIONS = "Current sessions: the identity service could not be asked";

    /** {@code truncated} names the lists that hold only their newest rows. */
    public record Export(int format, String service, String generatedAt, Map<String, List<JsonNode>> data,
                         List<SessionView> sessions, List<String> truncated, List<String> notIncluded) {}

    private final DataExportRepository repository;
    private final AccountSecurityService security;
    private final Shards shards;
    private final SecurityEvents events;
    private final ObjectMapper json;
    private final Clock clock;
    private final TransactionTemplate transaction;
    private final ErasedAccounts erased;
    private final int perDay;
    private final int maxRows;
    /** Exports assembled at once by this instance: each holds the whole file in memory. */
    private final Semaphore running;

    DataExportService(DataExportRepository repository, AccountSecurityService security, Shards shards, SecurityEvents events,
                      ObjectMapper json, Clock clock, PlatformTransactionManager transactions,
                      ErasedAccounts erased, @Value("${zangar.data-export.per-day:3}") int perDay,
                      @Value("${zangar.data-export.max-rows:1000}") int maxRows,
                      @Value("${zangar.data-export.concurrent:2}") int concurrent) {
        this.repository = repository;
        this.security = security;
        this.shards = shards;
        this.events = events;
        this.json = json;
        this.clock = clock;
        this.transaction = new TransactionTemplate(transactions);
        this.erased = erased;
        this.perDay = perDay;
        this.maxRows = maxRows;
        this.running = new Semaphore(concurrent);
    }

    public Export export(String subject, String sessionId) {
        requireWholeDomain();
        if (!running.tryAcquire()) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "export_busy", "Try again in a moment");
        }
        try {
            OffsetDateTime now = OffsetDateTime.ofInstant(clock.instant(), ZoneOffset.UTC);
            long attempt = claim(subject, now);
            try {
                Export export = assemble(subject, sessionId, now);
                events.record(SecurityEvents.Event.of(SecurityEvents.Type.DATA_EXPORTED, "account.data_export", "account", subject));
                return export;
            } catch (RuntimeException e) {
                repository.release(attempt); // nothing was handed out, so it does not count
                throw e;
            }
        } finally {
            running.release();
        }
    }

    private Export assemble(String subject, String sessionId, OffsetDateTime now) {
        Map<String, List<JsonNode>> data = new LinkedHashMap<>();
        Set<String> truncated = new LinkedHashSet<>();
        // One row more than is kept tells whether a list was cut.
        add(data, truncated, repository.personData(subject, maxRows + 1));
        // A shard that cannot answer fails the export: a partial file would look complete.
        shards.each(() -> repository.cityData(subject, maxRows + 1)).forEach(found -> add(data, truncated, found));
        List<SessionView> sessions = sessions(subject, sessionId);
        List<String> notIncluded = new ArrayList<>(NOT_INCLUDED);
        if (sessions == null) notIncluded.add(NO_SESSIONS);
        return new Export(1, "home-services", now.toInstant().toString(), data, sessions, List.copyOf(truncated), notIncluded);
    }

    /** An instance that cannot reach every shard would hand out a partial file that looks complete. */
    private void requireWholeDomain() {
        if (repository.onReadCopy() || !shards.codes().containsAll(repository.peerShards())) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "export_unavailable", "The export cannot be made here");
        }
    }

    /** Counted before anything is read, so that parallel requests cannot pass the limit. */
    private long claim(String subject, OffsetDateTime now) {
        return transaction.execute(t -> {
            erased.refuse(subject);
            if (repository.exportsSince(subject, now.minus(Duration.ofDays(1))) >= perDay) {
                throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "export_rate_limited", "Try again tomorrow");
            }
            return repository.exported(subject, now);
        });
    }

    private void add(Map<String, List<JsonNode>> data, Set<String> truncated, Map<String, String> arrays) {
        arrays.forEach((name, array) -> {
            List<JsonNode> rows = data.computeIfAbsent(name, k -> new ArrayList<>());
            json.readTree(array).forEach(rows::add);
            if (rows.size() > maxRows) {
                truncated.add(name);
                rows.subList(maxRows, rows.size()).clear();
            }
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
