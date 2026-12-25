package com.zangar.beauty.partner.api.business;

import com.zangar.beauty.partner.application.AvailabilityWrite;
import com.zangar.beauty.partner.application.BusinessSpecialistService;
import com.zangar.beauty.partner.application.SpecialistWrite;
import com.zangar.beauty.partner.domain.SpecialistView;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
public class BusinessSpecialistController {
    private final BusinessSpecialistService specialists;

    public BusinessSpecialistController(BusinessSpecialistService specialists) {
        this.specialists = specialists;
    }

    @GetMapping("/api/v1/partner/specialists")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional(readOnly = true)
    List<SpecialistView> specialists(@AuthenticationPrincipal Jwt jwt) {
        return specialists.specialists(jwt);
    }

    @PostMapping("/api/v1/partner/specialists")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<SpecialistView> createSpecialist(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody SpecialistWrite body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(specialists.create(jwt, body));
    }

    @PutMapping("/api/v1/partner/specialists/{id}/availability")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> specialistAvailability(
            @AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody AvailabilityWrite body) {
        specialists.setAvailability(jwt, id, body);
        return ResponseEntity.noContent().build();
    }
}
