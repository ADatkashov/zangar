package com.zangar.homeservices.jobs.application;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.application.BookingRecords;
import com.zangar.homeservices.booking.domain.BookingScope;
import com.zangar.homeservices.specialists.application.SpecialistAccess;
import com.zangar.homeservices.jobs.application.WorkReportDtos.*;
import com.zangar.homeservices.jobs.infrastructure.WorkReportRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Work stages and the master comment of an order in execution (ref 24). Written by the assigned specialist or the company; read by the customer too. */
@Service
public class WorkReportService {
    /** Stages and the comment can change from acceptance until the work is finished. */
    static final Set<String> WRITABLE = Set.of("accepted", "en_route", "arrived", "in_progress");
    private static final String PRO = "pro", BUSINESS = "business";

    private final BookingRecords bookings;
    private final SpecialistAccess specialists;
    private final BookingAccess access;
    private final WorkReportRepository repo;

    WorkReportService(BookingRecords bookings, SpecialistAccess specialists, BookingAccess access, WorkReportRepository repo) {
        this.bookings = bookings;
        this.specialists = specialists;
        this.access = access;
        this.repo = repo;
    }

    /** The resolved caller: which audit role it writes as, and the booking status it saw. */
    private record Caller(String role, String status) {}

    private Caller pro(String subject, UUID id) {
        return new Caller(PRO, bookings.proJob(specialists.specialist(subject), id).orElseThrow(BookingAccess::notFound).status());
    }

    private Caller partner(String subject, UUID id) {
        return new Caller(BUSINESS, access.writableBooking(subject, id).status());
    }

    // ---- reads ----------------------------------------------------------------------------------------------------

    private WorkReport report(UUID id) {
        return new WorkReport(repo.stages(id), repo.masterComment(id).orElse(null));
    }

    public WorkReport proReport(String subject, UUID id) {
        bookings.proJob(specialists.specialist(subject), id).orElseThrow(BookingAccess::notFound);
        return report(id);
    }

    public WorkReport consumerReport(String consumer, UUID id) {
        bookings.consumerBooking(consumer, id).orElseThrow(BookingAccess::notFound);
        return report(id);
    }

    public WorkReport partnerReport(String subject, UUID id) {
        access.readableBooking(subject, id);
        return report(id);
    }

    // ---- writes ---------------------------------------------------------------------------------------------------

    @Transactional
    public StageView addStage(String subject, boolean asPro, UUID id, AddStage req, String idempotencyKey) {
        Caller c = asPro ? pro(subject, id) : partner(subject, id);
        bookings.lock(id);
        String key = idempotencyKey == null || idempotencyKey.isBlank() ? null : idempotencyKey.strip();
        if (key != null && key.length() > 64) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_idempotency_key", "The idempotency key is too long");
        }
        if (key != null) {
            var replay = repo.stageByKey(id, key);
            if (replay.isPresent()) return replay.get();
        }
        requireWritable(c, id);
        if (repo.stageCount(id) >= WorkReportRepository.MAX_STAGES) {
            throw new ApiException(HttpStatus.CONFLICT, "stage_limit", "Too many work stages for this order");
        }
        String title = req.title().strip();
        if (title.isEmpty()) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_stage", "The stage title is empty");
        UUID sid = repo.insertStage(id, title, key, c.role());
        bookings.addEvent(id, c.role(), subject, "stage_added", c.status(), c.status(), title);
        return repo.stage(id, sid).orElseThrow();
    }

    @Transactional
    public StageView updateStage(String subject, boolean asPro, UUID id, UUID stageId, UpdateStage req) {
        Caller c = asPro ? pro(subject, id) : partner(subject, id);
        bookings.lock(id);
        StageView stage = repo.stage(id, stageId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "stage_not_found", "Stage not found"));
        String title = req.title() == null ? null : req.title().strip();
        if (title != null && title.isEmpty()) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_stage", "The stage title is empty");
        if (title == null && req.status() == null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_stage", "Send a title or a status");
        }
        boolean rename = title != null && !title.equals(stage.title());
        boolean move = req.status() != null && !req.status().equals(stage.status());
        if (!rename && !move) return stage; // idempotent replay
        requireWritable(c, id);
        if (move && !forward(stage.status(), req.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "A stage only moves forward");
        }
        if (rename && "done".equals(stage.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "A finished stage cannot be renamed");
        }
        repo.updateStage(stageId, rename ? title : null, move ? req.status() : null);
        if (move) bookings.addEvent(id, c.role(), subject, "done".equals(req.status()) ? "stage_done" : "stage_started", c.status(), c.status(), stage.title());
        if (rename) bookings.addEvent(id, c.role(), subject, "stage_renamed", c.status(), c.status(), title);
        return repo.stage(id, stageId).orElseThrow();
    }

    @Transactional
    public MasterComment setMasterComment(String subject, boolean asPro, UUID id, SetMasterComment req) {
        Caller c = asPro ? pro(subject, id) : partner(subject, id);
        bookings.lock(id);
        String text = req.comment().strip();
        if (text.isEmpty()) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_comment", "The comment is empty");
        var current = repo.masterComment(id);
        if (current.isPresent() && current.get().comment().equals(text)) return current.get(); // idempotent replay
        requireWritable(c, id);
        repo.upsertMasterComment(id, text, c.role());
        bookings.addEvent(id, c.role(), subject, "master_comment", c.status(), c.status(), text.length() > 280 ? text.substring(0, 280) : text);
        return repo.masterComment(id).orElseThrow();
    }

    private void requireWritable(Caller c, UUID id) {
        // The status seen before the lock can be stale; re-read it under the lock.
        String now = bookings.statusOf(BookingScope.ofPartner(null), id).orElse(c.status());
        if (!WRITABLE.contains(now)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Work stages can be changed only while the order is being executed");
        }
    }

    private static boolean forward(String from, String to) {
        return ("pending".equals(from) && !"pending".equals(to)) || ("in_progress".equals(from) && "done".equals(to));
    }
}
