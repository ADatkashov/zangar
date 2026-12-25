package com.zangar.homeservices.specialists.api.control;

import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.ConnectionRequest;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.ConnectionRequestPage;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.DecisionInput;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.LinkInput;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.SpecialistService;
import com.zangar.homeservices.specialists.application.ControlSpecialistService;
import com.zangar.homeservices.web.ControlPage;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Control specialists: connection request queue (027) and specialist services (032). */
@RestController
class ControlSpecialistController {
    private final ControlSpecialistService service;

    ControlSpecialistController(ControlSpecialistService service) {
        this.service = service;
    }

    @GetMapping("/api/v1/control/specialist-requests")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ConnectionRequestPage requests(@RequestParam(required = false) String status,
                                   @RequestParam(defaultValue = "") String q,
                                   @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return service.requests(status, q, limit, offset);
    }

    @PostMapping("/api/v1/control/specialist-requests/{id}/decision")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ConnectionRequest decide(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody DecisionInput body) {
        return service.decide(actor, id, body.decision(), body.reason());
    }

    @GetMapping("/api/v1/control/specialist-services")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ControlPage<SpecialistService> services(@RequestParam(defaultValue = "") String q,
                                            @RequestParam(required = false) UUID specialistId,
                                            @RequestParam(required = false) UUID categoryId,
                                            @RequestParam(required = false) String status,
                                            @RequestParam(defaultValue = "title") String sort,
                                            @RequestParam(defaultValue = "false") boolean descending,
                                            @RequestParam(defaultValue = "20") int limit,
                                            @RequestParam(defaultValue = "0") int offset) {
        return service.services(q, specialistId, categoryId, status, sort, descending, limit, offset);
    }

    @PutMapping("/api/v1/control/specialists/{id}/services/{offerId}")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ResponseEntity<Void> link(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @PathVariable UUID offerId,
                              @Valid @RequestBody LinkInput body) {
        service.setLink(actor, id, offerId, body.active());
        return ResponseEntity.noContent().build();
    }
}
