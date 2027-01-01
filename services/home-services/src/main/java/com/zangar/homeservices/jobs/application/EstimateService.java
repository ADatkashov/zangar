package com.zangar.homeservices.jobs.application;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.jobs.application.JobDtos.*;
import com.zangar.homeservices.booking.application.BookingRecords;
import com.zangar.homeservices.booking.domain.BookingScope;
import com.zangar.homeservices.booking.domain.OrderPriceChanged;
import org.springframework.context.ApplicationEventPublisher;
import com.zangar.homeservices.specialists.application.SpecialistAccess;
import com.zangar.homeservices.jobs.infrastructure.EstimateRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class EstimateService {
    private final BookingRecords bookings;
    private final SpecialistAccess specialists;
    private final BookingAccess access;
    private final EstimateRepository repo;

    private final ApplicationEventPublisher events;

    EstimateService(BookingRecords bookings, SpecialistAccess specialists, BookingAccess access, EstimateRepository repo,
                    ApplicationEventPublisher events) {
        this.events = events;
        this.bookings = bookings;
        this.specialists = specialists;
        this.access = access;
        this.repo = repo;
    }

    static final Set<String> ESTIMATE_STATUSES = Set.of("arrived", "in_progress");

    public List<EstimateView> proEstimates(String subject, UUID id) {
        bookings.proJob(specialists.specialist(subject), id).orElseThrow(BookingAccess::notFound);
        return repo.estimates(id);
    }

    /** The specialist on site proposes a price (estimate) or additional work (extra). The customer must approve before completion.
     *  With line items the server recomputes the total: the announced amount must equal the sum of qty * unit price. */
    @Transactional
    public EstimateView propose(String subject, UUID id, ProposeEstimate req) {
        UUID sp = specialists.specialist(subject);
        bookings.lock(id);
        ProJobView job = bookings.proJob(sp, id).orElseThrow(BookingAccess::notFound);
        if (!ESTIMATE_STATUSES.contains(job.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "A price can be proposed only after arrival and before completion");
        }
        return insert("pro", subject, id, job.status(), sp, req);
    }

    /** The company proposes the price of its own order (OWNER/MANAGER, or the assigned STAFF member), in the same window. */
    @Transactional
    public EstimateView partnerPropose(String subject, UUID id, ProposeEstimate req) {
        String seen = access.writableBooking(subject, id).status();
        bookings.lock(id);
        String status = bookings.statusOf(BookingScope.ofPartner(null), id).orElse(seen);
        if (!ESTIMATE_STATUSES.contains(status)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "A price can be proposed only after arrival and before completion");
        }
        return insert("business", subject, id, status, null, req);
    }

    private EstimateView insert(String role, String subject, UUID id, String status, UUID specialist, ProposeEstimate req) {
        var lines = req.lines() == null ? List.<EstimateLineInput>of() : req.lines();
        checkTotal(req.amountTenge(), lines);
        UUID eid = UUID.randomUUID();
        try {
            repo.insertEstimate(eid, id, req.kind(), req.title().strip(), req.amountTenge(), req.note(), specialist);
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "estimate_pending", "A proposed price is already waiting for the customer");
        }
        if (!lines.isEmpty()) repo.insertEstimateLines(eid, lines);
        bookings.addEvent(id, role, subject, "estimate_proposed", status, status, req.kind() + " " + req.amountTenge());
        return repo.estimates(id).stream().filter(x -> x.id().equals(eid)).findFirst().orElseThrow();
    }

    /** With line items the announced amount must equal the sum of qty * unit price; the server never trusts a bare total next to lines. */
    private static void checkTotal(int amount, List<EstimateLineInput> lines) {
        if (lines.isEmpty()) return;
        long sum = lines.stream().mapToLong(l -> (long) l.qty() * l.unitPriceTenge()).sum();
        if (sum > 10_000_000L) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_estimate", "The estimate total exceeds the limit");
        }
        if (sum != amount) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "estimate_amount_mismatch", "The amount must equal the sum of the line items");
        }
    }

    /** The assigned specialist revises their own open estimate (ref 25 «Изменить смету»). */
    @Transactional
    public EstimateView proRevise(String subject, UUID id, UUID estimateId, WorkReportDtos.ReviseEstimate req) {
        UUID sp = specialists.specialist(subject);
        ProJobView job = bookings.proJob(sp, id).orElseThrow(BookingAccess::notFound);
        return revise("pro", subject, id, estimateId, job.status(), req);
    }

    /** The company (OWNER/MANAGER, or the assigned STAFF member) revises an open estimate of its own order. */
    @Transactional
    public EstimateView partnerRevise(String subject, UUID id, UUID estimateId, WorkReportDtos.ReviseEstimate req) {
        return revise("business", subject, id, estimateId, access.writableBooking(subject, id).status(), req);
    }

    private EstimateView revise(String role, String subject, UUID id, UUID estimateId, String seenStatus, WorkReportDtos.ReviseEstimate req) {
        bookings.lock(id);
        String status = bookings.statusOf(BookingScope.ofPartner(null), id).orElse(seenStatus);
        if (!ESTIMATE_STATUSES.contains(status)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "A price can be revised only after arrival and before completion");
        }
        var lines = req.lines() == null ? List.<EstimateLineInput>of() : req.lines();
        checkTotal(req.amountTenge(), lines);
        if (!repo.reviseEstimate(id, estimateId, req.title().strip(), req.amountTenge(), req.note())) {
            throw estimateConflict(id, estimateId);
        }
        repo.replaceEstimateLines(estimateId, lines);
        EstimateView updated = repo.estimates(id).stream().filter(x -> x.id().equals(estimateId)).findFirst().orElseThrow();
        bookings.addEvent(id, role, subject, "estimate_revised", status, status, "rev " + updated.revision() + " " + updated.amountTenge());
        return updated;
    }

    @Transactional
    public EstimateView withdraw(String subject, UUID id, UUID estimateId) {
        UUID sp = specialists.specialist(subject);
        ProJobView job = bookings.proJob(sp, id).orElseThrow(BookingAccess::notFound);
        if (!repo.withdrawEstimate(sp, id, estimateId)) {
            throw estimateConflict(id, estimateId);
        }
        bookings.addEvent(id, "pro", subject, "estimate_withdrawn", job.status(), job.status(), null);
        return repo.estimates(id).stream().filter(x -> x.id().equals(estimateId)).findFirst().orElseThrow();
    }

    public List<EstimateView> consumerEstimates(String consumer, UUID id) {
        bookings.consumerBooking(consumer, id).orElseThrow(BookingAccess::notFound);
        return repo.estimates(id);
    }

    @Transactional
    public EstimateView decideEstimate(String consumer, UUID id, UUID estimateId, boolean approve, Integer expectedRevision) {
        BookingView b = bookings.consumerBooking(consumer, id).orElseThrow(BookingAccess::notFound);
        if (!repo.decideEstimate(consumer, id, estimateId, approve ? "approved" : "rejected", expectedRevision)) {
            int seen = expectedRevision == null ? 1 : expectedRevision;
            if (repo.openRevision(id, estimateId).filter(r -> r != seen).isPresent()) {
                throw new ApiException(HttpStatus.CONFLICT, "estimate_revised", "The price was revised; review the new version");
            }
            throw estimateConflict(id, estimateId);
        }
        bookings.addEvent(id, "consumer", consumer, approve ? "estimate_approved" : "estimate_rejected", b.status(), b.status(), null);
        if (approve) events.publishEvent(new OrderPriceChanged(id));
        return repo.estimates(id).stream().filter(x -> x.id().equals(estimateId)).findFirst().orElseThrow();
    }

    public List<EstimateView> partnerEstimates(String subject, UUID id) {
        access.readableBooking(subject, id);
        return repo.estimates(id);
    }

    /** Control read of a booking's estimates (all tenants); estimate lines carry no consumer identity. */
    public List<EstimateView> controlEstimates(UUID id) {
        if (!bookings.exists(id)) throw BookingAccess.notFound();
        return repo.estimates(id);
    }

    private ApiException estimateConflict(UUID booking, UUID estimate) {
        return repo.estimateOpen(booking, estimate)
                ? new ApiException(HttpStatus.CONFLICT, "invalid_state", "The price was already decided or withdrawn")
                : new ApiException(HttpStatus.NOT_FOUND, "estimate_not_found", "Estimate not found");
    }
}
