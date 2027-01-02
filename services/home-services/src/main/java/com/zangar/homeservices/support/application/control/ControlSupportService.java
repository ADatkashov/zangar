package com.zangar.homeservices.support.application.control;

import com.zangar.homeservices.support.application.SupportModels.ControlSupportView;
import com.zangar.homeservices.support.application.SupportModels.SupportView;
import com.zangar.homeservices.support.application.SupportRequestService;
import com.zangar.homeservices.support.application.control.ControlSupportDtos.*;
import com.zangar.homeservices.support.infrastructure.ControlSupportRepository;
import com.zangar.homeservices.support.infrastructure.SupportRequestRepository;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlQuery;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Support queue with SLA targets per priority and single-operator assignment. Replies stay in the existing support endpoints. */
@Service
public class ControlSupportService {
    private final ControlSupportRepository queue;
    private final SupportRequestRepository requests;

    public ControlSupportService(ControlSupportRepository queue, SupportRequestRepository requests) {
        this.queue = queue;
        this.requests = requests;
    }

    @Transactional(readOnly = true)
    public QueuePage queue(Jwt actor, String status, String priority, String category, String assignee, Boolean overdue, String q, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        require(status, Set.of("open", "answered"));
        require(priority, Set.of("high", "medium", "low"));
        require(assignee, Set.of("me", "unassigned"));
        require(category, Set.of("order", "payment", "app", "other"));
        String text = ControlQuery.text(q);
        var filter = new ControlSupportRepository.QueueFilter(status, priority, category, assignee, actor.getSubject(), overdue, text);
        var items = queue.queue(filter, limit, offset);
        long total = queue.total(filter);
        QueueCounts counts = queue.counts(actor.getSubject());
        return new QueuePage(total, counts, items);
    }

    @Transactional(readOnly = true)
    public Sla sla(int days) {
        if (days < 1 || days > 90) {
            throw ControlQuery.invalid("days must be 1 to 90");
        }
        var since = OffsetDateTime.now().minusDays(days);
        List<PriorityStat> stats = queue.priorityStats(since);
        return queue.sla(days, since, stats);
    }

    @Transactional
    public QueueItem assign(Jwt actor, UUID id, String assigneeSubject) {
        lock(id);
        String target = assigneeSubject == null || assigneeSubject.isBlank() ? null : assigneeSubject.strip();
        String name = null;
        if (target != null) {
            name = queue.activeOperatorName(target)
                    .orElse(target.equals(actor.getSubject()) ? displayName(actor) : null);
            if (name == null) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_assignee", "Assign yourself or an active Control operator");
            }
        }
        queue.assign(id, target, name);
        queue.audit(actor, target == null ? "support.unassign" : "support.assign", id);
        return queue.one(id);
    }

    @Transactional
    public QueueItem setPriority(Jwt actor, UUID id, String priority) {
        lock(id);
        queue.setPriority(id, priority);
        queue.audit(actor, "support.priority", id);
        return queue.one(id);
    }

    /** Internal notes (slot 073): operators only, oldest first. Customers and partners never see them. */
    @Transactional(readOnly = true)
    public NotePage notes(UUID id, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        exists(id);
        long total = queue.countNotes(id);
        List<Note> items = queue.notes(id, limit, offset);
        return new NotePage(total, items);
    }

    @Transactional
    public Note addNote(Jwt actor, UUID id, String body) {
        lock(id);
        UUID noteId = UUID.randomUUID();
        queue.insertNote(noteId, id, actor.getSubject(), displayName(actor), body.strip());
        queue.audit(actor, "support.note", id);
        return queue.note(noteId);
    }

    public List<ControlSupportView> controlQueue(String status) {
        return queue.requests(status);
    }

    @Transactional
    public SupportView reply(Jwt actor, UUID id, String text) {
        String reply = text.strip();
        if (reply.isEmpty()) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_reply", "Reply is required");
        int n = queue.answerOpen(id, reply);
        if (n == 0) {
            if (queue.countRequests(id) == 0) throw SupportRequestService.notFound();
            throw new ApiException(HttpStatus.CONFLICT, "already_answered", "Request is already answered");
        }
        queue.insertReplyMessage(id, reply);
        queue.audit(actor, "support.reply", id);
        return requests.get(id);
    }

    private void exists(UUID id) {
        queue.find(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "support_not_found", "Support request not found"));
    }

    private void lock(UUID id) {
        queue.lock(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "support_not_found", "Support request not found"));
    }

    private static String displayName(Jwt jwt) {
        String n = jwt.getClaimAsString("name");
        if (n == null || n.isBlank()) {
            n = jwt.getClaimAsString("preferred_username");
        }
        return n == null || n.isBlank() ? "Operator" : n.length() > 80 ? n.substring(0, 80) : n;
    }

    private static void require(String value, Set<String> allowed) {
        if (value != null && !value.isEmpty() && !allowed.contains(value)) {
            throw ControlQuery.invalid("Unknown filter value");
        }
    }
}
