package com.zangar.beauty.partner.api.business;

import com.zangar.beauty.media.application.ImageSpec;
import com.zangar.beauty.media.application.ImageUpload;
import com.zangar.beauty.partner.application.BusinessPartnerMediaService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
public class BusinessPartnerMediaController {
    private final BusinessPartnerMediaService media;

    public BusinessPartnerMediaController(BusinessPartnerMediaService media) {
        this.media = media;
    }

    @PostMapping("/api/v1/partner/specialists/{id}/photo")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ImageUpload specialistPhotoUpload(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        return media.prepareSpecialistPhoto(jwt, id, spec);
    }

    @PostMapping("/api/v1/partner/specialists/{id}/photo/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> specialistPhotoConfirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        media.confirmSpecialistPhoto(jwt, id, spec);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/api/v1/partner/logo")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ImageUpload logoUpload(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ImageSpec spec) {
        return media.prepareLogo(jwt, spec);
    }

    @PostMapping("/api/v1/partner/logo/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> logoConfirm(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ImageSpec spec) {
        media.confirmLogo(jwt, spec);
        return ResponseEntity.noContent().build();
    }
}
