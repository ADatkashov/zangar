package com.zangar.beauty.partner;

import com.zangar.beauty.catalog.CatalogController;
import com.zangar.beauty.media.PhotoStorage;
import com.zangar.beauty.security.TenantAccess;
import com.zangar.beauty.web.ApiException;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

/**
 * Salon catalog media. Two steps like evidence photos: ask for an upload URL, PUT the
 * bytes, then confirm; an image becomes visible only after storage confirms the object.
 * The server picks every key; clients receive short-lived signed view URLs only.
 */
@RestController
public class MediaController {
    private final JdbcClient jdbc;
    private final TenantAccess tenants;
    private final CatalogController catalog;
    private final PhotoStorage storage;

    public MediaController(JdbcClient jdbc, TenantAccess tenants, CatalogController catalog, PhotoStorage storage) {
        this.jdbc = jdbc;
        this.tenants = tenants;
        this.catalog = catalog;
        this.storage = storage;
    }

    public record ImageSpec(
            @NotBlank @Pattern(regexp = "image/jpeg|image/png|image/webp") String contentType,
            @NotNull @Min(1) @Max(2_097_152) Integer sizeBytes,
            @Pattern(regexp = "^[a-f0-9]{12}$") String revision) {}

    public record ImageUpload(String uploadUrl, String expiresAt, String revision) {}

    public record GalleryView(UUID id, String url, String revision, int order, boolean available) {}

    private void ownService(UUID partnerId, UUID serviceId) {
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM service_offer WHERE id = :id AND partner_id = :partner)")
                .param("id", serviceId).param("partner", partnerId).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        }
    }

    private void ownSpecialist(UUID partnerId, UUID specialistId) {
        if (!tenants.ownSpecialist(partnerId, specialistId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
    }

    private ImageUpload prepare(String base, ImageSpec spec) {
        String revision = UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        PhotoStorage.UploadTarget target = storage.prepareUpload(base + "/" + revision, spec.contentType(), spec.sizeBytes());
        return new ImageUpload(target.url(), target.expiresAt().toString(), revision);
    }

    private String confirm(String base, ImageSpec spec) {
        if (spec.revision() == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "revision_required", "Confirm with the revision returned by the upload request");
        }
        String key = base + "/" + spec.revision();
        if (!storage.confirmUpload(key, spec.contentType(), spec.sizeBytes())) {
            throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
        }
        return key;
    }

    @PostMapping("/api/v1/partner/services/{id}/gallery")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ImageUpload galleryUpload(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        ownService(tenants.partnerOf(jwt).id(), id);
        return prepare("catalog/services/" + id, spec);
    }

    @GetMapping("/api/v1/partner/services/{id}/gallery")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional(readOnly = true)
    List<GalleryView> gallery(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        ownService(tenants.partnerOf(jwt).id(), id);
        return jdbc.sql("SELECT id, image_key, revision, sort_order, available FROM service_offer_image WHERE offer_id = :id ORDER BY sort_order, id")
                .param("id", id)
                .query((rs, i) -> new GalleryView(
                        rs.getObject("id", UUID.class), catalog.imageUrl(rs.getString("image_key")),
                        rs.getString("revision"), rs.getInt("sort_order"), rs.getBoolean("available")))
                .list();
    }

    @PostMapping("/api/v1/partner/services/{id}/gallery/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> galleryConfirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        ownService(tenants.partnerOf(jwt).id(), id);
        String key = confirm("catalog/services/" + id, spec);
        jdbc.sql("""
                        INSERT INTO service_offer_image (id, offer_id, image_key, revision, sort_order)
                        SELECT :newId, :offer, :key, :revision, coalesce(max(sort_order) + 1, 0)
                        FROM service_offer_image WHERE offer_id = :offer
                        ON CONFLICT (offer_id, revision) DO NOTHING
                        """)
                .param("newId", UUID.randomUUID())
                .param("offer", id)
                .param("key", key)
                .param("revision", spec.revision())
                .update();
        return ResponseEntity.noContent().build();
    }

    @DeleteMapping("/api/v1/partner/services/{id}/gallery/{imageId}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> galleryRemove(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID imageId) {
        ownService(tenants.partnerOf(jwt).id(), id);
        int updated = jdbc.sql("UPDATE service_offer_image SET available = false WHERE id = :image AND offer_id = :offer")
                .param("image", imageId).param("offer", id).update();
        if (updated == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "gallery_image_not_found", "Gallery image not found");
        }
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/api/v1/partner/specialists/{id}/photo")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ImageUpload specialistPhotoUpload(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        ownSpecialist(tenants.partnerOf(jwt).id(), id);
        return prepare("catalog/specialists/" + id, spec);
    }

    @PostMapping("/api/v1/partner/specialists/{id}/photo/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> specialistPhotoConfirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        ownSpecialist(tenants.partnerOf(jwt).id(), id);
        String key = confirm("catalog/specialists/" + id, spec);
        jdbc.sql("UPDATE specialist SET photo_key = :key, updated_at = current_timestamp WHERE id = :id")
                .param("key", key).param("id", id).update();
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/api/v1/partner/logo")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ImageUpload logoUpload(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ImageSpec spec) {
        UUID partnerId = tenants.partnerOf(jwt).id();
        return prepare("catalog/partners/" + partnerId, spec);
    }

    @PostMapping("/api/v1/partner/logo/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> logoConfirm(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ImageSpec spec) {
        UUID partnerId = tenants.partnerOf(jwt).id();
        String key = confirm("catalog/partners/" + partnerId, spec);
        jdbc.sql("UPDATE partner SET logo_key = :key, updated_at = current_timestamp WHERE id = :id")
                .param("key", key).param("id", partnerId).update();
        return ResponseEntity.noContent().build();
    }
}
