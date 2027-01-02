package com.zangar.homeservices.realtime.application;

import com.zangar.homeservices.realtime.domain.RealtimeEvent;
import com.zangar.homeservices.realtime.domain.Viewer;
import com.zangar.homeservices.realtime.infrastructure.RealtimeEventRepository;
import com.zangar.homeservices.shared.Shards;
import com.zangar.homeservices.web.ApiException;
import io.micrometer.core.instrument.MeterRegistry;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.stereotype.Service;

/** What a session missed while it was away, under the same visibility rules as live delivery. */
@Service
public class RealtimeReplay {
    /**
     * @param cursor opaque; send it with the next request
     * @param reset  the gap cannot be replayed (too old or too large): re-read every open screen
     */
    public record Page(List<RealtimeEvent.Signal> events, String cursor, boolean reset) {}

    private final RealtimeEventRepository events;
    private final ViewerResolver viewers;
    private final RealtimeProperties properties;
    private final Clock clock;
    private final MeterRegistry meters;
    private final Shards shards;

    RealtimeReplay(RealtimeEventRepository events, ViewerResolver viewers, RealtimeProperties properties, Clock clock, MeterRegistry meters,
                   Shards shards) {
        this.shards = shards;
        this.meters = meters;
        this.events = events;
        this.viewers = viewers;
        this.properties = properties;
        this.clock = clock;
    }

    public Page since(Authentication authentication, String cursor) {
        Viewer viewer = viewers.resolve(authentication);
        // One position per shard, in the shards' order: transaction numbers belong to one database each.
        List<Long> horizons = shards.each(events::horizon);
        Instant now = clock.instant();
        String next = horizons.stream().map(String::valueOf).collect(Collectors.joining("_"))
                + "." + now.getEpochSecond();
        if (cursor == null || cursor.isBlank()) return new Page(List.of(), next, false);
        List<Long> from = new ArrayList<>();
        Instant issued;
        try {
            String[] parts = cursor.split("\\.", -1);
            if (parts.length != 2) throw invalid();
            for (String position : parts[0].split("_", -1)) from.add(Long.parseLong(position));
            issued = Instant.ofEpochSecond(Long.parseLong(parts[1]));
        } catch (NumberFormatException e) {
            throw invalid();
        }
        // Purged rows, or a cursor from other databases: the gap is unknowable.
        if (issued.isBefore(now.minus(properties.retention()).plus(Duration.ofHours(1))) || unusable(from, horizons)) {
            return reset(next);
        }
        var rows = new ArrayList<RealtimeEvent>();
        List<String> codes = shards.codes();
        for (int i = 0; i < codes.size(); i++) {
            long position = from.get(i);
            rows.addAll(shards.on(codes.get(i), () -> events.sinceFor(viewer, position, properties.replayLimit() + 1)));
        }
        if (rows.size() > properties.replayLimit()) return reset(next);
        var visible = rows.stream().filter(viewer::sees).map(RealtimeEvent::signal).toList();
        meters.counter("zangar.realtime.replay", "result", "ok").increment();
        meters.summary("zangar.realtime.replayed.events").record(visible.size());
        return new Page(visible, next, false);
    }

    private static boolean unusable(List<Long> from, List<Long> horizons) {
        if (from.size() != horizons.size()) return true;
        for (int i = 0; i < from.size(); i++) {
            if (from.get(i) < 0 || from.get(i) > horizons.get(i)) return true;
        }
        return false;
    }

    private Page reset(String next) {
        meters.counter("zangar.realtime.replay", "result", "reset").increment();
        return new Page(List.of(), next, true);
    }

    private static ApiException invalid() {
        return new ApiException(HttpStatus.BAD_REQUEST, "invalid_cursor", "The cursor is not valid");
    }
}
