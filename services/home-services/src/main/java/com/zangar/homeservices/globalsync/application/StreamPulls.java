package com.zangar.homeservices.globalsync.application;

import com.zangar.globaldata.ChangeFeed;
import com.zangar.globaldata.consumer.ProjectionHandler;
import com.zangar.globaldata.consumer.ProjectionSync;
import com.zangar.globaldata.http.HttpPlatform;
import com.zangar.homeservices.globalsync.infrastructure.CityProjection;
import com.zangar.homeservices.globalsync.infrastructure.CompanyProjection;
import com.zangar.homeservices.globalsync.infrastructure.IdentityProjection;
import com.zangar.homeservices.shared.GlobalSwitches;
import com.zangar.homeservices.shared.Shards;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.Tags;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import javax.sql.DataSource;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Reads the platform streams this service consumes: restrictions and deletions on every shard (each sends its own
 * notifications), cities and companies on the primary.
 */
@Component
@ConditionalOnProperty(name = "zangar.global.enabled", havingValue = "true")
@Profile("!migrate")
public class StreamPulls {
    private static final Logger log = LoggerFactory.getLogger(StreamPulls.class);
    private static final int PAGE = 200;

    private record Pull(ProjectionSync sync, Set<String> tombstoned) { }

    private final HttpPlatform platform;
    private final DataSource dataSource;
    private final Shards shards;
    private final GlobalSwitches switches;
    private final MeterRegistry meters;
    private final Map<String, Pull> pulls = new HashMap<>();

    StreamPulls(HttpPlatform platform, DataSource dataSource, Shards shards, GlobalSwitches switches,
            MeterRegistry meters) {
        this.platform = platform;
        this.dataSource = dataSource;
        this.shards = shards;
        this.switches = switches;
        this.meters = meters;
    }

    @Scheduled(initialDelayString = "${zangar.global.pull-interval:PT5S}",
            fixedDelayString = "${zangar.global.pull-interval:PT5S}")
    void scheduled() {
        pull();
    }

    /** One round of every stream; a failing one is logged and does not stop the others. */
    public synchronized void pull() {
        for (String code : shards.codes()) {
            boolean primary = code == null || Objects.equals(code, shards.primary());
            if (switches.identity()) {
                run(code, "identity-home", primary);
            }
            if (primary && switches.cities()) {
                run(code, "cities", true);
            }
            if (primary && switches.companies()) {
                run(code, "companies", true);
            }
        }
    }

    private void run(String code, String stream, boolean primary) {
        try {
            Pull pull = pulls.computeIfAbsent(code + "/" + stream, k -> create(code, stream, primary));
            pull.sync().pull();
            pull.tombstoned().clear();
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        } catch (Exception e) {
            meters.counter("zangar.global.projection.failed", "stream", stream).increment();
            log.warn("platform stream not read: {} {}", stream, e.getClass().getSimpleName());
        }
    }

    private Pull create(String code, String stream, boolean primary) {
        DataSource target = code == null ? dataSource : shards.router().sideDataSource(code);
        Set<String> tombstoned = new HashSet<>();
        ProjectionHandler handler = switch (stream) {
            case "cities" -> new CityProjection();
            case "companies" -> new CompanyProjection();
            default -> new IdentityProjection(primary, tombstoned);
        };
        ChangeFeed.Source source = (name, after, limit, snapshot) -> {
            ChangeFeed.Page page = platform.read(name, after, limit, snapshot);
            page.changes().stream().map(ChangeFeed.Change::event)
                    .filter(e -> e.deleted() && "account".equals(e.aggregateType()))
                    .forEach(e -> tombstoned.add(e.aggregateId()));
            return page;
        };
        Tags shard = code == null ? Tags.empty() : Tags.of("shard", code);
        return new Pull(new ProjectionSync(target, source, handler, PAGE, meters, shard), tombstoned);
    }
}
