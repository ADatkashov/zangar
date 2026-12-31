package com.zangar.homeservices.account.application;

import com.zangar.homeservices.account.infrastructure.LegalAcceptanceRepository;
import com.zangar.homeservices.account.infrastructure.LegalAcceptanceRepository.Accepted;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Which version of the terms and of the privacy policy is current and which the caller accepted. The texts are not held
 * here (the apps ship them), only their version names. No other request depends on an acceptance.
 */
@Service
public class LegalAcceptanceService {
    public record Document(String document, String currentVersion, boolean draft, boolean accepted, String acceptedVersion,
                           String acceptedAt) {}
    public record Status(List<Document> documents) {}

    private final LegalAcceptanceRepository acceptances;
    private final Map<String, String> current;
    private final ErasedAccounts erased;

    LegalAcceptanceService(LegalAcceptanceRepository acceptances, ErasedAccounts erased,
                           @Value("${zangar.legal.terms-version:draft-2026-12-23}") String terms,
                           @Value("${zangar.legal.privacy-version:draft-2026-12-23}") String privacy) {
        this.acceptances = acceptances;
        this.erased = erased;
        this.current = Map.of("terms", terms, "privacy", privacy);
    }

    public Status status(String subject) {
        List<Accepted> accepted = acceptances.of(subject);
        return new Status(List.of(document("terms", accepted), document("privacy", accepted)));
    }

    private Document document(String name, List<Accepted> accepted) {
        String version = current.get(name);
        List<Accepted> mine = accepted.stream().filter(a -> a.document().equals(name)).toList();
        Accepted latest = mine.isEmpty() ? null : mine.getFirst();
        return new Document(name, version, version.startsWith("draft-"),
                mine.stream().anyMatch(a -> a.version().equals(version)),
                latest == null ? null : latest.version(), latest == null ? null : latest.acceptedAt());
    }

    /** Only the current version can be accepted: an app showing an older text must not record the newer one. */
    @Transactional
    public Status accept(String subject, String document, String version) {
        if (!version.equals(current.get(document))) {
            throw new ApiException(HttpStatus.CONFLICT, "legal_version_outdated", "This is not the current version");
        }
        erased.refuse(subject);
        acceptances.accept(subject, document, version);
        return status(subject);
    }
}
