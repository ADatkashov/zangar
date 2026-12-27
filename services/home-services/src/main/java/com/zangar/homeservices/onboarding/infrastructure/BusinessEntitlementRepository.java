package com.zangar.homeservices.onboarding.infrastructure;

import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Whether a subject is entitled to the Business application. */
@Repository
public class BusinessEntitlementRepository {
    private final JdbcClient jdbc;

    BusinessEntitlementRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public boolean active(String subject) {
        return jdbc.sql("""
                SELECT EXISTS (
                    SELECT 1 FROM business_application a
                    JOIN partner_member m ON m.subject = a.subject AND m.partner_id = a.partner_id
                    WHERE a.subject = :subject AND a.status = 'ACTIVE'
                ) OR EXISTS (
                    -- ADR 015: a member who joined through a phone-verified, single-use invitation
                    SELECT 1 FROM partner_member m
                    JOIN partner_member_invite i ON i.id = m.invite_id AND i.accepted_by = m.subject
                    WHERE m.subject = :subject
                )
                """).param("subject", subject).query(Boolean.class).single();
    }
}
