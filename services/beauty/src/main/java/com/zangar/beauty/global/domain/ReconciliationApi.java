package com.zangar.beauty.global.domain;

import java.util.List;
import tools.jackson.databind.JsonNode;

/** platform-core's read-only comparison of what a domain holds with what the platform holds for it. */
public interface ReconciliationApi {
    int MAX_PAGE = 500;

    record Entry(String id, JsonNode payload) { }

    record RecordPage(String kind, String after, boolean last, List<Entry> entries) { }

    record RecordDiff(List<String> missing, List<String> different, List<String> extra, List<String> erased) { }

    record Held(String kind, String subject, String scope, String name, boolean allowed) { }

    record ChoiceDiff(List<Integer> violations, List<Integer> stricter, List<Integer> unknown, List<Integer> erased) { }

    RecordDiff records(RecordPage page);

    ChoiceDiff choices(List<Held> choices);
}
