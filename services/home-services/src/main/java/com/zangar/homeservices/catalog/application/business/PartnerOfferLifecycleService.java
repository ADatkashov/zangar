package com.zangar.homeservices.catalog.application.business;

import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.catalog.application.OfferDtos.*;
import com.zangar.homeservices.catalog.infrastructure.OfferCatalogRepository;
import com.zangar.homeservices.catalog.infrastructure.OfferLifecycleRepository;
import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Archive/restore, add-ons and analytics of the company's offers. */
@Service
public class PartnerOfferLifecycleService {
    private final OfferLifecycleRepository repo;
    private final OfferCatalogRepository catalog;
    private final PartnerAccess partners;

    PartnerOfferLifecycleService(OfferLifecycleRepository repo, OfferCatalogRepository catalog, PartnerAccess partners) {
        this.repo = repo;
        this.catalog = catalog;
        this.partners = partners;
    }

    private static ApiException missing() { return new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"); }

    private ServiceView view(UUID partner, UUID id) {
        return catalog.offerOf(partner, id).map(repo::withAddons).orElseThrow(PartnerOfferLifecycleService::missing);
    }

    /** Idempotent soft delete. Orders, reviews, statistics and finances keep pointing at the offer; new orders are impossible. */
    @Transactional
    public ServiceView archive(String subject, UUID id) {
        UUID partner = partners.require(subject, Permission.OFFERS_WRITE);
        if (!repo.owns(partner, id)) throw missing();
        repo.archive(partner, id, subject);
        return view(partner, id);
    }

    /** Idempotent. The offer returns paused; publishing it again is an explicit activate. */
    @Transactional
    public ServiceView restore(String subject, UUID id) {
        UUID partner = partners.require(subject, Permission.OFFERS_WRITE);
        if (!repo.owns(partner, id)) throw missing();
        repo.restore(partner, id);
        return view(partner, id);
    }

    @Transactional
    public ServiceView replaceAddons(String subject, UUID id, AddonsInput in) {
        UUID partner = partners.require(subject, Permission.OFFERS_WRITE);
        ServiceView current = view(partner, id);
        if (current.archived()) throw new ApiException(HttpStatus.CONFLICT, "service_archived", "Restore the service before editing it");
        repo.replaceAddons(id, in.items());
        return view(partner, id);
    }

    public ServiceAnalytics analytics(String subject, UUID id, int days) {
        var member = partners.permitted(subject, Permission.BOOKINGS_READ_ALL);
        UUID partner = member.partnerId();
        if (!repo.owns(partner, id)) throw missing();
        ServiceAnalytics analytics = repo.analytics(partner, id, days);
        return PartnerAccess.allows(member.role(), Permission.FINANCE_READ) ? analytics : analytics.withoutRevenue();
    }
}
