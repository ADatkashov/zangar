package com.zangar.dbrouting.events;

import javax.sql.DataSource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/** Records an event in the same local transaction as the business change. */
public final class Outbox {
    private final JdbcTemplate jdbc;

    public Outbox(DataSource dataSource) {
        this.jdbc = new JdbcTemplate(dataSource);
    }

    public void append(Event event) {
        if (!TransactionSynchronizationManager.isActualTransactionActive()) {
            throw new IllegalStateException("an outbox event must be written inside the business transaction");
        }
        jdbc.update("INSERT INTO event_outbox (id, domain_code, city_id, event_type, aggregate_id, payload) "
                + "VALUES (?, ?, ?, ?, ?, ?::jsonb)", event.id(), event.domain(), event.cityId(), event.type(),
                event.aggregateId(), event.payload());
    }
}
