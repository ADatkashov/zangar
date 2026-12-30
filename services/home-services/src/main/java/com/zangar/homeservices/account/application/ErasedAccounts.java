package com.zangar.homeservices.account.application;

import com.zangar.homeservices.account.infrastructure.AccountDeletionRepository;
import com.zangar.homeservices.web.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/** Refuses new writes for an account whose deletion was executed. */
@Component
class ErasedAccounts {
    private final AccountDeletionRepository requests;

    ErasedAccounts(AccountDeletionRepository requests) {
        this.requests = requests;
    }

    /** In the transaction of the write. */
    void refuse(String subject) {
        if (requests.erased(subject)) throw new ApiException(HttpStatus.GONE, "account_deleted", "This account was deleted");
    }
}
