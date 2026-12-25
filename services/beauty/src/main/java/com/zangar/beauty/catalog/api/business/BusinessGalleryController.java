package com.zangar.beauty.catalog.api.business;

import com.zangar.beauty.catalog.application.ServiceGalleryService;
import com.zangar.beauty.catalog.domain.GalleryView;
import com.zangar.beauty.media.application.ImageSpec;
import com.zangar.beauty.media.application.ImageUpload;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
public class BusinessGalleryController {
    private final ServiceGalleryService gallery;

    public BusinessGalleryController(ServiceGalleryService gallery) {
        this.gallery = gallery;
    }

    @PostMapping("/api/v1/partner/services/{id}/gallery")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ImageUpload galleryUpload(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        return gallery.prepareUpload(jwt, id, spec);
    }

    @GetMapping("/api/v1/partner/services/{id}/gallery")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional(readOnly = true)
    List<GalleryView> gallery(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return gallery.list(jwt, id);
    }

    @PostMapping("/api/v1/partner/services/{id}/gallery/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> galleryConfirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        gallery.confirm(jwt, id, spec);
        return ResponseEntity.noContent().build();
    }

    @DeleteMapping("/api/v1/partner/services/{id}/gallery/{imageId}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> galleryRemove(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID imageId) {
        gallery.remove(jwt, id, imageId);
        return ResponseEntity.noContent().build();
    }
}
