package com.zangar.homeservices.reviews.application;

import java.util.List;

/** Published reviews as anybody may read them: no identity of the author beyond an initial, no order and no photos. */
public final class PublicReviewViews {
    private PublicReviewViews() {}

    public record PublicReview(int rating, String comment, boolean punctual, boolean quality, boolean tidy, String authorInitial,
                               String createdAt) {}

    public record PublicReviewPage(long total, List<PublicReview> items, boolean hasMore) {}
}
