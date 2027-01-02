package com.zangar.homeservices.marketing.application;

import java.util.UUID;
import tools.jackson.databind.JsonNode;
import com.zangar.homeservices.marketing.domain.Audience;

/** Results of the segment use cases. */
public final class SegmentModels {
    private SegmentModels() {}

    public record SegmentView(UUID id, String name, JsonNode rule, boolean active, String createdAt, Audience audience) {}

    /** One audience: its people, how many agreed to marketing push, and how many of those have a device. Null when withheld. */
    public record AudienceCount(Audience audience, Long people, Long consented, Long withDevice, int minCohort) {}

    /** size and pushReachable are null when the cohort is smaller than the minimum. */
    public record Estimate(UUID segmentId, Long size, Long pushReachable, boolean belowThreshold, int minCohort) {}
}
