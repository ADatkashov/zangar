package com.zangar.homeservices.catalog.api;

import com.zangar.homeservices.web.ApiException;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/**
 * Content shown on the service details screen, maintained by the owning partner (gallery, texts, price type, warranty, included works,
 * linked specialists and their public profile) and by Control (specialist verification). Images use the same two-step upload as other catalog
 * images; every upload has its own revision key, so a published image is never overwritten.
 */
@RestController
@RequestMapping("/api/v1")
class ServiceContentController {
    private final JdbcClient jdbc;
    private final CatalogImageController images;

    ServiceContentController(JdbcClient jdbc, CatalogImageController images) { this.jdbc = jdbc; this.images = images; }

    // ---- gallery -----------------------------------------------------------------------------------------------------

    @PostMapping("/partner/services/{id}/gallery")
    @PreAuthorize("hasAuthority('ROLE_business')")
    CatalogImageController.ImageUpload galleryUpload(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody CatalogImageController.ImageSpec spec) {
        images.ownOffer(images.partnerOf(jwt), id);
        return images.prepare("catalog/services/" + id + "/gallery", spec);
    }

    /** One gallery row as the owning partner sees it, including hidden rows (available=false) so they can be told apart. */
    record GalleryView(UUID id, String url, String revision, int order, boolean available) {}

    /** The own gallery in display order: confirmed uploads only (a reservation alone never becomes a row). */
    @GetMapping("/partner/services/{id}/gallery")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<GalleryView> gallery(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        images.ownOffer(images.partnerOf(jwt), id);
        return jdbc.sql("SELECT id, image_key, revision, sort_order, available FROM service_offer_image WHERE offer_id = :o ORDER BY sort_order, id")
                .param("o", id)
                .query((rs, i) -> new GalleryView(rs.getObject(1, UUID.class), images.imageUrl(rs.getString(2)), rs.getString(3), rs.getInt(4), rs.getBoolean(5))).list();
    }

    /** Hides one gallery image without deleting it (the same soft-hide the catalog read side honours). Idempotent. */
    @DeleteMapping("/partner/services/{id}/gallery/{imageId}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> galleryRemove(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID imageId) {
        images.ownOffer(images.partnerOf(jwt), id);
        int updated = jdbc.sql("UPDATE service_offer_image SET available = false WHERE id = :i AND offer_id = :o")
                .param("i", imageId).param("o", id).update();
        if (updated == 0) throw new ApiException(HttpStatus.NOT_FOUND, "gallery_image_not_found", "Gallery image not found");
        return ResponseEntity.noContent().build();
    }

    /** Idempotent per revision: confirming the same upload twice keeps one gallery row. New images go to the end of the gallery. */
    @PostMapping("/partner/services/{id}/gallery/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> galleryConfirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody CatalogImageController.ImageSpec spec) {
        images.ownOffer(images.partnerOf(jwt), id);
        String key = images.confirm("catalog/services/" + id + "/gallery", spec);
        jdbc.sql("INSERT INTO service_offer_image (id, offer_id, image_key, revision, sort_order)"
                        + " SELECT :id, :o, :k, :r, coalesce(max(sort_order) + 1, 0) FROM service_offer_image WHERE offer_id = :o"
                        + " ON CONFLICT (offer_id, revision) DO NOTHING")
                .param("id", UUID.randomUUID()).param("o", id).param("k", key).param("r", spec.revision()).update();
        return ResponseEntity.noContent().build();
    }

    // ---- texts, price type, warranty, included works ----------------------------------------------------------------

    record WorkItem(@NotBlank @Size(max = 160) String titleRu, @Size(max = 160) String titleKk, @Size(max = 160) String titleEn) {}

    record Content(@Size(max = 120) String titleKk, @Size(max = 120) String titleEn,
                   @Size(max = 500) String summaryKk, @Size(max = 500) String summaryEn,
                   @NotNull @Pattern(regexp = "fixed|from|negotiable|after_diagnostics") String priceType,
                   @Min(1) @Max(120) Integer warrantyMonths,
                   @NotNull @Size(max = 30) List<@NotNull @Valid WorkItem> works) {}

    private static String blankToNull(String s) { return s == null || s.isBlank() ? null : s.strip(); }

    /** Full replacement of the localised content. Works are matched by position, so repeating the call changes nothing. */
    @PutMapping("/partner/services/{id}/content")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> content(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Content body) {
        images.ownOffer(images.partnerOf(jwt), id);
        jdbc.sql("UPDATE service_offer SET title_kk = :tk, title_en = :te, summary_kk = :sk, summary_en = :se, price_type = :pt, warranty_months = :w, content_managed = true WHERE id = :id")
                .param("tk", blankToNull(body.titleKk())).param("te", blankToNull(body.titleEn()))
                .param("sk", blankToNull(body.summaryKk())).param("se", blankToNull(body.summaryEn()))
                .param("pt", body.priceType()).param("w", body.warrantyMonths()).param("id", id).update();
        List<UUID> existing = jdbc.sql("SELECT id FROM offer_work WHERE offer_id = :o AND active ORDER BY sort_order").param("o", id).query(UUID.class).list();
        for (int i = 0; i < body.works().size(); i++) {
            WorkItem w = body.works().get(i);
            if (i < existing.size()) {
                jdbc.sql("UPDATE offer_work SET title_ru = :r, title_kk = :k, title_en = :e WHERE id = :id")
                        .param("r", w.titleRu().strip()).param("k", blankToNull(w.titleKk())).param("e", blankToNull(w.titleEn())).param("id", existing.get(i)).update();
            } else {
                jdbc.sql("INSERT INTO offer_work (id, offer_id, title_ru, title_kk, title_en, sort_order) VALUES (:id, :o, :r, :k, :e, :n)")
                        .param("id", UUID.randomUUID()).param("o", id).param("r", w.titleRu().strip())
                        .param("k", blankToNull(w.titleKk())).param("e", blankToNull(w.titleEn())).param("n", i).update();
            }
        }
        for (int i = body.works().size(); i < existing.size(); i++) {
            jdbc.sql("UPDATE offer_work SET active = false WHERE id = :id").param("id", existing.get(i)).update();
        }
        return ResponseEntity.noContent().build();
    }

    // ---- specialists ------------------------------------------------------------------------------------------------

    private void ownSpecialist(UUID partner, UUID specialist) {
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM specialist WHERE id = :s AND partner_id = :p)").param("s", specialist).param("p", partner).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
    }

    /** Links one of the partner's own specialists to one of its services. Idempotent. */
    @PutMapping("/partner/services/{id}/specialists/{specialistId}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> link(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID specialistId) {
        UUID partner = images.partnerOf(jwt);
        images.ownOffer(partner, id);
        ownSpecialist(partner, specialistId);
        jdbc.sql("INSERT INTO offer_specialist (offer_id, specialist_id) VALUES (:o, :s) ON CONFLICT (offer_id, specialist_id) DO UPDATE SET active = true")
                .param("o", id).param("s", specialistId).update();
        return ResponseEntity.noContent().build();
    }

    @DeleteMapping("/partner/services/{id}/specialists/{specialistId}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> unlink(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID specialistId) {
        UUID partner = images.partnerOf(jwt);
        images.ownOffer(partner, id);
        ownSpecialist(partner, specialistId);
        jdbc.sql("UPDATE offer_specialist SET active = false WHERE offer_id = :o AND specialist_id = :s").param("o", id).param("s", specialistId).update();
        return ResponseEntity.noContent().build();
    }

    record Profile(@NotBlank @Size(max = 80) String specialtyRu, @Size(max = 80) String specialtyKk, @Size(max = 80) String specialtyEn,
                   @NotNull @Min(0) @Max(60) Integer experienceYears) {}

    @PutMapping("/partner/specialists/{id}/profile")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> profile(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Profile body) {
        ownSpecialist(images.partnerOf(jwt), id);
        jdbc.sql("UPDATE specialist SET specialty_ru = :r, specialty_kk = :k, specialty_en = :e, experience_years = :y WHERE id = :id")
                .param("r", body.specialtyRu().strip()).param("k", blankToNull(body.specialtyKk())).param("e", blankToNull(body.specialtyEn()))
                .param("y", body.experienceYears()).param("id", id).update();
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/partner/specialists/{id}/photo")
    @PreAuthorize("hasAuthority('ROLE_business')")
    CatalogImageController.ImageUpload photoUpload(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody CatalogImageController.ImageSpec spec) {
        ownSpecialist(images.partnerOf(jwt), id);
        return images.prepare("catalog/specialists/" + id, spec);
    }

    @PostMapping("/partner/specialists/{id}/photo/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> photoConfirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody CatalogImageController.ImageSpec spec) {
        ownSpecialist(images.partnerOf(jwt), id);
        String key = images.confirm("catalog/specialists/" + id, spec);
        jdbc.sql("UPDATE specialist SET photo_key = :k WHERE id = :id").param("k", key).param("id", id).update();
        return ResponseEntity.noContent().build();
    }

    record Verification(@NotNull Boolean verified) {}

    /** Only Control can mark a specialist's profile as verified. Idempotent. */
    @PutMapping("/control/specialists/{id}/verification")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ResponseEntity<Void> verify(@PathVariable UUID id, @Valid @RequestBody Verification body) {
        if (jdbc.sql("UPDATE specialist SET verified = :v WHERE id = :id").param("v", body.verified()).param("id", id).update() == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
        return ResponseEntity.noContent().build();
    }

    record Restriction(@NotNull Boolean restricted) {}

    /**
     * Only Control can temporarily restrict a specialist account (ref 8, ADR-011): every Pro
     * endpoint except support answers 403 account_restricted while set. Idempotent; distinct
     * from the company's own deactivation (active=false).
     */
    @PutMapping("/control/specialists/{id}/restriction")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ResponseEntity<Void> restrict(@PathVariable UUID id, @Valid @RequestBody Restriction body) {
        if (jdbc.sql("UPDATE specialist SET restricted = :r WHERE id = :id").param("r", body.restricted()).param("id", id).update() == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
        return ResponseEntity.noContent().build();
    }
}
