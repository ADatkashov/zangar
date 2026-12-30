package com.zangar.beauty.appointment.api.shared;

import com.zangar.beauty.appointment.domain.ListSlice;
import com.zangar.beauty.appointment.domain.ListWindow;
import com.zangar.beauty.shared.Shards;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.function.Function;

/**
 * One page of a consumer's visits out of the pages of several shards, newest first. A start date pages forward from
 * it, otherwise page 0 holds the newest visits: the same rules as the single query.
 */
public final class MergedWindows {
    private MergedWindows() {}

    public static <T> ListSlice<T> of(Shards shards, ListWindow window, Function<T, OffsetDateTime> time,
                                      Function<T, String> id, Function<ListWindow, ListSlice<T>> read) {
        if (!shards.several()) {
            return read.apply(window);
        }
        long needed = window.offset() + window.size();
        List<ListSlice<T>> parts = shards.each(() -> {
            List<T> items = new ArrayList<>();
            ListSlice<T> part;
            int number = 0;
            do {
                part = read.apply(new ListWindow(window.from(), window.to(), number++, window.size()));
                items.addAll(part.items());
            } while (part.hasNext() && items.size() < needed);
            return new ListSlice<>(items, part.hasNext());
        });
        Comparator<OffsetDateTime> direction = window.forward() ? Comparator.naturalOrder() : Comparator.reverseOrder();
        List<T> all = parts.stream().flatMap(p -> p.items().stream())
                .sorted(Comparator.comparing(time, direction).thenComparing(id)).toList();
        List<T> page = new ArrayList<>(all.stream().skip(window.offset()).limit(window.size()).toList());
        if (window.forward()) {
            java.util.Collections.reverse(page);
        }
        return new ListSlice<>(page, all.size() > needed || parts.stream().anyMatch(ListSlice::hasNext));
    }
}
