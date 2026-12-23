package com.zangar.homeservices.booking;

import com.zangar.homeservices.operators.ControlAuditLog;
import com.zangar.homeservices.operators.OperatorGuard;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Operator actions on an order (slots 044, 045, 046; ADR-018). Writes need DISPUTES_RESOLVE, reading needs ORDERS_READ. */
@RestController
@RequestMapping("/api/v1/control/booking-requests/{id}")
class ControlOrderActionsController {
    record CancelBody(@NotNull String category, @NotNull @Size(max = 300) String reason) {}

    record RescheduleBody(@NotNull OffsetDateTime slot, @NotNull @Size(max = 300) String reason) {}

    record NoteBody(@NotNull @Size(max = 1000) String body) {}

    private static final String WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'DISPUTES_RESOLVE')";
    private static final String READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    private final ControlOrderActionService actions;
    private final ControlOrderCommunications communications;
    private final ControlAuditLog audit;
    private final OperatorGuard guard;

    ControlOrderActionsController(ControlOrderActionService actions, ControlOrderCommunications communications, ControlAuditLog audit, OperatorGuard guard) {
        this.actions = actions;
        this.communications = communications;
        this.audit = audit;
        this.guard = guard;
    }

    @PostMapping("/cancel")
    @PreAuthorize(WRITE)
    @org.springframework.transaction.annotation.Transactional
    ControlOrderActionService.Result cancel(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id,
                                            @RequestHeader(value = "Idempotency-Key", required = false) String key, @Valid @RequestBody CancelBody body) {
        var r = actions.cancel(actor.getSubject(), key, id, body.category(), body.reason());
        if (!r.replayed()) audit.record(actor, guard.roleOrDeny(actor), "order.cancel", "order", id.toString(), null, Map.of("status", r.status(), "category", body.category()), body.reason());
        return r;
    }

    @PostMapping("/reschedule")
    @PreAuthorize(WRITE)
    @org.springframework.transaction.annotation.Transactional
    ControlOrderActionService.Result reschedule(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id,
                                                @RequestHeader(value = "Idempotency-Key", required = false) String key, @Valid @RequestBody RescheduleBody body) {
        var r = actions.reschedule(actor.getSubject(), key, id, body.slot(), body.reason());
        if (!r.replayed()) audit.record(actor, guard.roleOrDeny(actor), "order.reschedule", "order", id.toString(), null, Map.of("status", r.status(), "slotStart", String.valueOf(r.slotStart())), body.reason());
        return r;
    }

    @GetMapping("/communications")
    @PreAuthorize(READ)
    ControlOrderCommunications.Feed communications(@PathVariable UUID id) {
        return communications.feed(id);
    }

    @PostMapping("/notes")
    @PreAuthorize(WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    @org.springframework.transaction.annotation.Transactional
    ControlOrderCommunications.Item note(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody NoteBody body) {
        var item = communications.addNote(actor.getSubject(), id, body.body());
        audit.record(actor, guard.roleOrDeny(actor), "order.note", "order", id.toString(), null, Map.of("length", body.body().strip().length()), null);
        return item;
    }
}
