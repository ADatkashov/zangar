package com.zangar.homeservices.account.application;

import com.zangar.homeservices.account.domain.DeletionRequestRow;
import com.zangar.homeservices.account.infrastructure.AccountDeletionRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Set;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/** What operators see of account deletion requests. Read only: nothing here executes or cancels one. */
@Service
public class DeletionRequestQueryService {
    private static final Set<String> STATUSES = Set.of("pending", "cancelled", "completed");

    /** {@code executionEnabled} says whether due requests are carried out at all in this installation. */
    public record DeletionRequestPage(boolean executionEnabled, long total, List<DeletionRequestRow> items) {}

    private final AccountDeletionRepository repository;
    private final boolean executionEnabled;

    DeletionRequestQueryService(AccountDeletionRepository repository,
                                @Value("${zangar.account-deletion.execute:false}") boolean executionEnabled) {
        this.repository = repository;
        this.executionEnabled = executionEnabled;
    }

    public DeletionRequestPage page(String status, int limit, int offset) {
        if (limit < 1 || limit > 100 || offset < 0 || (status != null && !STATUSES.contains(status))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_deletion_query",
                    "limit 1-100, offset >= 0 and status pending, cancelled or completed are required");
        }
        return new DeletionRequestPage(executionEnabled, repository.count(status), repository.page(status, limit, offset));
    }
}
