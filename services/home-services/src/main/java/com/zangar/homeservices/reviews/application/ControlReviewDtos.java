package com.zangar.homeservices.reviews.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

/** Review complaints (079), reply threads and rating analytics (080). */
public final class ControlReviewDtos {
    private ControlReviewDtos() {}

    public record ComplaintInput(@NotBlank @Pattern(regexp = "inaccurate|abusive|not_real|not_order|extortion|other") String reason,
                          @Size(max = 500) String comment) {}

    public record ComplaintDecision(@NotBlank @Pattern(regexp = "in_work|resolved|rejected") String decision,
                             @Size(max = 500) String resolution, Boolean hideReview) {}

    public record Complaint(UUID id, String number, UUID reviewId, UUID bookingId, String orderNumber, int rating, String reviewComment,
                     boolean reviewPublished, UUID partnerId, String partnerName, String reason, String priority, String comment,
                     String status, String resolution, OffsetDateTime createdAt, OffsetDateTime decidedAt) {}

    public record ComplaintCounts(long created, long inWork, long resolved, long rejected) {}

    public record ComplaintPage(long total, ComplaintCounts counts, List<Complaint> items) {}

    public record ReplyInput(@NotBlank @Size(max = 1000) String body) {}

    public record Reply(UUID id, String authorRole, String body, OffsetDateTime createdAt) {}

    public record Distribution(int stars, long count) {}

    public record TimelinePoint(LocalDate date, BigDecimal average, long reviews) {}

    public record TopSpecialist(UUID specialistId, String name, String specialtyRu, BigDecimal average, long reviews) {}

    public record CategoryRating(UUID categoryId, String titleRu, String titleKk, String titleEn, BigDecimal average, long reviews,
                          BigDecimal delta) {}

    public record ModerationCounts(long published, long hidden, long pending) {}

    /** Published reviews only. {@code previousAverage}/{@code delta} compare with the equally long period before {@code from}. */
    public record Analytics(OffsetDateTime from, OffsetDateTime to, long total, BigDecimal average, BigDecimal previousAverage,
                     BigDecimal delta, long positive, long neutral, long negative, long withDispute, String bucket,
                     List<Distribution> distribution, List<TimelinePoint> timeline, List<TopSpecialist> topSpecialists,
                     List<CategoryRating> categories, ModerationCounts moderation) {}
}
