package com.zangar.homeservices.system.infrastructure;

import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** A live round trip to the database. */
@Repository
public class DatabasePingRepository {
    private final JdbcClient jdbc;

    DatabasePingRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public void ping() {
        jdbc.sql("SELECT 1").query(Integer.class).single();
    }
}
