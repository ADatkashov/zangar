package com.zangar.beauty.appointment.infrastructure;

import java.time.Instant;
import java.time.ZoneOffset;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Live visits already promised to one specialist. */
@Repository
public class CommitmentRepository {
    private final JdbcClient jdbc;

    CommitmentRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** A live visit of the specialist overlaps [from, to), or is being served right now. */
    public boolean hasLiveVisit(UUID partnerId, UUID specialistId, Instant from, Instant to) {
        return jdbc.sql("""
                        SELECT EXISTS (SELECT 1 FROM appointment_request
                        WHERE partner_id = :partner AND specialist_id = :specialist
                          AND status IN ('pending','confirmed','assigned','accepted','in_progress')
                          AND slot_start < :to AND :from < slot_end)
                        """)
                .param("partner", partnerId)
                .param("specialist", specialistId)
                .param("from", from.atOffset(ZoneOffset.UTC))
                .param("to", to.atOffset(ZoneOffset.UTC))
                .query(Boolean.class)
                .single();
    }
}
