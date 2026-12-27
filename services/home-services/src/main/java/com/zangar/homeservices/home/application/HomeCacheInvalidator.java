package com.zangar.homeservices.home.application;

import com.zangar.homeservices.catalog.application.StorefrontChanged;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

/** Control's changes show on the next Home read, after they are committed. */
@Component
class HomeCacheInvalidator {
    private final HomeCache cache;

    HomeCacheInvalidator(HomeCache cache) {
        this.cache = cache;
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    void changed(StorefrontChanged event) {
        cache.clear();
    }
}
