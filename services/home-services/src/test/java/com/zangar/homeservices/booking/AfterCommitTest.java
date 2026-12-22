package com.zangar.homeservices.booking;

import com.zangar.homeservices.AfterCommit;
import static org.junit.jupiter.api.Assertions.assertEquals;

import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.Test;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionSynchronizationUtils;

class AfterCommitTest {
    @Test
    void cleanupWithoutTransactionRunsImmediately() {
        AtomicInteger calls = new AtomicInteger();
        AfterCommit.run(calls::incrementAndGet);
        assertEquals(1, calls.get());
    }

    @Test
    void cleanupWaitsForCommit() {
        AtomicInteger calls = new AtomicInteger();
        TransactionSynchronizationManager.initSynchronization();
        try {
            AfterCommit.run(calls::incrementAndGet);
            assertEquals(0, calls.get());
            TransactionSynchronizationUtils.triggerAfterCommit();
            TransactionSynchronizationUtils.triggerAfterCompletion(TransactionSynchronization.STATUS_COMMITTED);
            assertEquals(1, calls.get());
        } finally {
            TransactionSynchronizationManager.clearSynchronization();
        }
    }

    @Test
    void rollbackKeepsTheStoredObject() {
        AtomicInteger calls = new AtomicInteger();
        TransactionSynchronizationManager.initSynchronization();
        try {
            AfterCommit.run(calls::incrementAndGet);
            TransactionSynchronizationUtils.triggerAfterCompletion(TransactionSynchronization.STATUS_ROLLED_BACK);
            assertEquals(0, calls.get());
        } finally {
            TransactionSynchronizationManager.clearSynchronization();
        }
    }
}
