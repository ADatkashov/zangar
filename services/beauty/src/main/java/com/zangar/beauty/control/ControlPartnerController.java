package com.zangar.beauty.control;

import com.zangar.beauty.catalog.CatalogController;
import com.zangar.beauty.web.ApiException;
import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

/** Control-only partner directory used to seed and inspect salon tenants. */
@RestController
public class ControlPartnerController {
    private final JdbcClient jdbc;
    private final CatalogController catalog;

    public ControlPartnerController(JdbcClient jdbc, CatalogController catalog) {
        this.jdbc = jdbc;
        this.catalog = catalog;
    }

    public record PartnerView(
            UUID id,
            String name,
            String city,
            String addressText,
            BigDecimal latitude,
            BigDecimal longitude,
            String logoUrl,
            String timezone,
            boolean active) {}

    public record PartnerCreate(
            @NotBlank @Size(max = 120) String name,
            @NotBlank @Pattern(regexp = "[a-z][a-z-]{1,39}") String city,
            @Size(max = 240) String addressText,
            @DecimalMin("-90") @DecimalMax("90") BigDecimal latitude,
            @DecimalMin("-180") @DecimalMax("180") BigDecimal longitude,
            @Size(max = 64) String timezone,
            @NotBlank @Size(max = 128) String memberSubject) {}

    private PartnerView view(UUID id) {
        return jdbc.sql("""
                        SELECT id, name, city, address_text, latitude, longitude, logo_key, timezone, active
                        FROM partner WHERE id = :id
                        """)
                .param("id", id)
                .query((rs, i) -> new PartnerView(
                        rs.getObject("id", UUID.class), rs.getString("name"), rs.getString("city"),
                        rs.getString("address_text"), rs.getBigDecimal("latitude"), rs.getBigDecimal("longitude"),
                        catalog.imageUrl(rs.getString("logo_key")),
                        rs.getString("timezone"), rs.getBoolean("active")))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "partner_not_found", "Partner not found"));
    }

    @GetMapping("/api/v1/control/partners")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional(readOnly = true)
    List<PartnerView> partners() {
        return jdbc.sql("SELECT id FROM partner ORDER BY name, id")
                .query(UUID.class)
                .list()
                .stream()
                .map(this::view)
                .toList();
    }

    @PostMapping("/api/v1/control/partners")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ResponseEntity<PartnerView> create(@Valid @RequestBody PartnerCreate body) {
        if ((body.latitude() == null) != (body.longitude() == null)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_partner_location", "Latitude and longitude go together");
        }
        String timezone = body.timezone() == null || body.timezone().isBlank() ? "Asia/Almaty" : body.timezone().strip();
        try {
            ZoneId.of(timezone);
        } catch (RuntimeException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_timezone", "Unknown timezone");
        }
        boolean memberExists = jdbc.sql("SELECT EXISTS (SELECT 1 FROM partner_member WHERE subject = :subject)")
                .param("subject", body.memberSubject())
                .query(Boolean.class)
                .single();
        if (memberExists) {
            throw new ApiException(HttpStatus.CONFLICT, "partner_member_exists", "Partner member already exists");
        }
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                        INSERT INTO partner (id, name, city, address_text, latitude, longitude, timezone)
                        VALUES (:id, :name, :city, :address, :latitude, :longitude, :timezone)
                        """)
                .param("id", id)
                .param("name", body.name().strip())
                .param("city", body.city())
                .param("address", body.addressText() == null || body.addressText().isBlank() ? null : body.addressText().strip())
                .param("latitude", body.latitude())
                .param("longitude", body.longitude())
                .param("timezone", timezone)
                .update();
        jdbc.sql("INSERT INTO partner_member (subject, partner_id) VALUES (:subject, :partner)")
                .param("subject", body.memberSubject())
                .param("partner", id)
                .update();
        return ResponseEntity.status(HttpStatus.CREATED).body(view(id));
    }
}
