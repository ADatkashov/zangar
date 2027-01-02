package com.zangar.beauty.clientcontact.infrastructure;

import java.time.Instant;
import java.time.ZoneOffset;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Removes contact snapshots; the visit itself, its money and history stay. */
@Repository
public class ContactErasureRepository {
    private static final String ERASE =
            "UPDATE appointment_request SET client_name = NULL, client_phone_masked = NULL, client_contact_source = NULL ";

    private final JdbcClient jdbc;

    ContactErasureRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public int eraseOf(String consumer) {
        return jdbc.sql(ERASE + "WHERE consumer_subject = :consumer AND client_contact_source IS NOT NULL")
                .param("consumer", consumer)
                .update();
    }

    public int eraseFinishedBefore(Instant before) {
        return jdbc.sql(ERASE + "WHERE client_contact_source IS NOT NULL AND slot_end < :before "
                        + "AND status IN ('completed','cancelled','declined','no_show') AND city_erasable(city_id)")
                .param("before", before.atOffset(ZoneOffset.UTC))
                .update();
    }
}
