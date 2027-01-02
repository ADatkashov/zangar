package com.zangar.dbrouting;

import java.sql.SQLException;
import javax.sql.DataSource;
import org.springframework.jdbc.datasource.ConnectionHolder;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/** An active transaction on the thread may belong to another data source than the caller's. */
public final class TransactionParticipation {
    private TransactionParticipation() { }

    /**
     * True when the active transaction runs on this data source. A connection that is merely bound to the
     * thread during someone else's transaction is still in auto-commit mode and does not count.
     */
    public static boolean includes(DataSource dataSource) {
        if (!(TransactionSynchronizationManager.getResource(dataSource) instanceof ConnectionHolder holder)) {
            return false;
        }
        try {
            return !holder.getConnection().getAutoCommit();
        } catch (SQLException e) {
            throw new IllegalStateException("cannot inspect the transaction's connection", e);
        }
    }
}
