package com.zangar.homeservices.payments.infrastructure;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;

/** Timestamps leave the module as ISO-8601 strings. */
final class SqlTimes {
    private SqlTimes() {}

    static String iso(ResultSet rs, String column) throws SQLException {
        return text(rs.getObject(column, OffsetDateTime.class));
    }

    static String iso(ResultSet rs, int column) throws SQLException {
        return text(rs.getObject(column, OffsetDateTime.class));
    }

    private static String text(OffsetDateTime t) {
        return t == null ? null : t.toString();
    }
}
