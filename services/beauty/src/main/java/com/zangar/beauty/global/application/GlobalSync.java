package com.zangar.beauty.global.application;

import com.zangar.beauty.global.infrastructure.CityProjection;
import com.zangar.beauty.global.infrastructure.GlobalViews;
import com.zangar.beauty.global.infrastructure.IdentityProjection;
import com.zangar.beauty.shared.GlobalSwitches;
import com.zangar.beauty.shared.Shards;
import com.zangar.globaldata.ChangeFeed;
import com.zangar.globaldata.consumer.ProjectionHandler;
import com.zangar.globaldata.consumer.ProjectionSync;
import io.micrometer.core.instrument.MeterRegistry;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import javax.sql.DataSource;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/** Keeps the local projections of the streams that are switched on, on the primary shard. */
@Component
@ConditionalOnProperty(name = "zangar.global.enabled", havingValue = "true")
@Profile("!migrate")
public class GlobalSync {
    private static final Logger log = LoggerFactory.getLogger(GlobalSync.class);
    private static final int PAGE = 200;

    private final Shards shards;
    private final DataSource dataSource;
    private final ChangeFeed.Source platform;
    private final GlobalViews views;
    private final MeterRegistry meters;
    private final GlobalSwitches switches;
    private Map<String, ProjectionSync> syncs;

    GlobalSync(Shards shards, DataSource dataSource, ChangeFeed.Source platform, GlobalViews views,
               MeterRegistry meters, GlobalSwitches switches) {
        this.shards = shards;
        this.dataSource = dataSource;
        this.platform = platform;
        this.views = views;
        this.meters = meters;
        this.switches = switches;
    }

    /** One stream that is unavailable does not stop the other; its projection stays as last received. */
    @Scheduled(initialDelayString = "${zangar.global.interval}", fixedDelayString = "${zangar.global.interval}")
    public synchronized void pull() {
        syncs().forEach((stream, sync) -> {
            try {
                sync.pull();
                views.synced(stream);
            } catch (Exception e) {
                if (e instanceof InterruptedException) {
                    Thread.currentThread().interrupt();
                }
                log.warn("global stream {} was not read: {}", stream, e.getClass().getSimpleName());
            }
        });
    }

    /** Re-reads a stream from the start at the next pull. */
    public synchronized void resync(String stream) {
        syncs().get(stream).resync();
    }

    private Map<String, ProjectionSync> syncs() {
        if (syncs == null) {
            DataSource primary = shards.several() ? shards.side(shards.primary()) : dataSource;
            Map<String, ProjectionSync> built = new LinkedHashMap<>();
            List<ProjectionHandler> handlers = new ArrayList<>();
            if (switches.cities()) {
                handlers.add(new CityProjection());
            }
            if (switches.identity()) {
                handlers.add(new IdentityProjection());
            }
            for (ProjectionHandler handler : handlers) {
                built.put(handler.stream(), new ProjectionSync(primary, platform, handler, PAGE, meters));
            }
            syncs = built;
        }
        return syncs;
    }
}
