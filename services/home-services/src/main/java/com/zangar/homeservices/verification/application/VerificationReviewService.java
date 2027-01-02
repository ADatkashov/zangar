package com.zangar.homeservices.verification.application;

import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.verification.application.VerificationModels.Decision;
import com.zangar.homeservices.verification.application.VerificationModels.Detail;
import com.zangar.homeservices.verification.application.VerificationModels.Request;
import com.zangar.homeservices.verification.domain.VerificationRules;
import com.zangar.homeservices.verification.infrastructure.VerificationRepository;
import com.zangar.homeservices.verification.infrastructure.VerificationRepository.Filter;
import com.zangar.homeservices.verification.infrastructure.VerificationRepository.Row;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlPage;
import com.zangar.homeservices.web.ControlQuery;
import java.time.Clock;
import java.util.Locale;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Control's side: the queue, the record with its history, and the manual decision. */
@Service
public class VerificationReviewService {
    private final VerificationRepository requests;
    private final VerificationBadge badge;
    private final PhotoStorage storage;
    private final ControlEventLog audit;
    private final SecurityEvents events;
    private final Clock clock;
    private final VerificationFiles files;

    VerificationReviewService(VerificationRepository requests, VerificationBadge badge, PhotoStorage storage, ControlEventLog audit,
                              SecurityEvents events, Clock clock,
                              VerificationFiles files) {
        this.requests = requests;
        this.badge = badge;
        this.storage = storage;
        this.audit = audit;
        this.events = events;
        this.clock = clock;
        this.files = files;
    }

    @Transactional(readOnly = true)
    public ControlPage<Request> queue(String status, String subjectType, String type, String q, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        var filter = new Filter(VerificationRules.statusFilter(status), VerificationRules.subjectFilter(subjectType),
                VerificationRules.typeFilter(type), ControlQuery.text(q));
        var now = clock.instant();
        return new ControlPage<>(requests.count(filter, now), requests.queue(filter, now, limit, offset));
    }

    @Transactional(readOnly = true)
    public Detail detail(UUID id) {
        Request request = load(id, false).view();
        if ("DRAFT".equals(request.status())) throw VerificationRules.notFound();
        return new Detail(request, requests.documents(id), requests.history(id, true),
                "specialist".equals(request.subjectType()) ? requests.specialistVerified(request.subjectId()).orElse(null) : null);
    }

    /** A short-lived link to one private document; every opening is audited. */
    @Transactional
    public PhotoStorage.UploadTarget documentLink(Jwt operator, UUID id, UUID documentId) {
        if ("DRAFT".equals(load(id, false).view().status())) throw VerificationRules.notFound();
        var document = requests.document(id, documentId).filter(d -> d.confirmed()).orElseThrow(VerificationRules::notFound);
        audit.record(operator, "verification.document_view", documentId);
        return storage.viewUrl(document.storageKey());
    }

    @Transactional
    public Detail decide(Jwt operator, UUID id, Decision input) {
        Request request = load(id, true).view();
        if (input.version() != request.version()) {
            throw VerificationRules.conflict("stale_request", "Reload the request before making a decision");
        }
        if (requests.involves(id, operator.getSubject())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "self_review", "Self-review is forbidden");
        }
        switch (input.action()) {
            case "START" -> start(operator, request);
            case "APPROVE" -> approve(operator, request, input);
            case "REJECT" -> reject(operator, request, input);
            default -> revoke(operator, request, input);
        }
        files.dropOriginals(id);
        audit.record(operator, "verification." + input.action().toLowerCase(Locale.ROOT), id);
        return detail(id);
    }

    private void start(Jwt operator, Request request) {
        VerificationRules.requireStatus(request.status(), "SUBMITTED");
        record(operator, request, "IN_REVIEW", "REVIEW_STARTED", null, null);
    }

    private void approve(Jwt operator, Request request, Decision input) {
        VerificationRules.requireStatus(request.status(), "IN_REVIEW");
        VerificationRules.requireFuture(input.expiresAt(), clock.instant());
        record(operator, request, "APPROVED", "APPROVED", null, input.expiresAt());
        badge.decided(operator, request, true);
        report(SecurityEvents.Type.VERIFICATION_APPROVED, request);
    }

    private void reject(Jwt operator, Request request, Decision input) {
        VerificationRules.requireStatus(request.status(), "IN_REVIEW");
        record(operator, request, "REJECTED", "REJECTED", VerificationRules.requireReason(input.reason()), null);
        report(SecurityEvents.Type.VERIFICATION_REJECTED, request);
    }

    private void revoke(Jwt operator, Request request, Decision input) {
        VerificationRules.requireStatus(request.status(), "APPROVED");
        record(operator, request, "REVOKED", "REVOKED", VerificationRules.requireReason(input.reason()), null);
        badge.decided(operator, request, false);
        report(SecurityEvents.Type.VERIFICATION_REVOKED, request);
    }

    private void record(Jwt operator, Request request, String status, String action, String reason, java.time.Instant expiresAt) {
        requests.transition(request.id(), status, reason, expiresAt);
        requests.event(request.id(), action, reason, operator.getSubject(), "control");
    }

    private void report(SecurityEvents.Type type, Request request) {
        events.record(SecurityEvents.Event.of(type, "verification.decision", "verification", request.id())
                .inCityOf(request.subjectId()));
    }

    private Row load(UUID id, boolean lock) {
        return requests.byId(id, clock.instant(), lock).orElseThrow(VerificationRules::notFound);
    }
}
