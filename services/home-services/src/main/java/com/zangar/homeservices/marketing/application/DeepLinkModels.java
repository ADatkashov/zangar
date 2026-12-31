package com.zangar.homeservices.marketing.application;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

public final class DeepLinkModels {
    private DeepLinkModels() {}

    public record Utm(String source, String medium, String campaign, String content) {}

    public record LinkInput(String code, String target, String targetRef, String vertical, String city, UUID campaignId, Utm utm,
                            OffsetDateTime expiresAt) {}

    public record Link(String code, String target, String targetRef, String vertical, String city, UUID campaignId, Utm utm,
                       boolean active, OffsetDateTime expiresAt, OffsetDateTime createdAt) {}

    /** Anonymous totals; they can be inflated by anyone who has the link. */
    public record Counts(long opens, long installs) {}

    /** {@code url} is null until a link domain is configured. */
    public record LinkView(Link link, String path, String url, Counts counts) {}

    public record Links(boolean domainConfigured, boolean enabled, List<LinkView> items) {}

    /** What the app needs to open the right screen and to report the source after sign-in. */
    public record Resolved(String code, String target, String targetRef, String vertical, String city, UUID campaignId, Utm utm) {}
}
