package com.zangar.beauty.global.application;

import com.zangar.beauty.shared.Shards;
import com.zangar.globaldata.Delivery;
import com.zangar.globaldata.producer.Outbox;
import com.zangar.globaldata.producer.OutboxRelay;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.Tags;
import java.time.Duration;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import javax.sql.DataSource;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/** Sends the outbox of the only database, or of every shard: each holds the events of the changes it served. */
@Component
@ConditionalOnProperty(name = "zangar.global.enabled", havingValue = "true")
@Profile("!migrate")
public class GlobalRelay {
    private static final Logger log = LoggerFactory.getLogger(GlobalRelay.class);
    private static final Duration DELIVERED_KEPT = Duration.ofDays(7);
    /** A round ends even while events keep arriving. */
    private static final int BATCHES_PER_ROUND = 20;

    private record Sender(OutboxRelay relay, Outbox outbox) { }

    private final Shards shards;
    private final DataSource dataSource;
    private final Delivery.Transport platform;
    private final MeterRegistry meters;
    private final Map<String, Sender> senders = new ConcurrentHashMap<>();

    GlobalRelay(Shards shards, DataSource dataSource, Delivery.Transport platform, MeterRegistry meters) {
        this.shards = shards;
        this.dataSource = dataSource;
        this.platform = platform;
        this.meters = meters;
    }

    @Scheduled(initialDelayString = "${zangar.global.interval}", fixedDelayString = "${zangar.global.interval}")
    void sweep() {
        send();
    }

    /** One round over every shard; one shard's failure does not stop the others. The number of events delivered. */
    public int send() {
        int delivered = 0;
        for (String code : shards.several() ? shards.codes() : java.util.List.of("")) {
            try {
                Sender sender = senders.computeIfAbsent(code, this::sender);
                int batch;
                int batches = 0;
                do {
                    batch = sender.relay().drain();
                    delivered += batch;
                } while (batch > 0 && ++batches < BATCHES_PER_ROUND);
                sender.outbox().purgeDelivered(DELIVERED_KEPT);
            } catch (RuntimeException e) {
                // Database messages can quote row values.
                log.warn("global outbox of shard {} was not sent: {}", code, e.getClass().getSimpleName());
            }
        }
        return delivered;
    }

    private Sender sender(String code) {
        DataSource source = code.isEmpty() ? dataSource : shards.side(code);
        return new Sender(new OutboxRelay(source, platform, OutboxRelay.Settings.defaults(), meters,
                Tags.of("shard", code)), new Outbox("beauty", source));
    }
}
