package com.zangar.homeservices.catalog.api;

import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlAudit;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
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
 * Cover images of catalog services (the owning partner) and Home banners (Control), kept in the private object-storage bucket.
 * Two steps like evidence photos: ask for an upload URL, PUT the bytes, then confirm; the image becomes visible only after the storage
 * confirms the object. The server picks the key; the client never chooses a path.
 */
@RestController
@RequestMapping("/api/v1")
class CatalogImageController {
    private final JdbcClient jdbc;
    private final PhotoStorage storage;

    CatalogImageController(JdbcClient jdbc, PhotoStorage storage) { this.jdbc = jdbc; this.storage = storage; }

    record ImageSpec(@NotBlank @Pattern(regexp = "image/jpeg|image/png|image/webp") String contentType,
                     @NotNull @Min(1) @Max(2097152) Integer sizeBytes,
                     @Pattern(regexp = "^[a-f0-9]{12}$") String revision) {}

    /** [revision] names the uploaded object: every upload gets its own key, so a replacement never overwrites the published cover. */
    record ImageUpload(String uploadUrl, String expiresAt, String revision) {}

    UUID partnerOf(Jwt jwt) {
        return jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", jwt.getSubject()).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked"));
    }

    void ownOffer(UUID partner, UUID offer) {
        boolean own = jdbc.sql("SELECT count(*) FROM service_offer WHERE id = :o AND partner_id = :p").param("o", offer).param("p", partner).query(Long.class).single() > 0;
        if (!own) throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
    }

    /** Short-lived read URL for a stored key; null when storage is not enabled or the key is absent, never a made-up URL. */
    String imageUrl(String key) {
        if (key == null) return null;
        try {
            return storage.viewUrl(key).url();
        } catch (ApiException e) {
            return null;
        }
    }

    ImageUpload prepare(String base, ImageSpec spec) {
        String revision = UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        PhotoStorage.UploadTarget t = storage.prepareUpload(base + "/" + revision, spec.contentType(), spec.sizeBytes());
        return new ImageUpload(t.url(), t.expiresAt().toString(), revision);
    }

    /** Returns the key of the uploaded object once storage holds it; the published image_key changes only after this succeeds. */
    String confirm(String base, ImageSpec spec) {
        if (spec.revision() == null) throw new ApiException(HttpStatus.BAD_REQUEST, "revision_required", "Confirm with the revision returned by the upload request");
        String key = base + "/" + spec.revision();
        if (!storage.confirmUpload(key, spec.contentType(), spec.sizeBytes())) {
            throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
        }
        return key;
    }

    @PostMapping("/partner/services/{id}/image")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ImageUpload serviceImage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        ownOffer(partnerOf(jwt), id);
        return prepare("catalog/services/" + id, spec);
    }

    @PostMapping("/partner/services/{id}/image/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> confirmServiceImage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        ownOffer(partnerOf(jwt), id);
        String key = confirm("catalog/services/" + id, spec);
        jdbc.sql("UPDATE service_offer SET image_key = :k WHERE id = :id").param("k", key).param("id", id).update();
        return ResponseEntity.noContent().build();
    }

    private void bannerExists(UUID id) {
        if (jdbc.sql("SELECT count(*) FROM home_banner WHERE id = :id").param("id", id).query(Long.class).single() == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "banner_not_found", "Banner not found");
        }
    }

    @PostMapping("/control/banners/{id}/image")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ImageUpload bannerImage(@PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        bannerExists(id);
        return prepare("catalog/banners/" + id, spec);
    }

    @PostMapping("/control/banners/{id}/image/confirm")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ResponseEntity<Void> confirmBannerImage(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        bannerExists(id);
        String key = confirm("catalog/banners/" + id, spec);
        jdbc.sql("UPDATE home_banner SET image_key = :k WHERE id = :id").param("k", key).param("id", id).update();
        ControlAudit.record(jdbc, actor, "banner.image", id);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/control/categories/{id}/image")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ImageUpload categoryImage(@PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM service_category WHERE id = :id)")
                .param("id", id).query(Boolean.class).single()) throw categoryNotFound();
        return prepare("catalog/categories/" + id, spec);
    }

    @PostMapping("/control/categories/{id}/image/confirm")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ResponseEntity<Void> confirmCategoryImage(@PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM service_category WHERE id = :id)")
                .param("id", id).query(Boolean.class).single()) throw categoryNotFound();
        String key = confirm("catalog/categories/" + id, spec);
        jdbc.sql("UPDATE service_category SET image_key = :key WHERE id = :id")
                .param("key", key).param("id", id).update();
        return ResponseEntity.noContent().build();
    }

    private ApiException categoryNotFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "category_not_found", "Category not found");
    }

    record Featured(@NotNull Boolean featured) {}

    /** Control curates which services lead the Home "popular" list. Idempotent. */
    @PutMapping("/control/services/{id}/featured")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ResponseEntity<Void> setFeatured(@PathVariable UUID id, @Valid @RequestBody Featured body) {
        if (jdbc.sql("UPDATE service_offer SET featured = :f WHERE id = :id").param("f", body.featured()).param("id", id).update() == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        }
        return ResponseEntity.noContent().build();
    }
}
