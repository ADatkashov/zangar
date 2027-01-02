package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.domain.StoreMetadata.Fields;
import com.zangar.homeservices.marketing.domain.StoreMetadata.Problem;
import java.util.List;
import java.util.UUID;

public final class StoreExportModels {
    private StoreExportModels() {}

    public record Check(UUID itemId, String target, boolean ok, List<Problem> problems) {}

    public record Texts(Fields ru, Fields kk, Fields en) {}

    public record Exported(UUID id, String name, int version, List<String> cities, List<String> services, Texts texts) {}

    public record Skipped(UUID id, String name, List<Problem> problems) {}

    /** A file for a person to copy from; {@code externallyPublished} is always false. */
    public record Export(String target, String city, String vertical, Boolean verticalEnabled, List<Exported> items,
                         List<Skipped> skipped, boolean externallyPublished) {}
}
