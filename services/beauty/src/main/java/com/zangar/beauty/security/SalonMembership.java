package com.zangar.beauty.security;

import com.zangar.beauty.shared.Shards;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/** Whether a subject runs an active salon. Asked while a token is read, before any shard is bound. */
@Component
class SalonMembership {
    private static final String CITY_OF_ACTIVE_SALON = "SELECT m.city_id FROM partner_member m "
            + "JOIN partner p ON p.id = m.partner_id AND p.active WHERE m.subject = ?";

    private final Shards shards;
    private final JdbcClient jdbc;

    SalonMembership(Shards shards, JdbcClient jdbc) {
        this.shards = shards;
        this.jdbc = jdbc;
    }

    boolean runsSalon(String subject) {
        return shards.several()
                ? shards.find(CITY_OF_ACTIVE_SALON, subject).isPresent()
                : !jdbc.sql(CITY_OF_ACTIVE_SALON).param(subject).query().listOfRows().isEmpty();
    }
}
