package com.zangar.homeservices.support.api.control;

import com.zangar.homeservices.support.application.ControlSupportDtos.*;
import com.zangar.homeservices.support.application.ControlSupportService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control support queue with SLA (074) and assignment (075). */
@RestController
@RequestMapping("/api/v1/control")
class ControlSupportController {
    private static final String NOTES = "hasAuthority('ROLE_control') and @operators.can(authentication, 'DISPUTES_RESOLVE')";

    private final ControlSupportService service;

    ControlSupportController(ControlSupportService service) {
        this.service = service;
    }

    @GetMapping("/support/queue")
    @PreAuthorize("hasAuthority('ROLE_control')")
    QueuePage queue(@AuthenticationPrincipal Jwt actor, @RequestParam(required = false) String status, @RequestParam(required = false) String priority,
                    @RequestParam(required = false) String assignee, @RequestParam(required = false) Boolean overdue,
                    @RequestParam(required = false) String category,
                    @RequestParam(defaultValue = "") String q, @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return service.queue(actor, status, priority, category, assignee, overdue, q, limit, offset);
    }

    @GetMapping("/support/sla")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Sla sla(@RequestParam(defaultValue = "30") int days) {
        return service.sla(days);
    }

    @PutMapping("/support-requests/{id}/assignment")
    @PreAuthorize("hasAuthority('ROLE_control')")
    QueueItem assign(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody AssignmentInput body) {
        return service.assign(actor, id, body.assigneeSubject());
    }

    @PutMapping("/support-requests/{id}/priority")
    @PreAuthorize("hasAuthority('ROLE_control')")
    QueueItem priority(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody PriorityInput body) {
        return service.setPriority(actor, id, body.priority());
    }

    @GetMapping("/support-requests/{id}/notes")
    @PreAuthorize(NOTES)
    NotePage notes(@PathVariable UUID id, @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return service.notes(id, limit, offset);
    }

    @PostMapping("/support-requests/{id}/notes")
    @PreAuthorize(NOTES)
    @ResponseStatus(HttpStatus.CREATED)
    Note addNote(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody NoteInput body) {
        return service.addNote(actor, id, body.body());
    }
}
