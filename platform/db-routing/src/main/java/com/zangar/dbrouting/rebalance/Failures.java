package com.zangar.dbrouting.rebalance;

import com.zangar.dbrouting.RoutingException;
import java.sql.SQLException;
import org.postgresql.util.PSQLException;

/** A failure in words that are safe to journal and log: no database message, which may quote personal data. */
final class Failures {
    private Failures() { }

    static String describe(Throwable failure) {
        for (Throwable cause = failure; cause != null; cause = cause.getCause()) {
            if (cause instanceof SQLException sql) {
                String constraint = sql instanceof PSQLException postgres && postgres.getServerErrorMessage() != null
                        ? postgres.getServerErrorMessage().getConstraint() : null;
                return "SQLSTATE " + sql.getSQLState() + (constraint == null ? "" : " on " + constraint);
            }
        }
        return failure instanceof RoutingException ? failure.getMessage() : failure.getClass().getSimpleName();
    }
}
