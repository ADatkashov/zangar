package com.zangar.homeservices.analytics.application;

import java.util.List;
import java.util.UUID;

/** Saved report filters. */
public final class TemplateModels {
    private TemplateModels() {}

    public record Params(String group, String city, UUID categoryId, UUID partnerId, List<String> statuses, Boolean paidOnly) {}

    public record Template(UUID id, String name, String type, Params params, String createdAt) {}
}
