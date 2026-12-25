package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.application.PromoService.PromoView;
import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Editing and re-activation of a promo code (slot 086). The code, funding, partner, personal target and campaign are
 * immutable. Once any redemption exists the discount definition (kind, value, audience rule, minimum order, start,
 * service, stacking) is frozen so a customer's price never changes under an order; limits, budget, cap and end date stay editable
 * but may not go below what is already used.
 */
@Service
public class PromoEditService {
    public record Edit(String kind, long value, String audienceRule, String serviceCode, Long minOrderTenge, Long maxDiscountTenge,
                OffsetDateTime startsAt, OffsetDateTime endsAt, Integer totalLimit, Integer perUserLimit, Long budgetTenge, Boolean stackable) {}

    private record Row(String kind, long value, String audience, String service, long minOrder, OffsetDateTime starts, boolean stackable,
                       long reserved, long spent, boolean active, long used, long redemptions) {}

    private final JdbcClient jdbc;
    private final PromoService promos;

    public PromoEditService(JdbcClient jdbc, PromoService promos) {
        this.jdbc = jdbc;
        this.promos = promos;
    }

    private static ApiException unprocessable(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, code, message);
    }

    private Row lock(UUID id) {
        return jdbc.sql("""
                SELECT p.kind, p.value, p.audience_rule, p.service_code, p.min_order_tenge, p.starts_at, p.stackable, p.reserved_tenge, p.spent_tenge, p.active,
                       (SELECT count(*) FROM mkt_promo_redemption r WHERE r.promo_id = p.id AND r.status IN ('reserved', 'redeemed')),
                       (SELECT count(*) FROM mkt_promo_redemption r WHERE r.promo_id = p.id)
                FROM mkt_promo_code p WHERE p.id = :id FOR UPDATE OF p""").param("id", id)
                .query((rs, n) -> new Row(rs.getString(1), rs.getLong(2), rs.getString(3), rs.getString(4), rs.getLong(5),
                        rs.getObject(6, OffsetDateTime.class), rs.getBoolean(7), rs.getLong(8), rs.getLong(9), rs.getBoolean(10), rs.getLong(11), rs.getLong(12)))
                .optional().orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "promo_not_found", "Promo code not found"));
    }

    @Transactional
    public PromoView edit(UUID id, Edit in) {
        Row cur = lock(id);
        if (!cur.active()) {
            throw new ApiException(HttpStatus.CONFLICT, "promo_inactive", "A deactivated promo code cannot be edited; activate it first");
        }
        if (in.startsAt() == null || in.endsAt() == null || !in.endsAt().isAfter(in.startsAt())) {
            throw unprocessable("invalid_period", "The promo period is invalid");
        }
        if ("percent".equals(in.kind()) && (in.value() < 1 || in.value() > 100)) {
            throw unprocessable("invalid_promo", "A percent promo must be 1 to 100");
        }
        long min = in.minOrderTenge() == null ? 0L : in.minOrderTenge();
        String audience = in.audienceRule() == null ? "any" : in.audienceRule();
        boolean stackable = in.stackable() != null && in.stackable();
        if (cur.redemptions() > 0) {
            boolean same = cur.kind().equals(in.kind()) && cur.value() == in.value() && cur.audience().equals(audience)
                    && java.util.Objects.equals(cur.service(), in.serviceCode()) && cur.minOrder() == min && cur.starts().toInstant().equals(in.startsAt().toInstant())
                    && cur.stackable() == stackable;
            if (!same) {
                throw new ApiException(HttpStatus.CONFLICT, "promo_locked", "The discount definition is frozen once the code has been used");
            }
        }
        if (in.totalLimit() != null && in.totalLimit() < cur.used()) {
            throw unprocessable("limit_below_usage", "The total limit is below the redemptions already made (" + cur.used() + ")");
        }
        if (in.budgetTenge() != null && in.budgetTenge() < cur.reserved() + cur.spent()) {
            throw unprocessable("budget_below_usage", "The budget is below the amount already reserved or spent");
        }
        try {
            jdbc.sql("""
                    UPDATE mkt_promo_code SET kind = :kind, value = :value, audience_rule = :aud, service_code = :svc, min_order_tenge = :min,
                           max_discount_tenge = :max, starts_at = :starts, ends_at = :ends, total_limit = :total, per_user_limit = :perUser,
                           budget_tenge = :budget, stackable = :stackable
                    WHERE id = :id""")
                    .param("kind", in.kind()).param("value", in.value()).param("aud", audience).param("svc", in.serviceCode()).param("min", min)
                    .param("max", in.maxDiscountTenge()).param("starts", in.startsAt()).param("ends", in.endsAt()).param("total", in.totalLimit())
                    .param("perUser", in.perUserLimit() == null ? 1 : in.perUserLimit()).param("budget", in.budgetTenge())
                    .param("stackable", stackable).param("id", id).update();
        } catch (org.springframework.dao.DataIntegrityViolationException e) {
            throw unprocessable("invalid_promo", "The promo parameters are invalid");
        }
        return promos.view(id);
    }

    /** Re-enables a deactivated code, only while its period has not ended. */
    @Transactional
    public PromoView activate(UUID id) {
        Row cur = lock(id);
        if (cur.active()) {
            return promos.view(id);
        }
        int n = jdbc.sql("UPDATE mkt_promo_code SET active = true, deactivated_at = NULL WHERE id = :id AND ends_at > current_timestamp").param("id", id).update();
        if (n == 0) {
            throw unprocessable("promo_expired", "The promo period has ended; edit the dates before activating");
        }
        return promos.view(id);
    }
}
