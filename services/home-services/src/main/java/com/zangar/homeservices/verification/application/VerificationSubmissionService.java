package com.zangar.homeservices.verification.application;

import com.zangar.homeservices.media.application.SealedUploads;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.verification.application.VerificationModels.Detail;
import com.zangar.homeservices.verification.application.VerificationModels.DocumentUpload;
import com.zangar.homeservices.verification.application.VerificationModels.NewDocument;
import com.zangar.homeservices.verification.application.VerificationModels.Request;
import com.zangar.homeservices.verification.application.VerificationModels.Subject;
import com.zangar.homeservices.verification.domain.VerificationProvider;
import com.zangar.homeservices.verification.domain.VerificationRules;
import com.zangar.homeservices.verification.infrastructure.VerificationRepository;
import com.zangar.homeservices.verification.infrastructure.VerificationRepository.Row;
import com.zangar.homeservices.verification.infrastructure.VerificationRepository.StoredDocument;
import java.time.Clock;
import java.util.List;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/** The applicant's side: a company owner or a specialist asks to be verified, adds documents, submits or appeals. */
@Service
public class VerificationSubmissionService {
    /** Who is acting for the subject; the role is written into the history. */
    public record Applicant(String subject, String role, Subject about) {}

    private final VerificationRepository requests;
    private final VerificationProvider provider;
    private final PhotoStorage storage;
    private final Clock clock;
    private final SealedUploads uploads;
    private final VerificationFiles files;
    private final VerificationExpiry expiry;
    private final TransactionTemplate tx;

    VerificationSubmissionService(VerificationRepository requests, VerificationProvider provider, PhotoStorage storage, Clock clock,
                                  SealedUploads uploads, VerificationFiles files, VerificationExpiry expiry,
                                  PlatformTransactionManager transactions) {
        this.tx = new TransactionTemplate(transactions);
        this.requests = requests;
        this.provider = provider;
        this.storage = storage;
        this.clock = clock;
        this.uploads = uploads;
        this.files = files;
        this.expiry = expiry;
    }

    public List<Request> list(Applicant applicant) {
        return requests.ofSubject(applicant.about(), clock.instant());
    }

    public Detail detail(Applicant applicant, UUID id) {
        Request request = own(applicant, id, false);
        return new Detail(request, requests.documents(id), requests.history(id, false),
                "specialist".equals(request.subjectType()) ? requests.specialistVerified(request.subjectId()).orElse(null) : null);
    }

    /** A first request, or a resubmission after a rejection, revocation or expiry. */
    @Transactional
    public Detail create(Applicant applicant, String type) {
        VerificationRules.requireType(applicant.about().type(), type);
        var previous = requests.latest(applicant.about(), type, clock.instant()).map(Row::view).orElse(null);
        // A lapsed approval is recorded as expired now, so it does not block the new request until the sweep.
        if (previous != null && "EXPIRED".equals(previous.status())) expiry.lapse(previous.id());
        UUID id = UUID.randomUUID();
        try {
            requests.insert(id, applicant.about(), type, previous == null ? null : previous.id(), applicant.subject(), provider.code());
        } catch (DuplicateKeyException e) {
            throw VerificationRules.conflict("request_exists", "A request of this type is already open or approved");
        }
        requests.event(id, "CREATED", null, applicant.subject(), applicant.role());
        return detail(applicant, id);
    }

    @Transactional
    public DocumentUpload addDocument(Applicant applicant, UUID id, NewDocument input) {
        VerificationRules.requireStatus(own(applicant, id, true).status(), "DRAFT");
        if (requests.documentCount(id) >= VerificationRules.MAX_DOCUMENTS) {
            throw VerificationRules.conflict("too_many_documents", "The document limit is reached");
        }
        UUID document = UUID.randomUUID();
        String key = "verification/" + id + "/" + document;
        PhotoStorage.UploadTarget target = storage.prepareUpload(key, input.contentType(), input.sizeBytes());
        requests.addDocument(document, id, key, input.contentType(), input.sizeBytes(), applicant.subject());
        return new DocumentUpload(document, target.url(), target.expiresAt());
    }

    /** The file is copied before the transaction, so no pooled connection or row lock waits on storage. */
    public Detail confirmDocument(Applicant applicant, UUID id, UUID documentId) {
        VerificationRules.requireStatus(own(applicant, id, false).status(), "DRAFT");
        StoredDocument document = stored(id, documentId);
        if (!document.confirmed()) {
            // What is recorded and served is the copy without location and device metadata.
            String key = uploads.seal(document.storageKey(), document.contentType(), document.sizeBytes());
            if (key == null) throw VerificationRules.conflict("not_uploaded", "The file has not reached storage yet");
            record(applicant, id, documentId, key);
        }
        return detail(applicant, id);
    }

    /** Under the request lock: the document may have been removed or the request submitted while it was copied. */
    private void record(Applicant applicant, UUID id, UUID documentId, String key) {
        boolean present = Boolean.TRUE.equals(tx.execute(status -> {
            String state = own(applicant, id, true).status();
            var current = requests.document(id, documentId);
            if (current.isPresent() && !current.get().confirmed()) {
                VerificationRules.requireStatus(state, "DRAFT");
                requests.confirmDocument(documentId, key);
            }
            return current.isPresent();
        }));
        if (!present) {
            uploads.forget(key);
            throw VerificationRules.notFound();
        }
    }

    @Transactional
    public Detail removeDocument(Applicant applicant, UUID id, UUID documentId) {
        VerificationRules.requireStatus(own(applicant, id, true).status(), "DRAFT");
        StoredDocument document = stored(id, documentId);
        storage.deletePhoto(document.storageKey());
        requests.deleteDocument(documentId);
        return detail(applicant, id);
    }

    @Transactional
    public Detail submit(Applicant applicant, UUID id) {
        Request request = own(applicant, id, true);
        VerificationRules.requireStatus(request.status(), "DRAFT");
        if (requests.documents(id).isEmpty()) throw VerificationRules.conflict("documents_required", "Add at least one document");
        provider.screen(request.subjectType(), request.type());
        files.dropUnconfirmed(id);
        files.dropOriginals(id);
        requests.submitted(id, applicant.subject(), false);
        requests.event(id, "SUBMITTED", null, applicant.subject(), applicant.role());
        return detail(applicant, id);
    }

    /** One appeal per request, only against the latest rejection of its type. */
    @Transactional
    public Detail appeal(Applicant applicant, UUID id, String reason) {
        Request request = own(applicant, id, true);
        VerificationRules.requireStatus(request.status(), "REJECTED");
        boolean latest = requests.latest(applicant.about(), request.type(), clock.instant())
                .map(row -> row.view().id().equals(id)).orElse(false);
        if (request.appealed() || !latest) {
            throw VerificationRules.conflict("appeal_unavailable", "An appeal is no longer available");
        }
        String text = VerificationRules.requireReason(reason);
        provider.screen(request.subjectType(), request.type());
        requests.submitted(id, applicant.subject(), true);
        requests.event(id, "APPEALED", text, applicant.subject(), applicant.role());
        return detail(applicant, id);
    }

    private Request own(Applicant applicant, UUID id, boolean lock) {
        return requests.byId(id, clock.instant(), lock).map(Row::view)
                .filter(r -> r.subjectType().equals(applicant.about().type()) && r.subjectId().equals(applicant.about().id()))
                .orElseThrow(VerificationRules::notFound);
    }

    private StoredDocument stored(UUID request, UUID document) {
        return requests.document(request, document).orElseThrow(VerificationRules::notFound);
    }
}
