package com.zangar.homeservices.marketing.application;

import java.util.UUID;
import tools.jackson.databind.JsonNode;

/** Results of the segment use cases. */
public final class SegmentModels {
    private SegmentModels() {}

    public record SegmentView(UUID id, String name, JsonNode rule, boolean active, String createdAt) {}

    /** size and pushReachable are null when the cohort is smaller than the minimum. */
    public record Estimate(UUID segmentId, Long size, Long pushReachable, boolean belowThreshold, int minCohort) {}
}
