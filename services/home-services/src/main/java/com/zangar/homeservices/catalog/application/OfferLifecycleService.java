package com.zangar.homeservices.catalog.application;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.catalog.application.OfferDtos.*;
import com.zangar.homeservices.catalog.infrastructure.OfferCatalogRepository;
import com.zangar.homeservices.catalog.infrastructure.OfferLifecycleRepository;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Archive/restore, add-ons, analytics and moderation of offers (kept apart from the catalog read/write service). */
@Service
public class OfferLifecycleService {
    private final OfferLifecycleRepository repo;
    private final OfferCatalogRepository catalog;
    private final BookingAccess access;

    public OfferLifecycleService(OfferLifecycleRepository repo, OfferCatalogRepository catalog, BookingAccess access) {
        this.repo = repo;
        this.catalog = catalog;
        this.access = access;
    }

    private static ApiException missing() { return new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"); }

    private ServiceView view(UUID partner, UUID id) {
        return catalog.offerOf(partner, id).map(repo::withAddons).orElseThrow(OfferLifecycleService::missing);
    }

    /** Idempotent soft delete. Orders, reviews, statistics and finances keep pointing at the offer; new orders are impossible. */
    @Transactional
    public ServiceView archive(String subject, UUID id) {
        UUID partner = access.partner(subject, Permission.OFFERS_WRITE);
        if (!repo.owns(partner, id)) throw missing();
        repo.archive(partner, id, subject);
        return view(partner, id);
    }

    /** Idempotent. The offer returns paused; publishing it again is an explicit activate. */
    @Transactional
    public ServiceView restore(String subject, UUID id) {
        UUID partner = access.partner(subject, Permission.OFFERS_WRITE);
        if (!repo.owns(partner, id)) throw missing();
        repo.restore(partner, id);
        return view(partner, id);
    }

    @Transactional
    public ServiceView replaceAddons(String subject, UUID id, AddonsInput in) {
        UUID partner = access.partner(subject, Permission.OFFERS_WRITE);
        ServiceView current = view(partner, id);
        if (current.archived()) throw new ApiException(HttpStatus.CONFLICT, "service_archived", "Restore the service before editing it");
        repo.replaceAddons(id, in.items());
        return view(partner, id);
    }

    public ServiceAnalytics analytics(String subject, UUID id, int days) {
        UUID partner = access.partner(subject, Permission.BOOKINGS_READ_ALL);
        if (!repo.owns(partner, id)) throw missing();
        return repo.analytics(partner, id, days);
    }

    /** Control decision on a service waiting for moderation (or a later change of mind). */
    @Transactional
    public void moderate(UUID id, ModerationDecision d) {
        boolean approve = "approve".equals(d.decision());
        if (!approve && (d.reason() == null || d.reason().isBlank())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "reason_required", "A rejection needs a reason");
        }
        if (!repo.moderate(id, approve ? "approved" : "rejected", approve ? null : d.reason().strip())) throw missing();
    }
}
