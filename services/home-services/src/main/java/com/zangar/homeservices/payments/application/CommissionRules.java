package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.web.ApiException;
import jakarta.validation.constraints.*;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class CommissionRules {
    public record Input(@NotNull UUID requestId,
                 @NotNull @Pattern(regexp="global|home-services|city|category|partner|promo|grace") String tier,
                 UUID partnerId, UUID categoryId, @Pattern(regexp="[a-z][a-z-]{1,39}") String city,
                 @NotNull OffsetDateTime startsAt, OffsetDateTime endsAt, @NotNull Boolean enabled,
                 @NotNull @Min(0) @Max(10000) Integer bps, @NotBlank @Size(max=500) String reason) {
        public Input {
            startsAt = normalize(startsAt);
            endsAt = normalize(endsAt);
        }

        private static OffsetDateTime normalize(OffsetDateTime date) {
            return date == null ? null : date.withOffsetSameInstant(java.time.ZoneOffset.UTC)
                    .truncatedTo(java.time.temporal.ChronoUnit.MICROS);
        }
    }
    public record Revision(long revision, UUID requestId, String tier, UUID partnerId, UUID categoryId,
                    String city, OffsetDateTime startsAt, OffsetDateTime endsAt, boolean enabled,
                    int bps, Integer previousBps, String reason, String actor, OffsetDateTime recordedAt) {}
    record Rate(Long revision, int bps) {}

    private final JdbcClient jdbc;
    public CommissionRules(JdbcClient jdbc) { this.jdbc = jdbc; }

    public List<Revision> history() {
        return jdbc.sql("SELECT * FROM commission_rule ORDER BY revision DESC").query(Revision.class).list();
    }

    @Transactional
    public Revision append(Input input, String actor) {
        boolean temporary = List.of("promo","grace").contains(input.tier());
        if ((input.endsAt() != null && !input.endsAt().isAfter(input.startsAt()))
                || (temporary && input.endsAt() == null)
                || ("grace".equals(input.tier()) && input.bps() != 0)
                || (!temporary && (("partner".equals(input.tier()) != (input.partnerId() != null))
                    || ("category".equals(input.tier()) != (input.categoryId() != null))
                    || ("city".equals(input.tier()) != (input.city() != null))))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid commission scope or interval");
        }
        // Serialize infrequent administrative writes so previous_bps is authoritative.
        jdbc.sql("SELECT pg_advisory_xact_lock(431044)").query((rs,n) -> true).single();
        var existing = jdbc.sql("SELECT * FROM commission_rule WHERE request_id=:id")
                .param("id", input.requestId()).query(Revision.class).optional();
        if (existing.isPresent()) {
            Revision r = existing.get();
            if (!actor.equals(r.actor()) || !input.equals(new Input(r.requestId(), r.tier(), r.partnerId(),
                    r.categoryId(), r.city(), r.startsAt(), r.endsAt(), r.enabled(), r.bps(), r.reason())))
                throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Request ID already used");
            return r;
        }
        return jdbc.sql("""
                INSERT INTO commission_rule(request_id,tier,partner_id,category_id,city,starts_at,ends_at,
                                            enabled,bps,reason,actor,previous_bps)
                SELECT :requestId,:tier,:partnerId,:categoryId,:city,:startsAt,:endsAt,:enabled,:bps,:reason,:actor,
                    (SELECT bps FROM commission_rule WHERE tier=:tier AND partner_id IS NOT DISTINCT FROM :partnerId
                     AND category_id IS NOT DISTINCT FROM :categoryId AND city IS NOT DISTINCT FROM :city
                     AND starts_at=:startsAt ORDER BY revision DESC LIMIT 1)
                RETURNING *
                """).param("requestId", input.requestId()).param("tier", input.tier())
                .param("partnerId", input.partnerId()).param("categoryId", input.categoryId())
                .param("city", input.city()).param("startsAt", input.startsAt()).param("endsAt", input.endsAt())
                .param("enabled", input.enabled()).param("bps", input.bps()).param("reason", input.reason())
                .param("actor", actor).query(Revision.class).single();
    }

    record Terms(UUID offerId, String title, String city, int bps, String tier, OffsetDateTime endsAt) {}

    // Reuse exactly the same selector for binding a price and previewing an offer.
    private static final String BEST = """
                WITH latest AS (
                    SELECT DISTINCT ON (tier,partner_id,category_id,city,starts_at) *
                    FROM commission_rule ORDER BY tier,partner_id,category_id,city,starts_at,revision DESC
                )
                SELECT r.revision,r.bps,r.tier,r.ends_at FROM latest r
                WHERE r.enabled AND r.starts_at <= statement_timestamp()
                  AND (r.ends_at IS NULL OR r.ends_at > statement_timestamp())
                  AND (r.partner_id IS NULL OR r.partner_id=o.partner_id)
                  AND (r.category_id IS NULL OR r.category_id=o.category_id)
                  AND (r.city IS NULL OR r.city=o.city)
                ORDER BY CASE r.tier WHEN 'grace' THEN 7 WHEN 'promo' THEN 6 WHEN 'partner' THEN 5
                    WHEN 'category' THEN 4 WHEN 'city' THEN 3 WHEN 'home-services' THEN 2 ELSE 1 END DESC,
                    num_nonnulls(r.partner_id,r.category_id,r.city) DESC, r.starts_at DESC, r.revision DESC LIMIT 1
                """;

    static Rate resolve(JdbcClient jdbc, UUID order, int fallback) {
        return jdbc.sql("""
                SELECT r.revision,r.bps FROM booking_request b JOIN service_offer o
                  ON o.id=b.offer_id AND o.partner_id=b.partner_id
                CROSS JOIN LATERAL (
                """ + BEST + ") r WHERE b.id=:id")
                .param("id", order).query(Rate.class).optional().orElse(new Rate(null, fallback));
    }

    static List<Terms> terms(JdbcClient jdbc, UUID partner, int fallback) {
        return jdbc.sql("""
                SELECT o.id AS offer_id,o.title,o.city,coalesce(r.bps,:fallback) AS bps,
                       coalesce(r.tier,'default') AS tier,r.ends_at
                FROM service_offer o LEFT JOIN LATERAL (
                """ + BEST + ") r ON true WHERE o.active AND o.partner_id=:partner ORDER BY o.title,o.id")
                .param("partner",partner).param("fallback",fallback).query(Terms.class).list();
    }
}
