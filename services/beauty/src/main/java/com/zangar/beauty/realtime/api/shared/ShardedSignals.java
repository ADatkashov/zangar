package com.zangar.beauty.realtime.api.shared;

import com.zangar.beauty.realtime.application.SignalReplay;
import com.zangar.beauty.realtime.domain.Audience;
import com.zangar.beauty.realtime.domain.Signal;
import com.zangar.beauty.realtime.domain.SignalPage;
import com.zangar.beauty.shared.Shards;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import org.springframework.stereotype.Component;

/**
 * A client's changes over several shards. Each shard numbers its own events, so the cursor, which clients treat as
 * opaque, holds one position per shard. A cursor of another shape (the shard list changed) starts over with a reset.
 */
@Component
class ShardedSignals {
    private final SignalReplay replay;
    private final Shards shards;

    ShardedSignals(SignalReplay replay, Shards shards) {
        this.replay = replay;
        this.shards = shards;
    }

    SignalPage consumer(String subject, String cursor) {
        if (!shards.several()) {
            return replay.since(Audience.CONSUMER, subject, cursor);
        }
        List<String> codes = shards.codes();
        String[] positions = cursor == null || cursor.isBlank() ? new String[0] : cursor.split("\\.", -1);
        boolean stale = positions.length > 0 && positions.length != codes.size();
        List<Signal> events = new ArrayList<>();
        List<String> next = new ArrayList<>();
        boolean reset = stale;
        for (int i = 0; i < codes.size(); i++) {
            String position = stale || positions.length == 0 ? null : positions[i];
            SignalPage page = shards.on(codes.get(i), () -> replay.since(Audience.CONSUMER, subject, position));
            events.addAll(page.events());
            next.add(page.cursor());
            reset |= page.reset();
        }
        events.sort(Comparator.comparingLong(Signal::id));
        return new SignalPage(reset ? List.of() : events, String.join(".", next), reset);
    }
}
