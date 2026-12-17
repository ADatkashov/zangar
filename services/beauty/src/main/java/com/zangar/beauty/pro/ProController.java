package com.zangar.beauty.pro;

import com.zangar.beauty.catalog.CatalogController;
import com.zangar.beauty.security.TenantAccess;
import com.zangar.beauty.web.ApiException;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

/** Specialist self-service. The specialist is resolved from the JWT subject, never from input. */
@RestController
public class ProController {
    private final JdbcClient jdbc;
    private final TenantAccess tenants;
    private final CatalogController catalog;

    public ProController(JdbcClient jdbc, TenantAccess tenants, CatalogController catalog) {
        this.jdbc = jdbc;
        this.tenants = tenants;
        this.catalog = catalog;
    }

    public record MeView(
            UUID id,
            String name,
            String photoUrl,
            UUID partnerId,
            String partnerName,
            String city,
            boolean active,
            boolean available,
            boolean verified,
            boolean restricted) {}

    public record AvailabilityWrite(@NotNull Boolean available) {}

    @GetMapping("/api/v1/pro/me")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @Transactional(readOnly = true)
    MeView me(@AuthenticationPrincipal Jwt jwt) {
        TenantAccess.SpecialistContext specialist = tenants.specialistOf(jwt);
        return jdbc.sql("""
                        SELECT s.id, s.name, s.photo_key, s.partner_id, p.name AS partner_name, p.city,
                               s.active, s.available, s.verified, s.restricted
                        FROM specialist s
                        JOIN partner p ON p.id = s.partner_id
                        WHERE s.id = :id
                        """)
                .param("id", specialist.id())
                .query((rs, i) -> new MeView(
                        rs.getObject("id", UUID.class), rs.getString("name"), catalog.imageUrl(rs.getString("photo_key")),
                        rs.getObject("partner_id", UUID.class), rs.getString("partner_name"), rs.getString("city"),
                        rs.getBoolean("active"), rs.getBoolean("available"), rs.getBoolean("verified"), rs.getBoolean("restricted")))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_specialist", "No specialist account is linked"));
    }

    @PutMapping("/api/v1/pro/availability")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @Transactional
    ResponseEntity<Void> availability(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody AvailabilityWrite body) {
        TenantAccess.SpecialistContext specialist = tenants.specialistOf(jwt);
        jdbc.sql("UPDATE specialist SET available = :available, updated_at = current_timestamp WHERE id = :id")
                .param("available", body.available())
                .param("id", specialist.id())
                .update();
        return ResponseEntity.noContent().build();
    }
}
