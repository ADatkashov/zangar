package com.zangar.homeservices.verification.api.business;

import com.zangar.homeservices.verification.application.VerificationApplicants;
import com.zangar.homeservices.verification.application.VerificationModels.Appeal;
import com.zangar.homeservices.verification.application.VerificationModels.Detail;
import com.zangar.homeservices.verification.application.VerificationModels.DocumentUpload;
import com.zangar.homeservices.verification.application.VerificationModels.NewDocument;
import com.zangar.homeservices.verification.application.VerificationModels.NewRequest;
import com.zangar.homeservices.verification.application.VerificationModels.Request;
import com.zangar.homeservices.verification.application.VerificationSubmissionService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** A company's own verification requests: owners act, owners and managers read. */
@RestController
@RequestMapping("/api/v1/partner/verifications")
class BusinessVerificationController {
    private static final String ROLE = "hasAuthority('ROLE_business')";
    private final VerificationSubmissionService service;
    private final VerificationApplicants applicants;

    BusinessVerificationController(VerificationSubmissionService service, VerificationApplicants applicants) {
        this.service = service;
        this.applicants = applicants;
    }

    @GetMapping
    @PreAuthorize(ROLE)
    List<Request> list(@AuthenticationPrincipal Jwt jwt) {
        return service.list(applicants.companyReader(jwt.getSubject()));
    }

    @PostMapping
    @PreAuthorize(ROLE)
    @ResponseStatus(HttpStatus.CREATED)
    Detail create(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody NewRequest body) {
        return service.create(applicants.companyOwner(jwt.getSubject()), body.type());
    }

    @GetMapping("/{id}")
    @PreAuthorize(ROLE)
    Detail detail(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.detail(applicants.companyReader(jwt.getSubject()), id);
    }

    @PostMapping("/{id}/documents")
    @PreAuthorize(ROLE)
    @ResponseStatus(HttpStatus.CREATED)
    DocumentUpload addDocument(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody NewDocument body) {
        return service.addDocument(applicants.companyOwner(jwt.getSubject()), id, body);
    }

    @PostMapping("/{id}/documents/{documentId}/confirm")
    @PreAuthorize(ROLE)
    Detail confirmDocument(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID documentId) {
        return service.confirmDocument(applicants.companyOwner(jwt.getSubject()), id, documentId);
    }

    @DeleteMapping("/{id}/documents/{documentId}")
    @PreAuthorize(ROLE)
    Detail removeDocument(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID documentId) {
        return service.removeDocument(applicants.companyOwner(jwt.getSubject()), id, documentId);
    }

    @PostMapping("/{id}/submit")
    @PreAuthorize(ROLE)
    Detail submit(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.submit(applicants.companyOwner(jwt.getSubject()), id);
    }

    @PostMapping("/{id}/appeal")
    @PreAuthorize(ROLE)
    Detail appeal(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Appeal body) {
        return service.appeal(applicants.companyOwner(jwt.getSubject()), id, body.reason());
    }
}
