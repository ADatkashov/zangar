package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.domain.CommissionRule;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class CommissionRuleRepository {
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

    private final JdbcClient jdbc;

    public CommissionRuleRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** The rule that binds this order now, else {@code fallback} basis points. */
    public CommissionRule.Rate resolve(UUID order, int fallback) {
        return jdbc.sql("""
                SELECT r.revision,r.bps FROM booking_request b JOIN service_offer o
                  ON o.id=b.offer_id AND o.partner_id=b.partner_id
                CROSS JOIN LATERAL (
                """ + BEST + ") r WHERE b.id=:id")
                .param("id", order).query(CommissionRule.Rate.class).optional().orElse(new CommissionRule.Rate(null, fallback));
    }

    public List<CommissionRule.Terms> terms(UUID partner, int fallback) {
        return jdbc.sql("""
                SELECT o.id AS offer_id,o.title,o.city,coalesce(r.bps,:fallback) AS bps,
                       coalesce(r.tier,'default') AS tier,r.ends_at
                FROM service_offer o LEFT JOIN LATERAL (
                """ + BEST + ") r ON true WHERE o.active AND o.partner_id=:partner ORDER BY o.title,o.id")
                .param("partner",partner).param("fallback",fallback).query(CommissionRule.Terms.class).list();
    }

    public List<CommissionRule.Revision> history() {
        return jdbc.sql("SELECT * FROM commission_rule ORDER BY revision DESC").query(CommissionRule.Revision.class).list();
    }

    /** Serialize infrequent administrative writes so previous_bps is authoritative. */
    public void lockWrites() {
        jdbc.sql("SELECT pg_advisory_xact_lock(431044)").query((rs,n) -> true).single();
    }

    public Optional<CommissionRule.Revision> byRequest(UUID requestId) {
        return jdbc.sql("SELECT * FROM commission_rule WHERE request_id=:id")
                .param("id", requestId).query(CommissionRule.Revision.class).optional();
    }

    public CommissionRule.Revision append(CommissionRule.Input input, String actor) {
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
                .param("actor", actor).query(CommissionRule.Revision.class).single();
    }
}
