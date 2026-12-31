package com.zangar.beauty.promo.infrastructure;

import com.zangar.beauty.promo.domain.PromoCodeView;
import com.zangar.beauty.promo.domain.PromoDefinition;
import com.zangar.beauty.promo.domain.PromoEligibility;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Promo code definitions of salons; every read and write is scoped by the salon. */
@Repository
public class PromoCodeRepository {
    private static final String VIEW = """
            SELECT p.id, p.code, p.kind, p.value, p.audience_rule, p.min_order_tenge, p.max_discount_tenge, p.starts_at,
                   p.ends_at, p.total_limit, p.per_user_limit, p.budget_tenge, p.reserved_tenge, p.spent_tenge,
                   p.funding, p.active,
                   (SELECT count(*) FROM beauty_promo_redemption r
                    WHERE r.promo_id = p.id AND r.status IN ('reserved', 'redeemed')) AS uses,
                   p.created_at
            FROM beauty_promo_code p WHERE p.partner_id = :partner
            """;

    private final JdbcClient jdbc;

    PromoCodeRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public void insert(UUID id, UUID partnerId, PromoDefinition in, String actor) {
        jdbc.sql("""
                        INSERT INTO beauty_promo_code (id, partner_id, code, kind, value, audience_rule, min_order_tenge,
                            max_discount_tenge, starts_at, ends_at, total_limit, per_user_limit, budget_tenge, created_by)
                        VALUES (:id, :partner, :code, :kind, :value, :audience, :minimum, :cap, :starts, :ends, :total,
                            :perUser, :budget, :actor)
                        """)
                .param("id", id).param("partner", partnerId).param("code", in.code()).param("kind", in.kind())
                .param("value", in.value()).param("audience", in.audienceRule()).param("minimum", in.minOrderTenge())
                .param("cap", in.maxDiscountTenge()).param("starts", in.startsAt()).param("ends", in.endsAt())
                .param("total", in.totalLimit()).param("perUser", in.perUserLimit()).param("budget", in.budgetTenge())
                .param("actor", actor).update();
    }

    public List<PromoCodeView> list(UUID partnerId) {
        return jdbc.sql(VIEW + " ORDER BY p.created_at DESC, p.id LIMIT 200").param("partner", partnerId)
                .query((rs, i) -> view(rs)).list();
    }

    public Optional<PromoCodeView> find(UUID partnerId, UUID id) {
        return jdbc.sql(VIEW + " AND p.id = :id").param("partner", partnerId).param("id", id)
                .query((rs, i) -> view(rs)).optional();
    }

    /** Idempotent; zero rows when the code is not this salon's. */
    public int deactivate(UUID partnerId, UUID id) {
        return jdbc.sql("UPDATE beauty_promo_code SET active = false, "
                        + "deactivated_at = coalesce(deactivated_at, current_timestamp) WHERE id = :id AND partner_id = :partner")
                .param("id", id).param("partner", partnerId).update();
    }

    /** The salon's code as eligibility sees it; {@code lock} serialises its limit and budget checks. */
    public Optional<PromoEligibility.Promo> byCode(UUID partnerId, String code, boolean lock) {
        return jdbc.sql("""
                        SELECT id, partner_id, code, kind, value, audience_rule, min_order_tenge, max_discount_tenge,
                               starts_at, ends_at, total_limit, per_user_limit, budget_tenge, reserved_tenge, spent_tenge,
                               funding, platform_share_bps, active
                        FROM beauty_promo_code WHERE partner_id = :partner AND code = :code
                        """ + (lock ? " FOR UPDATE" : ""))
                .param("partner", partnerId).param("code", code)
                .query((rs, i) -> new PromoEligibility.Promo(rs.getObject("id", UUID.class),
                        rs.getObject("partner_id", UUID.class), rs.getString("code"), rs.getString("kind"), rs.getLong("value"),
                        rs.getString("audience_rule"), rs.getLong("min_order_tenge"), (Long) rs.getObject("max_discount_tenge"),
                        rs.getObject("starts_at", OffsetDateTime.class), rs.getObject("ends_at", OffsetDateTime.class),
                        (Integer) rs.getObject("total_limit"), rs.getInt("per_user_limit"), (Long) rs.getObject("budget_tenge"),
                        rs.getLong("reserved_tenge"), rs.getLong("spent_tenge"), rs.getString("funding"),
                        rs.getInt("platform_share_bps"), rs.getBoolean("active")))
                .optional();
    }

    private static PromoCodeView view(ResultSet rs) throws SQLException {
        return new PromoCodeView(rs.getObject("id", UUID.class), rs.getString("code"), rs.getString("kind"),
                rs.getLong("value"), rs.getString("audience_rule"), rs.getLong("min_order_tenge"),
                (Long) rs.getObject("max_discount_tenge"), rs.getObject("starts_at", OffsetDateTime.class),
                rs.getObject("ends_at", OffsetDateTime.class), (Integer) rs.getObject("total_limit"),
                rs.getInt("per_user_limit"), (Long) rs.getObject("budget_tenge"), rs.getLong("reserved_tenge"),
                rs.getLong("spent_tenge"), rs.getString("funding"), rs.getBoolean("active"), rs.getLong("uses"),
                rs.getObject("created_at", OffsetDateTime.class));
    }
}
