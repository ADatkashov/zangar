package com.zangar.homeservices.specialists.api.control;

import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.ConnectionRequest;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.ConnectionRequestPage;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.DecisionInput;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.LinkInput;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.SpecialistService;
import com.zangar.homeservices.specialists.application.SpecialistDtos.ControlSpecialistView;
import com.zangar.homeservices.specialists.application.SpecialistDtos.CreateSpecialist;
import com.zangar.homeservices.specialists.application.SpecialistDtos.LinkSpecialist;
import com.zangar.homeservices.specialists.application.SpecialistDtos.Schedule;
import com.zangar.homeservices.specialists.application.SpecialistDtos.SpecialistView;
import com.zangar.homeservices.specialists.application.control.ControlRosterService;
import com.zangar.homeservices.specialists.application.control.ControlSpecialistService;
import com.zangar.homeservices.web.ControlPage;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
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
    private static final String CATALOG_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')";
    private static final String ORDERS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";
    private static final String PARTNERS_MANAGE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'PARTNERS_MANAGE')";

    private final ControlSpecialistService service;

    private final ControlRosterService roster;

    ControlSpecialistController(ControlSpecialistService service, ControlRosterService roster) {
        this.service = service;
        this.roster = roster;
    }

    @GetMapping("/api/v1/control/specialist-requests")
    @PreAuthorize(ORDERS_READ)
    ConnectionRequestPage requests(@RequestParam(required = false) String status,
                                   @RequestParam(defaultValue = "") String q,
                                   @RequestParam(required = false) UUID partnerId,
                                   @RequestParam(required = false) String city,
                                   @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return service.requests(status, q, partnerId, city, limit, offset);
    }

    @PostMapping("/api/v1/control/specialist-requests/{id}/decision")
    @PreAuthorize(PARTNERS_MANAGE)
    ConnectionRequest decide(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody DecisionInput body) {
        return service.decide(actor, id, body.decision(), body.reason());
    }

    @GetMapping("/api/v1/control/specialist-services")
    @PreAuthorize(ORDERS_READ)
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
    @PreAuthorize(CATALOG_WRITE)
    ResponseEntity<Void> link(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @PathVariable UUID offerId,
                              @Valid @RequestBody LinkInput body) {
        service.setLink(actor, id, offerId, body.active());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/api/v1/control/partners/{id}/specialists")
    @PreAuthorize(PARTNERS_MANAGE)
    ResponseEntity<SpecialistView> createSpecialist(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody CreateSpecialist body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(roster.createSpecialist(actor, id, body));
    }

    @GetMapping("/api/v1/control/partners/{id}/specialists")
    @PreAuthorize(ORDERS_READ)
    List<SpecialistView> controlSpecialists(@PathVariable UUID id) { return roster.controlSpecialists(id); }

    @GetMapping("/api/v1/control/specialists")
    @PreAuthorize(ORDERS_READ)
    List<ControlSpecialistView> controlSpecialists() { return roster.controlSpecialists(); }

    @PutMapping("/api/v1/control/partners/{id}/specialists/{specialistId}/account")
    @PreAuthorize(PARTNERS_MANAGE)
    SpecialistView linkSpecialist(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @PathVariable UUID specialistId,
                                  @Valid @RequestBody LinkSpecialist body) {
        return roster.linkSpecialist(actor, id, specialistId, body);
    }

    @GetMapping("/api/v1/control/specialists/{id}/schedule")
    @PreAuthorize(ORDERS_READ)
    Schedule controlSpecialistSchedule(@PathVariable UUID id) { return roster.controlSpecialistSchedule(id); }
}
