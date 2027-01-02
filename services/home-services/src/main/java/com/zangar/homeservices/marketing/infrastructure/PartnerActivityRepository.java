package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.marketing.application.PartnerLeadModels.LinkedActivity;
import java.sql.Types;
import java.time.OffsetDateTime;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Read-only view of the applications and partners a lead links to; no personal column is selected. */
@Repository
public class PartnerActivityRepository {
    public record Application(String status, UUID partnerId) {}

    private final JdbcClient jdbc;

    PartnerActivityRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<Application> application(UUID id) {
        return jdbc.sql("SELECT status, partner_id FROM business_application WHERE id = :id").param("id", id)
                .query((rs, n) -> new Application(rs.getString("status"), rs.getObject("partner_id", UUID.class))).optional();
    }

    public boolean partnerExists(UUID id) {
        return jdbc.sql("SELECT count(*) FROM partner WHERE id = :id").param("id", id).query(Long.class).single() > 0;
    }

    public LinkedActivity activity(String applicationStatus, UUID partnerId) {
        return jdbc.sql("""
                SELECT (SELECT min(created_at) FROM service_offer WHERE partner_id = :p) AS first_service,
                       (SELECT min(completed_at) FROM booking_request WHERE partner_id = :p AND status = 'completed') AS first_order""")
                .param("p", partnerId, Types.OTHER)
                .query((rs, n) -> new LinkedActivity(applicationStatus, partnerId,
                        rs.getObject("first_service", OffsetDateTime.class), rs.getObject("first_order", OffsetDateTime.class)))
                .single();
    }
}
