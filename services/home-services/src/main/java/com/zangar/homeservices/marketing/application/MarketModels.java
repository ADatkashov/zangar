package com.zangar.homeservices.marketing.application;

import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

/** Market intelligence: competitors and sourced observations. */
public final class MarketModels {
    private MarketModels() {}

    public record CompetitorInput(String name, String direction, String websiteUrl, String note, boolean active) {}

    public record Competitor(UUID id, String name, String direction, String websiteUrl, String note, boolean active,
            OffsetDateTime updatedAt) {}

    public record ObservationInput(UUID competitorId, String category, String kind, String origin, String direction,
            String city, String title, String body, String sourceUrl, LocalDate retrievedOn) {}

    public record Observation(UUID id, UUID competitorId, String competitorName, String category, String kind, String origin,
            String direction, String city, String title, String body, String sourceUrl, LocalDate retrievedOn,
            boolean archived, String updatedBy, OffsetDateTime createdAt, OffsetDateTime updatedAt) {}

    public record ObservationFilter(UUID competitorId, String category, String kind, String direction, LocalDate from,
            LocalDate to, boolean includeArchived) {}

    public record Count(String category, String kind, long count) {}

    /**
     * Observations of a period (date retrieved, or date entered when there is none). The three lists never mix; truncated
     * means a list was cut at its limit while the counts stay complete.
     */
    public record MarketReport(LocalDate from, LocalDate to, long total, List<Count> counts, List<Observation> confirmedFacts,
            List<Observation> assumptions, List<Observation> recommendations, boolean truncated) {}
}
