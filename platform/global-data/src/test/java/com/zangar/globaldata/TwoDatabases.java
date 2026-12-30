package com.zangar.globaldata;

import com.zangar.globaldata.consumer.ProjectionHandler;
import com.zangar.globaldata.hub.InboundHandler;
import com.zangar.globaldata.hub.Inbox;
import com.zangar.globaldata.hub.StateStreams;
import com.zangar.globaldata.producer.Outbox;
import com.zangar.globaldata.producer.OutboxRelay;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.time.Duration;
import java.util.List;
import java.util.Set;
import java.util.function.Consumer;
import org.flywaydb.core.Flyway;
import org.postgresql.ds.PGSimpleDataSource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.testcontainers.postgresql.PostgreSQLContainer;
import tools.jackson.databind.JsonNode;

/** A domain database and a platform database, disposable, with one small replicated aggregate between them. */
final class TwoDatabases {
    static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17");
    static {
        POSTGRES.start();
    }
    private static int sequence;

    final PGSimpleDataSource domain;
    final PGSimpleDataSource platform;
    final JdbcTemplate domainDb;
    final JdbcTemplate platformDb;
    final TransactionTemplate domainTx;
    final TransactionTemplate platformTx;
    final SimpleMeterRegistry meters = new SimpleMeterRegistry();
    final Outbox outbox;
    final StateStreams streams;
    final Inbox inbox;
    /** Lets a test fail the handler between its writes and the commit. */
    Consumer<Envelope> platformFault = event -> { };

    TwoDatabases() {
        int number = ++sequence;
        domain = database("domain" + number, "domain");
        platform = database("platform" + number, "platform-core");
        domainDb = new JdbcTemplate(domain);
        platformDb = new JdbcTemplate(platform);
        domainTx = new TransactionTemplate(new DataSourceTransactionManager(domain));
        platformTx = new TransactionTemplate(new DataSourceTransactionManager(platform));
        domainDb.execute("CREATE TABLE item_copy (id text PRIMARY KEY, label text NOT NULL)");
        platformDb.execute("CREATE TABLE item (id text PRIMARY KEY, label text)");
        platformDb.execute("CREATE TABLE fact (label text NOT NULL)");
        outbox = new Outbox("home", domain);
        streams = new StateStreams(platformDb);
        inbox = new Inbox(platformDb, platformTx, List.of(itemHandler(), factHandler()), meters);
    }

    private static PGSimpleDataSource database(String name, String migrations) {
        new JdbcTemplate(source(POSTGRES.getDatabaseName())).execute("CREATE DATABASE " + name);
        PGSimpleDataSource dataSource = source(name);
        Flyway.configure().dataSource(dataSource)
                .locations("classpath:zangar-global/db/migration/" + migrations).load().migrate();
        return dataSource;
    }

    private static PGSimpleDataSource source(String database) {
        PGSimpleDataSource dataSource = new PGSimpleDataSource();
        dataSource.setUrl("jdbc:postgresql://" + POSTGRES.getHost() + ":" + POSTGRES.getMappedPort(5432) + "/"
                + database);
        dataSource.setUser(POSTGRES.getUsername());
        dataSource.setPassword(POSTGRES.getPassword());
        return dataSource;
    }

    private InboundHandler itemHandler() {
        return handler("reference.item.changed", InboundHandler.Ordering.STATE, event -> {
            if (event.deleted()) {
                platformDb.update("DELETE FROM item WHERE id = ?", event.aggregateId());
                streams.erase("reference", "reference.item.state", "item", event.aggregateId());
            } else {
                platformDb.update("INSERT INTO item VALUES (?, ?) ON CONFLICT (id) DO UPDATE SET label = "
                        + "excluded.label", event.aggregateId(), event.payload().get("label").asString());
                streams.publish(StateStreams.State.of("reference", "reference.item.state", "item",
                        event.aggregateId(), event.payload()));
            }
            platformFault.accept(event);
        });
    }

    private InboundHandler factHandler() {
        return handler("reference.note.recorded", InboundHandler.Ordering.FACT,
                event -> platformDb.update("INSERT INTO fact VALUES (?)", event.payload().get("label").asString()));
    }

    private static InboundHandler handler(String type, InboundHandler.Ordering ordering, Consumer<Envelope> body) {
        return new InboundHandler() {
            @Override
            public String type() {
                return type;
            }

            @Override
            public Ordering ordering() {
                return ordering;
            }

            @Override
            public Set<String> sources() {
                return Set.of("home");
            }

            @Override
            public void handle(Envelope event) {
                body.accept(event);
            }
        };
    }

    static JsonNode label(String label) {
        return Json.MAPPER.createObjectNode().put("label", label);
    }

    Envelope write(String id, String label) {
        return domainTx.execute(tx -> outbox.append(Outbox.Change.of("reference.item.changed", "item", id,
                label(label))));
    }

    Delivery.Transport direct() {
        return events -> events.stream().map(event -> inbox.receive("home", event)).toList();
    }

    OutboxRelay relay(Delivery.Transport transport, int maxAttempts) {
        return new OutboxRelay(domain, transport, new OutboxRelay.Settings(50, maxAttempts, Duration.ZERO,
                Duration.ZERO, Duration.ofMinutes(1)), meters);
    }

    ChangeFeed.Source feed() {
        return (stream, after, limit, snapshot) -> streams.read(stream, after, limit);
    }

    ProjectionHandler projection() {
        return new ProjectionHandler() {
            @Override
            public String stream() {
                return "reference";
            }

            @Override
            public void upsert(Envelope state, JdbcTemplate jdbc) {
                jdbc.update("INSERT INTO item_copy VALUES (?, ?) ON CONFLICT (id) DO UPDATE SET label = "
                        + "excluded.label", state.aggregateId(), state.payload().get("label").asString());
            }

            @Override
            public void remove(String type, String id, JdbcTemplate jdbc) {
                jdbc.update("DELETE FROM item_copy WHERE id = ?", id);
            }
        };
    }

    void publish(String id, String label) {
        platformTx.executeWithoutResult(tx -> streams.publish(
                StateStreams.State.of("reference", "reference.item.state", "item", id, label(label))));
    }

    List<String> copy() {
        return domainDb.queryForList("SELECT id || '=' || label FROM item_copy ORDER BY id", String.class);
    }

    long count(JdbcTemplate db, String sql) {
        return db.queryForObject(sql, Long.class);
    }
}
