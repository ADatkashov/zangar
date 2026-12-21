package com.zangar.homeservices.booking;

import com.zangar.homeservices.booking.Dtos.*;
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
    private final BookingRepository bookings;
    private final BookingEventRepository events;
    private final BookingAccess access;
    private final EstimateRepository repo;

    EstimateService(BookingRepository bookings, BookingEventRepository events, BookingAccess access, EstimateRepository repo) {
        this.bookings = bookings;
        this.events = events;
        this.access = access;
        this.repo = repo;
    }

    static final Set<String> ESTIMATE_STATUSES = Set.of("arrived", "in_progress");

    public List<EstimateView> proEstimates(String subject, UUID id) {
        bookings.proJob(access.specialist(subject), id).orElseThrow(BookingAccess::notFound);
        return repo.estimates(id);
    }

    /** The specialist on site proposes a price (estimate) or additional work (extra). The customer must approve before completion.
     *  With line items the server recomputes the total: the announced amount must equal the sum of qty * unit price. */
    @Transactional
    public EstimateView propose(String subject, UUID id, ProposeEstimate req) {
        UUID sp = access.specialist(subject);
        bookings.lockBooking(id);
        ProJobView job = bookings.proJob(sp, id).orElseThrow(BookingAccess::notFound);
        if (!ESTIMATE_STATUSES.contains(job.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "A price can be proposed only after arrival and before completion");
        }
        var lines = req.lines() == null ? List.<EstimateLineInput>of() : req.lines();
        if (!lines.isEmpty()) {
            long sum = lines.stream().mapToLong(l -> (long) l.qty() * l.unitPriceTenge()).sum();
            if (sum > 10_000_000L) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_estimate", "The estimate total exceeds the limit");
            }
            if (sum != req.amountTenge()) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "estimate_amount_mismatch", "The amount must equal the sum of the line items");
            }
        }
        UUID eid = UUID.randomUUID();
        try {
            repo.insertEstimate(eid, id, req.kind(), req.title().strip(), req.amountTenge(), req.note(), sp);
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "estimate_pending", "A proposed price is already waiting for the customer");
        }
        if (!lines.isEmpty()) repo.insertEstimateLines(eid, lines);
        events.addEvent(id, "pro", subject, "estimate_proposed", job.status(), job.status(), req.kind() + " " + req.amountTenge());
        return repo.estimates(id).stream().filter(x -> x.id().equals(eid)).findFirst().orElseThrow();
    }

    @Transactional
    public EstimateView withdraw(String subject, UUID id, UUID estimateId) {
        UUID sp = access.specialist(subject);
        ProJobView job = bookings.proJob(sp, id).orElseThrow(BookingAccess::notFound);
        if (!repo.withdrawEstimate(sp, id, estimateId)) {
            throw estimateConflict(id, estimateId);
        }
        events.addEvent(id, "pro", subject, "estimate_withdrawn", job.status(), job.status(), null);
        return repo.estimates(id).stream().filter(x -> x.id().equals(estimateId)).findFirst().orElseThrow();
    }

    public List<EstimateView> consumerEstimates(String consumer, UUID id) {
        bookings.consumerBooking(consumer, id).orElseThrow(BookingAccess::notFound);
        return repo.estimates(id);
    }

    @Transactional
    public EstimateView decideEstimate(String consumer, UUID id, UUID estimateId, boolean approve) {
        BookingView b = bookings.consumerBooking(consumer, id).orElseThrow(BookingAccess::notFound);
        if (!repo.decideEstimate(consumer, id, estimateId, approve ? "approved" : "rejected")) {
            throw estimateConflict(id, estimateId);
        }
        events.addEvent(id, "consumer", consumer, approve ? "estimate_approved" : "estimate_rejected", b.status(), b.status(), null);
        return repo.estimates(id).stream().filter(x -> x.id().equals(estimateId)).findFirst().orElseThrow();
    }

    public List<EstimateView> partnerEstimates(String subject, UUID id) {
        access.readableBooking(subject, id);
        return repo.estimates(id);
    }

    /** Control read of a booking's estimates (all tenants); estimate lines carry no consumer identity. */
    public List<EstimateView> controlEstimates(UUID id) {
        if (!bookings.bookingExists(id)) throw BookingAccess.notFound();
        return repo.estimates(id);
    }

    private ApiException estimateConflict(UUID booking, UUID estimate) {
        return repo.estimateOpen(booking, estimate)
                ? new ApiException(HttpStatus.CONFLICT, "invalid_state", "The price was already decided or withdrawn")
                : new ApiException(HttpStatus.NOT_FOUND, "estimate_not_found", "Estimate not found");
    }
}
