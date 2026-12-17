package com.zangar.beauty.partner;

import com.zangar.beauty.catalog.CatalogController;
import com.zangar.beauty.security.TenantAccess;
import com.zangar.beauty.web.ApiException;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.LocalTime;
import java.util.HashSet;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

/** Salon-tenant administration. Every query is scoped to the partner resolved from the JWT subject. */
@RestController
public class PartnerController {
    private final JdbcClient jdbc;
    private final TenantAccess tenants;
    private final CatalogController catalog;

    public PartnerController(JdbcClient jdbc, TenantAccess tenants, CatalogController catalog) {
        this.jdbc = jdbc;
        this.tenants = tenants;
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

    public record SpecialistView(
            UUID id,
            UUID partnerId,
            String name,
            String photoUrl,
            boolean active,
            boolean available,
            boolean verified,
            boolean restricted) {}

    public record ServiceWrite(
            UUID categoryId,
            @NotBlank @Size(max = 120) String titleRu,
            @Size(max = 120) String titleKk,
            @Size(max = 120) String titleEn,
            @Size(max = 500) String descriptionRu,
            @Size(max = 500) String descriptionKk,
            @Size(max = 500) String descriptionEn,
            @NotNull @Pattern(regexp = "fixed|from") String priceType,
            @NotNull @Min(0) @Max(100_000_000) Integer priceFromTenge,
            @NotNull @Min(5) @Max(480) Integer durationMinutes,
            @Min(0) @Max(60) Integer bufferMinutes,
            @NotNull Boolean active) {}

    public record SpecialistWrite(@NotBlank @Size(max = 120) String name) {}

    public record AvailabilityWrite(@NotNull Boolean available) {}

    public record ScheduleDay(
            @NotNull @Min(1) @Max(7) Integer weekday,
            @NotNull LocalTime startTime,
            @NotNull LocalTime endTime) {}

    public record ScheduleWrite(@NotNull @Size(max = 7) List<@NotNull @Valid ScheduleDay> days) {}

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.strip();
    }

    private void requireActiveCategory(UUID categoryId) {
        if (categoryId != null && !jdbc.sql("SELECT EXISTS (SELECT 1 FROM service_category WHERE id = :id AND active)")
                .param("id", categoryId).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "category_not_found", "Category not found");
        }
    }

    private CatalogController.ServiceView ownService(UUID partnerId, UUID serviceId) {
        return jdbc.sql("SELECT " + CatalogController.SERVICE_COLUMNS + """
                        FROM service_offer o
                        JOIN partner p ON p.id = o.partner_id
                        LEFT JOIN service_category c ON c.id = o.category_id
                        WHERE o.id = :id AND o.partner_id = :partner
                        """)
                .param("id", serviceId)
                .param("partner", partnerId)
                .query((rs, i) -> catalog.mapService(rs, "ru"))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }

    private SpecialistView mapSpecialist(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new SpecialistView(
                rs.getObject("id", UUID.class),
                rs.getObject("partner_id", UUID.class),
                rs.getString("name"),
                catalog.imageUrl(rs.getString("photo_key")),
                rs.getBoolean("active"),
                rs.getBoolean("available"),
                rs.getBoolean("verified"),
                rs.getBoolean("restricted"));
    }

    @GetMapping("/api/v1/partner/me")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional(readOnly = true)
    PartnerView me(@AuthenticationPrincipal Jwt jwt) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        return jdbc.sql("""
                        SELECT id, name, city, address_text, latitude, longitude, logo_key, timezone, active
                        FROM partner WHERE id = :id
                        """)
                .param("id", partner.id())
                .query((rs, i) -> new PartnerView(
                        rs.getObject("id", UUID.class), rs.getString("name"), rs.getString("city"),
                        rs.getString("address_text"), rs.getBigDecimal("latitude"), rs.getBigDecimal("longitude"),
                        catalog.imageUrl(rs.getString("logo_key")),
                        rs.getString("timezone"), rs.getBoolean("active")))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No active partner account is linked"));
    }

    @GetMapping("/api/v1/partner/services")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional(readOnly = true)
    List<CatalogController.ServiceView> services(@AuthenticationPrincipal Jwt jwt) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        return jdbc.sql("SELECT " + CatalogController.SERVICE_COLUMNS + """
                        FROM service_offer o
                        JOIN partner p ON p.id = o.partner_id
                        LEFT JOIN service_category c ON c.id = o.category_id
                        WHERE o.partner_id = :partner
                        ORDER BY o.updated_at DESC, o.title_ru, o.id
                        """)
                .param("partner", partner.id())
                .query((rs, i) -> catalog.mapService(rs, "ru"))
                .list();
    }

    @PostMapping("/api/v1/partner/services")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<CatalogController.ServiceView> createService(
            @AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ServiceWrite body) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        requireActiveCategory(body.categoryId());
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                        INSERT INTO service_offer (
                            id, partner_id, category_id, city, title_ru, title_kk, title_en,
                            description_ru, description_kk, description_en, price_type, price_from_tenge,
                            duration_minutes, buffer_minutes, active)
                        VALUES (:id, :partner, :category, :city, :titleRu, :titleKk, :titleEn,
                            :descRu, :descKk, :descEn, :priceType, :price, :duration, :buffer, :active)
                        """)
                .param("id", id)
                .param("partner", partner.id())
                .param("category", body.categoryId())
                .param("city", partner.city())
                .param("titleRu", body.titleRu().strip())
                .param("titleKk", blankToNull(body.titleKk()))
                .param("titleEn", blankToNull(body.titleEn()))
                .param("descRu", blankToNull(body.descriptionRu()))
                .param("descKk", blankToNull(body.descriptionKk()))
                .param("descEn", blankToNull(body.descriptionEn()))
                .param("priceType", body.priceType())
                .param("price", body.priceFromTenge())
                .param("duration", body.durationMinutes())
                .param("buffer", body.bufferMinutes() == null ? 0 : body.bufferMinutes())
                .param("active", body.active())
                .update();
        return ResponseEntity.status(HttpStatus.CREATED).body(ownService(partner.id(), id));
    }

    @PutMapping("/api/v1/partner/services/{id}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    CatalogController.ServiceView updateService(
            @AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ServiceWrite body) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        requireActiveCategory(body.categoryId());
        int updated = jdbc.sql("""
                        UPDATE service_offer SET
                            category_id = :category, title_ru = :titleRu, title_kk = :titleKk, title_en = :titleEn,
                            description_ru = :descRu, description_kk = :descKk, description_en = :descEn,
                            price_type = :priceType, price_from_tenge = :price,
                            duration_minutes = :duration, buffer_minutes = :buffer, active = :active,
                            updated_at = current_timestamp
                        WHERE id = :id AND partner_id = :partner
                        """)
                .param("category", body.categoryId())
                .param("titleRu", body.titleRu().strip())
                .param("titleKk", blankToNull(body.titleKk()))
                .param("titleEn", blankToNull(body.titleEn()))
                .param("descRu", blankToNull(body.descriptionRu()))
                .param("descKk", blankToNull(body.descriptionKk()))
                .param("descEn", blankToNull(body.descriptionEn()))
                .param("priceType", body.priceType())
                .param("price", body.priceFromTenge())
                .param("duration", body.durationMinutes())
                .param("buffer", body.bufferMinutes() == null ? 0 : body.bufferMinutes())
                .param("active", body.active())
                .param("id", id)
                .param("partner", partner.id())
                .update();
        if (updated == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        }
        return ownService(partner.id(), id);
    }

    @GetMapping("/api/v1/partner/specialists")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional(readOnly = true)
    List<SpecialistView> specialists(@AuthenticationPrincipal Jwt jwt) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        return jdbc.sql("SELECT id, partner_id, name, photo_key, active, available, verified, restricted FROM specialist WHERE partner_id = :partner ORDER BY name, id")
                .param("partner", partner.id())
                .query((rs, i) -> mapSpecialist(rs))
                .list();
    }

    @PostMapping("/api/v1/partner/specialists")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<SpecialistView> createSpecialist(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody SpecialistWrite body) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO specialist (id, partner_id, name) VALUES (:id, :partner, :name)")
                .param("id", id).param("partner", partner.id()).param("name", body.name().strip()).update();
        SpecialistView created = jdbc.sql("SELECT id, partner_id, name, photo_key, active, available, verified, restricted FROM specialist WHERE id = :id AND partner_id = :partner")
                .param("id", id).param("partner", partner.id())
                .query((rs, i) -> mapSpecialist(rs))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }

    @PutMapping("/api/v1/partner/specialists/{id}/availability")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> specialistAvailability(
            @AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody AvailabilityWrite body) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        int updated = jdbc.sql("UPDATE specialist SET available = :available, updated_at = current_timestamp WHERE id = :id AND partner_id = :partner")
                .param("available", body.available()).param("id", id).param("partner", partner.id()).update();
        if (updated == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/api/v1/partner/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional(readOnly = true)
    List<ScheduleDay> schedule(@AuthenticationPrincipal Jwt jwt) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        return jdbc.sql("SELECT weekday, start_time, end_time FROM partner_schedule WHERE partner_id = :partner ORDER BY weekday")
                .param("partner", partner.id())
                .query((rs, i) -> new ScheduleDay(rs.getInt("weekday"), rs.getTime("start_time").toLocalTime(), rs.getTime("end_time").toLocalTime()))
                .list();
    }

    @PutMapping("/api/v1/partner/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> replaceSchedule(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ScheduleWrite body) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        var seen = new HashSet<Integer>();
        for (ScheduleDay day : body.days()) {
            if (!seen.add(day.weekday()) || !day.endTime().isAfter(day.startTime())) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_schedule", "Schedule days must be unique and end after start");
            }
        }
        jdbc.sql("DELETE FROM partner_schedule WHERE partner_id = :partner").param("partner", partner.id()).update();
        for (ScheduleDay day : body.days()) {
            jdbc.sql("INSERT INTO partner_schedule (partner_id, weekday, start_time, end_time) VALUES (:partner, :weekday, :start, :end)")
                    .param("partner", partner.id())
                    .param("weekday", day.weekday())
                    .param("start", day.startTime())
                    .param("end", day.endTime())
                    .update();
        }
        return ResponseEntity.noContent().build();
    }
}
