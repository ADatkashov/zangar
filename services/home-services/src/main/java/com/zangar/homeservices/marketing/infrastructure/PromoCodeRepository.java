package com.zangar.homeservices.marketing.infrastructure;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import com.zangar.homeservices.marketing.domain.PromoDefinitionRules;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import com.zangar.homeservices.marketing.application.PromoModels.PromoInput;
import com.zangar.homeservices.marketing.application.PromoModels.PromoView;
import com.zangar.homeservices.marketing.application.PromoModels.RedemptionView;
import com.zangar.homeservices.marketing.domain.PromoDefinitionRules;

/** Promo code definitions (mkt_promo_code) and their Control/partner read models. */
@Repository
public class PromoCodeRepository {
    private final JdbcClient jdbc;

    PromoCodeRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public void insert(UUID id, String code, PromoInput in, String funding, int share, String actor) {
        jdbc.sql("""
                INSERT INTO mkt_promo_code (id, code, kind, value, audience_rule, service_code, partner_id, personal_subject,
                    min_order_tenge, max_discount_tenge, starts_at, ends_at, total_limit, per_user_limit, budget_tenge,
                    funding, platform_share_bps, stackable, campaign_id, created_by)
                VALUES (:id, :code, :kind, :value, :aud, :svc, :partner, :personal, :min, :max, :starts, :ends, :total,
                    :perUser, :budget, :funding, :share, :stackable, :campaign, :actor)
                """)
                .param("id", id).param("code", code).param("kind", in.kind()).param("value", in.value())
                .param("aud", in.audienceRule() == null ? "any" : in.audienceRule())
                .param("svc", in.serviceCode()).param("partner", in.partnerId()).param("personal", in.personalSubject())
                .param("min", in.minOrderTenge() == null ? 0L : in.minOrderTenge()).param("max", in.maxDiscountTenge())
                .param("starts", in.startsAt()).param("ends", in.endsAt()).param("total", in.totalLimit())
                .param("perUser", in.perUserLimit() == null ? 1 : in.perUserLimit()).param("budget", in.budgetTenge())
                .param("funding", funding).param("share", share).param("stackable", in.stackable() != null && in.stackable())
                .param("campaign", in.campaignId()).param("actor", actor).update();
    }

    public Optional<PromoView> find(UUID id) {
        return jdbc.sql(viewSql() + " WHERE p.id = :id").param("id", id).query((rs, n) -> mapView(rs)).optional();
    }

    public List<PromoView> list(UUID partnerId) {
        String where = partnerId == null ? "" : " WHERE p.partner_id = :partner";
        var spec = jdbc.sql(viewSql() + where + " ORDER BY p.created_at DESC, p.id LIMIT 300");
        if (partnerId != null) {
            spec = spec.param("partner", partnerId);
        }
        return spec.query((rs, n) -> mapView(rs)).list();
    }

    private static String viewSql() {
        return """
                SELECT p.id, p.code, p.kind, p.value, p.audience_rule, p.service_code, p.partner_id, p.personal_subject IS NOT NULL,
                       p.min_order_tenge, p.max_discount_tenge, p.starts_at, p.ends_at, p.total_limit, p.per_user_limit,
                       p.budget_tenge, p.reserved_tenge, p.spent_tenge, p.funding, p.platform_share_bps, p.stackable, p.active,
                       (SELECT count(*) FROM mkt_promo_redemption r WHERE r.promo_id = p.id AND r.status IN ('reserved', 'redeemed')),
                       p.campaign_id, p.created_at
                FROM mkt_promo_code p""";
    }

    private static PromoView mapView(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new PromoView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getLong(4), rs.getString(5),
                rs.getString(6), rs.getObject(7, UUID.class), rs.getBoolean(8), rs.getLong(9), (Long) rs.getObject(10),
                rs.getObject(11, OffsetDateTime.class).toString(), rs.getObject(12, OffsetDateTime.class).toString(),
                (Integer) rs.getObject(13), rs.getInt(14), (Long) rs.getObject(15), rs.getLong(16), rs.getLong(17),
                rs.getString(18), rs.getInt(19), rs.getBoolean(20), rs.getBoolean(21), rs.getLong(22),
                rs.getObject(23, UUID.class), rs.getObject(24, OffsetDateTime.class).toString(), PromoDefinitionRules.fundingSource(rs.getString(18)));
    }

    /** Returns the number of codes deactivated (0 when unknown or not the partner's own). */
    public int deactivate(UUID id, UUID partnerId) {
        var spec = jdbc.sql("UPDATE mkt_promo_code SET active = false, deactivated_at = coalesce(deactivated_at, current_timestamp) WHERE id = :id"
                + (partnerId == null ? "" : " AND partner_id = :partner")).param("id", id);
        if (partnerId != null) {
            spec = spec.param("partner", partnerId);
        }
        return spec.update();
    }

    public List<RedemptionView> redemptions(UUID promoId, UUID partnerId) {
        // A partner sees amounts and statuses of its own promo only; the consumer subject is never selected.
        return jdbc.sql("""
                SELECT r.id, r.promo_id, p.code, r.order_id, r.status, r.order_amount_tenge, r.discount_tenge,
                       r.platform_funded_tenge, r.partner_funded_tenge, r.created_at
                FROM mkt_promo_redemption r JOIN mkt_promo_code p ON p.id = r.promo_id
                WHERE r.promo_id = :id""" + (partnerId == null ? "" : " AND p.partner_id = :partner") + " ORDER BY r.created_at DESC, r.id LIMIT 300")
                .param("id", promoId)
                .params(partnerId == null ? java.util.Map.of() : java.util.Map.of("partner", partnerId))
                .query((rs, n) -> new RedemptionView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3),
                        rs.getObject(4, UUID.class), rs.getString(5), rs.getLong(6), rs.getLong(7), rs.getLong(8), rs.getLong(9),
                        rs.getObject(10, OffsetDateTime.class).toString())).list();
    }

    /** Locks the promo row and reads what an edit is checked against. */
    public Optional<PromoDefinitionRules.Current> lockForEdit(UUID id) {
        return jdbc.sql("""
                SELECT p.kind, p.value, p.audience_rule, p.service_code, p.min_order_tenge, p.starts_at, p.stackable, p.reserved_tenge, p.spent_tenge, p.active,
                       (SELECT count(*) FROM mkt_promo_redemption r WHERE r.promo_id = p.id AND r.status IN ('reserved', 'redeemed')),
                       (SELECT count(*) FROM mkt_promo_redemption r WHERE r.promo_id = p.id)
                FROM mkt_promo_code p WHERE p.id = :id FOR UPDATE OF p""").param("id", id)
                .query((rs, n) -> new PromoDefinitionRules.Current(rs.getString(1), rs.getLong(2), rs.getString(3), rs.getString(4), rs.getLong(5),
                        rs.getObject(6, OffsetDateTime.class), rs.getBoolean(7), rs.getLong(8), rs.getLong(9), rs.getBoolean(10), rs.getLong(11), rs.getLong(12)))
                .optional();
    }

    public void update(UUID id, String kind, long value, String audience, String serviceCode, long minOrder, Long maxDiscount,
                       OffsetDateTime startsAt, OffsetDateTime endsAt, Integer totalLimit, int perUserLimit, Long budget, boolean stackable) {
        jdbc.sql("""
                UPDATE mkt_promo_code SET kind = :kind, value = :value, audience_rule = :aud, service_code = :svc, min_order_tenge = :min,
                       max_discount_tenge = :max, starts_at = :starts, ends_at = :ends, total_limit = :total, per_user_limit = :perUser,
                       budget_tenge = :budget, stackable = :stackable
                WHERE id = :id""")
                .param("kind", kind).param("value", value).param("aud", audience).param("svc", serviceCode).param("min", minOrder)
                .param("max", maxDiscount).param("starts", startsAt).param("ends", endsAt).param("total", totalLimit)
                .param("perUser", perUserLimit).param("budget", budget)
                .param("stackable", stackable).param("id", id).update();
    }

    /** Returns 0 when the period has already ended. */
    public int activate(UUID id) {
        return jdbc.sql("UPDATE mkt_promo_code SET active = true, deactivated_at = NULL WHERE id = :id AND ends_at > current_timestamp").param("id", id).update();
    }
}
