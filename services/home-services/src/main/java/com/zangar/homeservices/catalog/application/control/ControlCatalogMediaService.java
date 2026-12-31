package com.zangar.homeservices.catalog.application.control;

import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.catalog.application.StorefrontChanged;
import com.zangar.homeservices.catalog.application.CatalogFlags;
import com.zangar.homeservices.catalog.application.CatalogImages;
import com.zangar.homeservices.catalog.application.ImageUploads.*;
import com.zangar.homeservices.catalog.infrastructure.ControlCatalogMediaRepository;
import com.zangar.homeservices.restrictions.application.RestrictionDtos;
import com.zangar.homeservices.restrictions.application.RestrictionLedger;
import com.zangar.homeservices.restrictions.application.SubjectType;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/** Banner and category images, the Home "popular" lead and specialist verification. */
@Service
public class ControlCatalogMediaService {
    private final ApplicationEventPublisher events;
    private final ControlCatalogMediaRepository repo;
    private final CatalogImages images;
    private final ControlEventLog audit;
    private final SecurityEvents security;
    private final RestrictionLedger ledger;
    private final TransactionTemplate tx;

    ControlCatalogMediaService(ControlCatalogMediaRepository repo, CatalogImages images, ControlEventLog audit, ApplicationEventPublisher events,
                               SecurityEvents security, RestrictionLedger ledger, PlatformTransactionManager transactions) {
        this.ledger = ledger;
        this.security = security;
        this.events = events;
        this.repo = repo;
        this.images = images;
        this.audit = audit;
        this.tx = new TransactionTemplate(transactions);
    }

    private void bannerExists(UUID id) {
        if (!repo.bannerExists(id)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "banner_not_found", "Banner not found");
        }
    }

    private void categoryExists(UUID id) {
        if (!repo.categoryExists(id)) throw new ApiException(HttpStatus.NOT_FOUND, "category_not_found", "Category not found");
    }

    public ImageUpload bannerUpload(UUID id, ImageSpec spec) {
        bannerExists(id);
        return images.prepare("catalog/banners/" + id, spec);
    }

    public void confirmBanner(Jwt actor, UUID id, ImageSpec spec) {
        bannerExists(id);
        String key = images.confirm("catalog/banners/" + id, spec); // before the transaction: storage is slow
        tx.executeWithoutResult(status -> {
            events.publishEvent(new StorefrontChanged());
            bannerExists(id);
            repo.setBannerImage(id, key);
            audit.record(actor, "banner.image", id);
        });
    }

    public ImageUpload categoryUpload(UUID id, ImageSpec spec) {
        categoryExists(id);
        return images.prepare("catalog/categories/" + id, spec);
    }

    public void confirmCategory(Jwt actor, UUID id, ImageSpec spec) {
        categoryExists(id);
        String key = images.confirm("catalog/categories/" + id, spec);
        tx.executeWithoutResult(status -> {
            events.publishEvent(new StorefrontChanged());
            categoryExists(id);
            repo.setCategoryImage(id, key);
            audit.record(actor, "category.image", id);
        });
    }

    /** Idempotent. */
    @Transactional
    public void setFeatured(Jwt actor, UUID id, Boolean featured) {
        events.publishEvent(new StorefrontChanged());
        if (repo.setFeatured(id, featured) == 0) throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        audit.record(actor, Boolean.TRUE.equals(featured) ? "service.feature" : "service.unfeature", id);
    }

    /** Idempotent. */
    @Transactional
    public void verify(Jwt actor, UUID id, Boolean verified) {
        events.publishEvent(new StorefrontChanged());
        if (repo.setVerified(id, verified) == 0) throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        audit.record(actor, Boolean.TRUE.equals(verified) ? "specialist.verify" : "specialist.unverify", id);
        report(Boolean.TRUE.equals(verified) ? SecurityEvents.Type.SPECIALIST_VERIFIED : SecurityEvents.Type.SPECIALIST_UNVERIFIED,
                "specialist.verification", id);
    }

    /** A verification approval ran out: the badge goes, with no operator to name. */
    @Transactional
    public void expireVerification(UUID id) {
        events.publishEvent(new StorefrontChanged());
        // Nothing may be recorded as lapsed while the badge stays: the caller's transaction is rolled back.
        if (repo.setVerified(id, false) == 0) throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        security.record(new SecurityEvents.Event(SecurityEvents.Type.SPECIALIST_UNVERIFIED, "system", "specialist.verification",
                "specialist", id.toString(), null, id));
    }

    /**
     * ADR-011: every Pro endpoint except support answers 403 account_restricted while set. Repeating the current state
     * changes nothing and records nothing.
     */
    @Transactional
    public void restrict(Jwt actor, UUID id, CatalogFlags.Restriction command) {
        boolean restricted = command.restricted();
        // Installed Control builds send no reason: the API accepts that and records that none was given.
        boolean unexplained = command.reason() == null || command.reason().isBlank();
        var terms = restricted ? new RestrictionDtos.Terms(unexplained ? RestrictionLedger.NOT_GIVEN : command.reason(),
                command.partyNote(), command.expiresAt()) : null;
        ledger.lock(SubjectType.SPECIALIST, id.toString());
        boolean overdue = ledger.overdue(SubjectType.SPECIALIST, id.toString());
        boolean current = repo.restricted(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        if (current == restricted && !overdue) {
            // The records can lag behind after an instance without the ledger served the change.
            if (restricted) ledger.repeat(SubjectType.SPECIALIST, id.toString(), terms, actor.getSubject());
            else ledger.close(SubjectType.SPECIALIST, id.toString(), RestrictionLedger.OPERATOR, actor.getSubject(), command.reason());
            return;
        }
        events.publishEvent(new StorefrontChanged());
        repo.setRestricted(id, restricted);
        if (restricted) {
            ledger.open(SubjectType.SPECIALIST, id.toString(), terms, actor.getSubject(), RestrictionLedger.OPERATOR);
        } else {
            ledger.close(SubjectType.SPECIALIST, id.toString(), RestrictionLedger.OPERATOR, actor.getSubject(), command.reason());
        }
        audit.record(actor, restricted ? "specialist.restrict" : "specialist.unrestrict", id);
        report(restricted ? SecurityEvents.Type.SPECIALIST_RESTRICTED : SecurityEvents.Type.SPECIALIST_UNRESTRICTED,
                "specialist.restriction", id);
    }

    private void report(SecurityEvents.Type type, String action, UUID id) {
        security.record(SecurityEvents.Event.of(type, action, "specialist", id).inCityOf(id));
    }
}
