package com.zangar.dbrouting.events;

import java.util.function.Consumer;
import javax.sql.DataSource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Applies each event once per consumer: the inbox mark and the handler's writes commit together. With a
 * routing data source, call it with the destination route bound; an open transaction is joined.
 */
public final class IdempotentConsumer {
    private final String name;
    private final JdbcTemplate jdbc;
    private final TransactionTemplate transaction;

    public IdempotentConsumer(String name, DataSource dataSource) {
        this.name = name;
        this.jdbc = new JdbcTemplate(dataSource);
        this.transaction = new TransactionTemplate(new DataSourceTransactionManager(dataSource));
    }

    /** Returns false when the event had already been applied. */
    public boolean handle(Event event, Consumer<JdbcTemplate> handler) {
        return transaction.execute(tx -> {
            int first = jdbc.update("INSERT INTO event_inbox (consumer, event_id, city_id) VALUES (?, ?, ?) "
                    + "ON CONFLICT DO NOTHING", name, event.id(), event.cityId());
            if (first == 0) {
                return false;
            }
            handler.accept(jdbc);
            return true;
        });
    }
}
