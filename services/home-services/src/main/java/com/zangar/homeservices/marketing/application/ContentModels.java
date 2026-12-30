package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.domain.ContentRules.Variant;
import java.time.LocalDate;
import java.util.List;
import java.util.Objects;
import java.util.UUID;
import java.util.stream.Stream;

/** Inputs and read models of the marketing content library. */
public final class ContentModels {
    private ContentModels() {}

    /** A language that is not written yet is null. */
    public record Variants(Variant ru, Variant kk, Variant en) {
        public List<Variant> present() {
            return Stream.of(ru, kk, en).filter(Objects::nonNull).toList();
        }

        public boolean complete() {
            return ru != null && kk != null && en != null;
        }
    }

    public record ContentInput(String name, Variants variants, List<String> cities, List<String> services, UUID campaignId) {}

    public record ContentFilter(String type, String status, String city, String service, UUID campaignId,
                                LocalDate scheduledFrom, LocalDate scheduledTo) {}

    /** {@code externallyPublished} is always false: the service has no way to publish or send an item. */
    public record ContentItem(UUID id, String type, String status, int version, String name, Variants variants,
                              List<String> cities, List<String> services, UUID campaignId, LocalDate scheduledOn,
                              UUID sourceTaskId, String createdBy, String createdAt, String updatedAt, String submittedBy,
                              String decidedBy, String decidedAt, String decisionNote, boolean externallyPublished) {}

    public record ContentVersion(int version, String name, Variants variants, List<String> cities, List<String> services,
                                 UUID campaignId, String author, String createdAt) {}

    public record ContentEvent(String action, String fromStatus, String toStatus, int version, String note, String actor,
                               String occurredAt) {}
}
