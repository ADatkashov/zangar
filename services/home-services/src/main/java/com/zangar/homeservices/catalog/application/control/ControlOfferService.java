package com.zangar.homeservices.catalog.application.control;

import com.zangar.homeservices.catalog.application.StorefrontChanged;
import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.catalog.application.OfferDtos.*;
import com.zangar.homeservices.catalog.infrastructure.OfferCatalogRepository;
import com.zangar.homeservices.catalog.infrastructure.OfferLifecycleRepository;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Control's categories, the list of all offers, their visibility and moderation. */
@Service
public class ControlOfferService {
    private final ApplicationEventPublisher events;
    private final OfferCatalogRepository repo;
    private final OfferLifecycleRepository lifecycle;
    private final ControlEventLog audit;

    ControlOfferService(OfferCatalogRepository repo, OfferLifecycleRepository lifecycle, ControlEventLog audit, ApplicationEventPublisher events) {
        this.events = events;
        this.repo = repo;
        this.lifecycle = lifecycle;
        this.audit = audit;
    }

    public List<CategoryView> controlCategories() { return repo.categories(false); }

    @Transactional
    public CategoryView createCategory(Jwt actor, CategoryInput in) {
        events.publishEvent(new StorefrontChanged());
        UUID id = repo.createCategory(in);
        audit.record(actor, "category.created", id);
        return repo.categories(false).stream().filter(c -> c.id().equals(id)).findFirst().orElseThrow();
    }

    @Transactional
    public CategoryView updateCategory(Jwt actor, UUID id, CategoryInput in) {
        events.publishEvent(new StorefrontChanged());
        if (!repo.updateCategory(id, in)) throw new ApiException(HttpStatus.NOT_FOUND, "category_not_found", "Category not found");
        audit.record(actor, "category.updated", id);
        return repo.categories(false).stream().filter(c -> c.id().equals(id)).findFirst().orElseThrow();
    }

    public List<ControlServiceView> controlServices() { return repo.controlServices(); }

    @Transactional
    public List<ControlServiceView> setServiceActive(Jwt actor, UUID id, boolean active) {
        events.publishEvent(new StorefrontChanged());
        if (!repo.setOfferActive(id, active)) throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        audit.record(actor, active ? "service.activated" : "service.deactivated", id);
        return repo.controlServices();
    }

    /** Control decision on a service waiting for moderation (or a later change of mind). */
    @Transactional
    public void moderate(Jwt actor, UUID id, ModerationDecision d) {
        events.publishEvent(new StorefrontChanged());
        boolean approve = "approve".equals(d.decision());
        if (!approve && (d.reason() == null || d.reason().isBlank())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "reason_required", "A rejection needs a reason");
        }
        if (!lifecycle.moderate(id, approve ? "approved" : "rejected", approve ? null : d.reason().strip())) {
            throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        }
        audit.record(actor, "SERVICE_MODERATION_" + d.decision().toUpperCase(), id);
    }
}
