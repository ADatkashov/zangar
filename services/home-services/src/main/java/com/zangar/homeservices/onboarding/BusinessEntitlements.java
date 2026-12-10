package com.zangar.homeservices.onboarding;

import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

@Component
public class BusinessEntitlements {
    public static final String BUSINESS_CLIENT = "zangar-business";
    private final JdbcClient jdbc;

    public BusinessEntitlements(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public boolean active(String subject) {
        return jdbc.sql("""
                SELECT EXISTS (
                    SELECT 1 FROM business_application a
                    JOIN partner_member m ON m.subject = a.subject AND m.partner_id = a.partner_id
                    WHERE a.subject = :subject AND a.status = 'ACTIVE'
                )
                """).param("subject", subject).query(Boolean.class).single();
    }
}
