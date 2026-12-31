package com.zangar.beauty.appointment.infrastructure;

import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class ServiceSpecialistRepository {
    private final JdbcClient jdbc;

    ServiceSpecialistRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public boolean ownsService(UUID partnerId, UUID serviceId) {
        return jdbc.sql("SELECT count(*) FROM service_offer WHERE id = :service AND partner_id = :partner")
                .param("service", serviceId).param("partner", partnerId).query(Long.class).single() > 0;
    }

    public long countOwnSpecialists(UUID partnerId, List<UUID> specialistIds) {
        return jdbc.sql("SELECT count(*) FROM specialist WHERE partner_id = :partner AND id IN (:ids)")
                .param("partner", partnerId).param("ids", specialistIds).query(Long.class).single();
    }

    public List<UUID> list(UUID serviceId) {
        return jdbc.sql("""
                        SELECT s.specialist_id FROM specialist_service s JOIN specialist p ON p.id = s.specialist_id
                        WHERE s.service_id = :service ORDER BY p.name, p.id
                        """)
                .param("service", serviceId).query(UUID.class).list();
    }

    public void replace(UUID partnerId, UUID serviceId, List<UUID> specialistIds) {
        jdbc.sql("DELETE FROM specialist_service WHERE service_id = :service").param("service", serviceId).update();
        for (UUID specialistId : specialistIds) {
            jdbc.sql("""
                            INSERT INTO specialist_service (service_id, specialist_id, partner_id)
                            VALUES (:service, :specialist, :partner)
                            """)
                    .param("service", serviceId).param("specialist", specialistId).param("partner", partnerId)
                    .update();
        }
    }
}
