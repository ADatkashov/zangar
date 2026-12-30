package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.ObjectMapper;
import com.zangar.homeservices.marketing.domain.MarketingEvents;
import com.zangar.homeservices.marketing.infrastructure.MarketingEventRepository;

/** Writes catalogued marketing events. Idempotent per (name, dedupe key); subjects are stored only as a salted hash. */
@Service
public class MarketingEventService {
    private final MarketingEventRepository repository;
    private final ObjectMapper mapper;
    private final String salt;

    MarketingEventService(MarketingEventRepository repository, ObjectMapper mapper,
                          @Value("${zangar.marketing.subject-hash-salt:zangar-dev-salt}") String salt) {
        this.repository = repository;
        this.mapper = mapper;
        this.salt = salt;
    }

    /** For analytics queries that must join order subjects with event subject hashes inside the database. */
    public String subjectSalt() {
        return salt;
    }

    public String hash(String subject) {
        try {
            byte[] d = MessageDigest.getInstance("SHA-256").digest((salt + ":" + subject).getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(d);
        } catch (java.security.NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    /** Returns true when the event was stored, false when it was a duplicate. Unknown event names are refused. */
    @Transactional
    public boolean record(String name, String dedupeKey, String subject, String service, String city, UUID campaignId,
                          Map<String, Object> props) {
        MarketingEvents.Definition def = MarketingEvents.find(name);
        if (def == null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "unknown_event", "Unknown marketing event");
        }
        String json;
        try {
            json = mapper.writeValueAsString(MarketingEvents.sanitize(def, props));
        } catch (RuntimeException e) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_props", "Invalid event properties");
        }
        return repository.insert(name, def.version(), dedupeKey, subject == null ? null : hash(subject), service, city, campaignId, json);
    }

    /** Records an event reported by a client; backend-owned events are refused. */
    @Transactional
    public void reportFromClient(String name, String dedupeKey, String subject, String service, String city, UUID campaignId,
                                 Map<String, Object> props) {
        if (!MarketingEvents.clientReportable(name)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "event_not_allowed", "This event cannot be reported by a client");
        }
        // A client picks its own key, so it is unique per sender: two people sending the same key are two events.
        record(name, dedupeKey + "|" + hash(subject).substring(0, 32), subject, service, city, campaignId, props);
    }

    /** Number of events with this name by this subject in the last {@code minutes}. Used as an abuse limiter. */
    public long recentCount(String name, String subject, int minutes) {
        return repository.recentCount(name, hash(subject), minutes);
    }
}
