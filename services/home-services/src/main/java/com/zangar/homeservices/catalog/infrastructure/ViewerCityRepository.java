package com.zangar.homeservices.catalog.infrastructure;

import java.util.Optional;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The city a customer chose in their profile. */
@Repository
public class ViewerCityRepository {
    private final JdbcClient jdbc;

    ViewerCityRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<String> profileCity(String subject) {
        return jdbc.sql("SELECT c.slug FROM user_profile p JOIN city c ON c.slug = p.city AND c.active WHERE p.subject = :s")
                .param("s", subject).query(String.class).optional();
    }
}
