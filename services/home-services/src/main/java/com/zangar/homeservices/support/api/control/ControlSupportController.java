package com.zangar.homeservices.support.api.control;

import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageInput;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.support.application.SupportModels.ControlSupportView;
import com.zangar.homeservices.support.application.SupportModels.SupportView;
import com.zangar.homeservices.support.application.SupportPhotoService;
import com.zangar.homeservices.support.application.SupportRequestService;
import com.zangar.homeservices.support.application.control.ControlSupportDtos.*;
import com.zangar.homeservices.support.application.control.ControlSupportService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control support: the request queue, replies and threads, the SLA queue (074) and assignment (075). */
@RestController
@RequestMapping("/api/v1/control")
class ControlSupportController {
    private static final String DISPUTES_RESOLVE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'DISPUTES_RESOLVE')";

    record ReplyInput(@NotBlank @Size(max = 1000) String reply) {}

    private static final String NOTES = "hasAuthority('ROLE_control') and @operators.can(authentication, 'DISPUTES_RESOLVE')";

    private final ControlSupportService service;
    private final SupportRequestService requests;
    private final SupportPhotoService photos;

    ControlSupportController(ControlSupportService service, SupportRequestService requests, SupportPhotoService photos) {
        this.service = service;
        this.requests = requests;
        this.photos = photos;
    }

    @GetMapping("/support/queue")
    @PreAuthorize(DISPUTES_RESOLVE)
    QueuePage queue(@AuthenticationPrincipal Jwt actor, @RequestParam(required = false) String status, @RequestParam(required = false) String priority,
                    @RequestParam(required = false) String assignee, @RequestParam(required = false) Boolean overdue,
                    @RequestParam(required = false) String category,
                    @RequestParam(defaultValue = "") String q, @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return service.queue(actor, status, priority, category, assignee, overdue, q, limit, offset);
    }

    @GetMapping("/support/sla")
    @PreAuthorize(DISPUTES_RESOLVE)
    Sla sla(@RequestParam(defaultValue = "30") int days) {
        return service.sla(days);
    }

    @PutMapping("/support-requests/{id}/assignment")
    @PreAuthorize(DISPUTES_RESOLVE)
    QueueItem assign(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody AssignmentInput body) {
        return service.assign(actor, id, body.assigneeSubject());
    }

    @PutMapping("/support-requests/{id}/priority")
    @PreAuthorize(DISPUTES_RESOLVE)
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

    @GetMapping("/support-requests")
    @PreAuthorize(DISPUTES_RESOLVE)
    List<ControlSupportView> queue(@RequestParam(required = false) @Pattern(regexp = "open|answered") String status) { return service.controlQueue(status); }

    @PostMapping("/support-requests/{id}/reply")
    @PreAuthorize(DISPUTES_RESOLVE)
    SupportView reply(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ReplyInput in) { return service.reply(actor, id, in.reply()); }

    @GetMapping("/support-requests/{id}/messages")
    @PreAuthorize(DISPUTES_RESOLVE)
    List<ThreadMessageView> controlMessages(@PathVariable UUID id) { return requests.controlMessages(id); }

    @PostMapping("/support-requests/{id}/messages")
    @PreAuthorize(DISPUTES_RESOLVE)
    ResponseEntity<ThreadMessageView> controlPostMessage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ThreadMessageInput in) {
        var r = requests.postMessage(jwt.getSubject(), "control", id, in);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

    @GetMapping("/support-requests/{id}/photos/{photoId}/view")
    @PreAuthorize(DISPUTES_RESOLVE)
    PhotoViewUrl controlPhotoUrl(@PathVariable UUID id, @PathVariable UUID photoId) {
        return photos.controlPhotoUrl(id, photoId);
    }
}
