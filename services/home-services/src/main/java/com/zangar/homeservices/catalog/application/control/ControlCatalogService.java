package com.zangar.homeservices.catalog.application.control;

import com.zangar.homeservices.catalog.application.StorefrontChanged;
import com.zangar.homeservices.catalog.application.ControlCatalogDtos.*;
import com.zangar.homeservices.catalog.infrastructure.ControlCatalogRepository.Current;
import com.zangar.homeservices.catalog.infrastructure.ControlCatalogRepository;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.web.ApiException;
import java.time.Duration;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Control's catalog editor: create and edit a service on behalf of a partner, and its attributes. Every mutation is audited. */
@Service
public class ControlCatalogService {
    private final ApplicationEventPublisher events;
    private final ControlCatalogRepository repo;
    private final ControlEventLog audit;

    ControlCatalogService(ControlCatalogRepository repo, ControlEventLog audit, ApplicationEventPublisher events) {
        this.events = events;
        this.repo = repo;
        this.audit = audit;
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
    }

    private static ApiException unprocessable(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, code, message);
    }

    @Transactional(readOnly = true)
    public ServiceDetail detail(UUID id) {
        ServiceDetail row = repo.detail(id).orElseThrow(ControlCatalogService::notFound);
        return new ServiceDetail(row.id(), row.partnerId(), row.partnerName(), row.city(), row.title(), row.summary(),
                row.titleKk(), row.titleEn(), row.summaryKk(), row.summaryEn(), row.categoryId(), row.priceFrom(),
                row.currency(), row.priceType(), row.durationMinutes(), row.active(), row.featured(), row.onlinePayment(),
                row.requiresVisit(), row.warrantyMonths(), row.imageCount(), row.specialistCount(), row.createdAt(),
                repo.attributes(id));
    }

    private void requireCity(String city) {
        if (!repo.cityActive(city)) {
            throw unprocessable("invalid_city", "Unknown or inactive city");
        }
    }

    private void requireCategory(UUID id) {
        if (!repo.categoryActive(id)) {
            throw unprocessable("invalid_category", "Unknown or inactive category");
        }
    }

    @Transactional
    public ServiceDetail create(Jwt actor, ServiceInput in) {
        events.publishEvent(new StorefrontChanged());
        if (in.partnerId() == null) {
            throw unprocessable("partner_required", "A service belongs to a partner");
        }
        UUID id = in.id() == null ? UUID.randomUUID() : in.id();
        Boolean owner = repo.ownedBy(id, in);
        if (owner != null) {
            if (!owner) {
                throw new ApiException(HttpStatus.CONFLICT, "id_in_use", "This service id belongs to another partner");
            }
            return detail(id);
        }
        requireCity(in.city());
        requireCategory(in.categoryId());
        int inserted;
        try {
            inserted = repo.insert(id, in);
        } catch (DuplicateKeyException race) {
            return detail(id);
        }
        if (inserted == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "partner_not_found", "Partner not found");
        }
        audit.record(actor, "service.create", id);
        return detail(id);
    }

    @Transactional
    public ServiceDetail update(Jwt actor, UUID id, ServiceInput in) {
        events.publishEvent(new StorefrontChanged());
        Current current = repo.lock(id).orElseThrow(ControlCatalogService::notFound);
        if (in.partnerId() != null && !in.partnerId().equals(current.partnerId())) {
            throw unprocessable("partner_immutable", "A service cannot move to another partner");
        }
        requireCity(in.city());
        if (!in.categoryId().equals(current.categoryId())) {
            requireCategory(in.categoryId());
        }
        checkDuration(id, in.durationMinutes(), current);
        repo.update(id, in);
        audit.record(actor, "service.update", id);
        return detail(id);
    }

    /** The slot grid must not move under future requests, and at least one slot must fit the working day. */
    private void checkDuration(UUID id, int minutes, Current current) {
        if (Duration.between(current.start(), current.end()).toMinutes() < minutes) {
            throw unprocessable("invalid_hours", "The duration must fit the service working hours");
        }
        if (minutes != current.minutes() && repo.futureBookings(id) > 0) {
            throw new ApiException(HttpStatus.CONFLICT, "schedule_locked", "Duration cannot change while future requests hold slots");
        }
    }

    @Transactional(readOnly = true)
    public List<AttributeView> getAttributes(UUID id) {
        if (!repo.exists(id)) {
            throw notFound();
        }
        return repo.attributes(id);
    }

    /** Replaces the active attribute set: listed codes are upserted in order, other active codes are hidden (never deleted). */
    @Transactional
    public List<AttributeView> replaceAttributes(Jwt actor, UUID id, List<AttributeInput> items) {
        if (!repo.lockExists(id)) {
            throw notFound();
        }
        Set<String> codes = new HashSet<>();
        int order = 0;
        for (AttributeInput item : items) {
            if (!codes.add(item.code())) {
                throw unprocessable("duplicate_attribute", "An attribute code can appear once");
            }
            repo.upsertAttribute(id, item, order++);
        }
        for (String code : repo.attributeCodes(id)) {
            if (!codes.contains(code)) {
                repo.hideAttribute(id, code);
            }
        }
        audit.record(actor, "service.attributes", id);
        return repo.attributes(id);
    }
}
