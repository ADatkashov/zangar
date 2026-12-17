package com.zangar.beauty.security;

import com.zangar.beauty.web.ApiException;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

/** Server-side tenant resolution from the JWT subject. Client input never supplies a tenant. */
@Component
public class TenantAccess {
    private final JdbcClient jdbc;

    public TenantAccess(JdbcClient jdbc) { this.jdbc = jdbc; }

    public record PartnerContext(UUID id, String name, String city) {}
    public record SpecialistContext(UUID id, UUID partnerId, boolean active, boolean available, boolean verified, boolean restricted) {}

    public PartnerContext partnerOf(Jwt jwt) {
        return jdbc.sql("""
                        SELECT p.id, p.name, p.city
                        FROM partner_member m
                        JOIN partner p ON p.id = m.partner_id
                        WHERE m.subject = :subject AND p.active
                        """)
                .param("subject", jwt.getSubject())
                .query((rs, i) -> new PartnerContext(rs.getObject("id", UUID.class), rs.getString("name"), rs.getString("city")))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No active partner account is linked"));
    }

    public SpecialistContext specialistOf(Jwt jwt) {
        Optional<SpecialistContext> found = jdbc.sql("""
                        SELECT s.id, s.partner_id, s.active, s.available, s.verified, s.restricted
                        FROM specialist s
                        JOIN partner p ON p.id = s.partner_id AND p.active
                        WHERE s.subject = :subject
                        """)
                .param("subject", jwt.getSubject())
                .query((rs, i) -> new SpecialistContext(
                        rs.getObject("id", UUID.class),
                        rs.getObject("partner_id", UUID.class),
                        rs.getBoolean("active"),
                        rs.getBoolean("available"),
                        rs.getBoolean("verified"),
                        rs.getBoolean("restricted")))
                .optional();
        if (found.isEmpty()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "not_a_specialist", "No specialist account is linked");
        }
        SpecialistContext specialist = found.get();
        if (!specialist.active()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "specialist_deactivated", "The specialist account was deactivated by the company");
        }
        if (specialist.restricted()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "account_restricted", "The specialist account is restricted");
        }
        return specialist;
    }

    public boolean ownSpecialist(UUID partnerId, UUID specialistId) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM specialist WHERE id = :id AND partner_id = :partner)")
                .param("id", specialistId)
                .param("partner", partnerId)
                .query(Boolean.class)
                .single();
    }
}
