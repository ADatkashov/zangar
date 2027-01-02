package com.zangar.homeservices.partners.infrastructure;

import com.zangar.homeservices.partners.application.PartnerDtos.PartnerProfileInput;
import com.zangar.homeservices.partners.application.PartnerDtos.PartnerProfileView;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class PartnerProfileRepository {
    private final JdbcClient jdbc;

    public PartnerProfileRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Company profile of one partner: partner columns win, the ACTIVE application backfills the rest. */
    public Optional<PartnerProfileView> partnerProfile(UUID partnerId) {
        return jdbc.sql("""
                        SELECT coalesce(p.trade_name, a.trade_name), a.official_name, coalesce(p.city, a.city), a.sector,
                               coalesce(p.description, a.description), coalesce(p.address, a.address),
                               coalesce(p.phone, a.phone), coalesce(p.whatsapp, a.whatsapp),
                               coalesce(p.logo_key, a.logo_key) IS NOT NULL
                        FROM partner p
                        LEFT JOIN business_application a ON a.partner_id = p.id AND a.status = 'ACTIVE'
                        WHERE p.id = :p""")
                .param("p", partnerId)
                .query((rs, n) -> new PartnerProfileView(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getString(6), rs.getString(7), rs.getString(8), "ACTIVE", rs.getBoolean(9))).optional();
    }

    /** Makes {@code key} the company logo and returns the key it replaces, or null. Locks the partner row. */
    public String replaceLogo(UUID partnerId, String key) {
        String previous = jdbc.sql("""
                        SELECT coalesce(p.logo_key, a.logo_key)
                        FROM partner p
                        LEFT JOIN business_application a ON a.partner_id = p.id AND a.status = 'ACTIVE'
                        WHERE p.id = :p FOR UPDATE OF p""")
                .param("p", partnerId).query((rs, n) -> Optional.ofNullable(rs.getString(1))).single().orElse(null);
        jdbc.sql("UPDATE partner SET logo_key = :k WHERE id = :p").param("k", key).param("p", partnerId).update();
        jdbc.sql("UPDATE business_application SET logo_key = :k WHERE partner_id = :p AND status = 'ACTIVE'")
                .param("k", key).param("p", partnerId).update();
        return previous;
    }

    public boolean cityActive(String slug) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :s AND active)").param("s", slug).query(Boolean.class).single();
    }

    /** Updates the partner profile columns and, when the partner came through onboarding, mirrors them onto the ACTIVE application. */
    public void updatePartnerProfile(UUID partnerId, PartnerProfileInput body) {
        update(jdbc.sql("""
                        UPDATE partner SET trade_name = :tn, description = :d, city = :c, address = :a, phone = :ph, whatsapp = :wa
                        WHERE id = :p"""), partnerId, body);
        update(jdbc.sql("""
                        UPDATE business_application SET trade_name = :tn, description = :d, city = :c, address = :a, phone = :ph, whatsapp = :wa
                        WHERE partner_id = :p AND status = 'ACTIVE'"""), partnerId, body);
    }

    private void update(JdbcClient.StatementSpec statement, UUID partnerId, PartnerProfileInput body) {
        statement
                .param("tn", body.tradeName().strip()).param("d", body.description().strip()).param("c", body.city())
                .param("a", body.address().strip()).param("ph", body.phone()).param("wa", body.whatsapp())
                .param("p", partnerId).update();
    }
}
