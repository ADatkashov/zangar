package com.zangar.homeservices.verification.api.control;

import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.verification.application.VerificationModels.Decision;
import com.zangar.homeservices.verification.application.VerificationModels.Detail;
import com.zangar.homeservices.verification.application.VerificationModels.Request;
import com.zangar.homeservices.verification.application.VerificationExpiry;
import com.zangar.homeservices.verification.application.VerificationReviewService;
import com.zangar.homeservices.web.ControlPage;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control's verification queue and manual decisions. */
@RestController
@RequestMapping("/api/v1/control/verifications")
class ControlVerificationController {
    private static final String READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'VERIFICATION_READ')";
    private static final String MANAGE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'VERIFICATION_MANAGE')";

    private final VerificationReviewService service;

    private final VerificationExpiry expiry;

    ControlVerificationController(VerificationReviewService service, VerificationExpiry expiry) {
        this.service = service;
        this.expiry = expiry;
    }

    @GetMapping
    @PreAuthorize(READ)
    ControlPage<Request> queue(@RequestParam(required = false) String status, @RequestParam(required = false) String subjectType,
                               @RequestParam(required = false) String type, @RequestParam(required = false) String q,
                               @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return service.queue(status, subjectType, type, q, limit, offset);
    }

    @GetMapping("/{id}")
    @PreAuthorize(READ)
    Detail detail(@PathVariable UUID id) {
        return service.detail(id);
    }

    /** Documents are personal data: opening one needs the deciding permission. */
    @GetMapping("/{id}/documents/{documentId}/view")
    @PreAuthorize(MANAGE)
    PhotoStorage.UploadTarget view(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID documentId) {
        return service.documentLink(jwt, id, documentId);
    }

    @PostMapping("/{id}/decision")
    @PreAuthorize(MANAGE)
    Detail decide(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Decision body) {
        expiry.lapse(id); // recorded first: a decision on a lapsed approval then answers stale_request and shows it as expired
        return service.decide(jwt, id, body);
    }
}
