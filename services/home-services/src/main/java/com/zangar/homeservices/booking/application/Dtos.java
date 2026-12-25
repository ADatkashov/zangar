package com.zangar.homeservices.booking.application;

import com.zangar.homeservices.catalog.application.OfferDtos.Addon;
import com.zangar.homeservices.orders.application.OrderDtos;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

/** Wire types of the Home Services API (api/openapi.yaml is the contract). */
public final class Dtos {
    private Dtos() {}

    /**
     * The customer's order. The price is the server's snapshot of the offer at creation ({@code priceType} says how to read it);
     * a price is never taken from the client. {@code serviceImageUrl} is a short-lived read URL or null.
     */
    public record BookingView(UUID id, String status, UUID serviceId, String serviceTitle, String slot,
                              String street, String apartment, String note, String createdAt, String updatedAt,
                              int version, String specialistName,
                              String orderNumber, boolean urgent, boolean materialsNeeded, String priceType, Integer priceFrom,
                              String currency, Double latitude, Double longitude, String entrance, String floor,
                              String addressComment, int photoCount, String serviceImageUrl,
                              String decisionDeadline, String cancelReasonCategory) {}

    public record CreateBooking(
            @NotNull UUID serviceId,
            @NotNull OffsetDateTime slot,
            @NotBlank @Size(max = 200) String street,
            @NotBlank @Size(max = 20) String apartment,
            @Size(max = 500) String note,
            Boolean urgent,
            Boolean materialsNeeded,
            @DecimalMin("-90.0") @DecimalMax("90.0") Double latitude,
            @DecimalMin("-180.0") @DecimalMax("180.0") Double longitude,
            @Size(max = 20) String entrance,
            @Size(max = 20) String floor,
            @Size(max = 300) String addressComment,
            @Size(max = 5) List<@NotNull UUID> photoIds) {}

    /** Control's client row: a customer who placed orders. The phone number stays in Identity; no order content is shown. */
    public record PerformanceMonth(String month, long completed, long reviews, BigDecimal rating) {}
    public record PerformanceReport(long orders, long completed, long reviews, BigDecimal rating,
                                    long orders30, long completed30, long cancelled30, long punctual, long quality, long tidy,
                                    List<Long> stars, List<PerformanceMonth> months) {}
    public record DashboardBucket(int daysAgo, int hour, String status, long orders) {}
    public record DashboardSummary(String asOf, long needsAttention, long clients, long partners, List<DashboardBucket> buckets) {}
    public record ControlClientPage(long total, long active, long recent, long matched, List<ControlClientView> items) {}
    public record ControlClientView(String subject, String displayName, int orders, String lastOrderAt, String firstOrderAt) {}

    /**
     * Partner-side view of a request: what the master needs to do the job. The only consumer identity is the
     * masked display name (B2, owner decision 2026-12-13); no phone number or subject ever leaves the service.
     * {@code priceType}/{@code priceFrom}/{@code currency} are the server's creation snapshot of the offer price
     * (never client-supplied); {@code cancelledBy} is the actor role of the cancelling event (consumer, business,
     * control or pro), null while not cancelled. The consumer's free-text cancel reason stays consumer-only
     * by the existing privacy rule and is deliberately not exposed here.
     */
    public record PartnerBookingView(UUID id, String status, UUID serviceId, String serviceTitle, String slot,
                                     String street, String apartment, String note, String createdAt,
                                     int version, UUID specialistId, String specialistName,
                                     String orderNumber, boolean urgent, boolean materialsNeeded, int problemPhotoCount,
                                     String priceType, Integer priceFrom, String currency, String cancelledBy,
                                     Double latitude, Double longitude, String decisionDeadline, String cancelReasonCategory,
                                     String customerName, int slotMinutes) {}

    /** One partner-visible history entry of a booking: the action and who acted (role only, never a subject). */
    public record PartnerEventView(String action, String fromStatus, String toStatus, String actorRole, String at, String reason) {}

    public record Reschedule(@NotNull OffsetDateTime slot) {}

    public record Assign(@NotNull UUID specialistId) {}

    /**
     * Why the partner declines a pending request (blocker B3, ref 23). Optional for backward compatibility:
     * older clients send no body. The reason (and optional comment) is stored on the decline audit event and
     * is visible to the consumer and Control; it never changes who may decide or the resulting status.
     */
    public record DeclineRequest(
            @Pattern(regexp = "^no_specialists|overloaded|out_of_scope|out_of_area|other$") String reason,
            @Size(max = 240) String comment) {}

    /**
     * Why the specialist declines an assignment (ref 23). Optional for backward compatibility:
     * older clients send no body. The reason (and optional comment) is stored on the decline
     * audit event detail exactly like the partner decline (B3): "reason" or "reason: comment",
     * bounded by the same 300-char detail check (reason ≤10 + comment ≤240).
     */
    public record ProDeclineRequest(
            @Pattern(regexp = "^busy|far|specialty|personal|other$") String reason,
            @Size(max = 240) String comment) {}


    /** Specialist-side view of a job: what is needed on site. No consumer identity is exposed.
     *  Coordinates (when the customer supplied a map point) let the app show the address on a map. */
    public record ProJobView(UUID id, String status, String serviceTitle, String slot, String street, String apartment,
                             String note, int version, String orderNumber, boolean urgent, boolean materialsNeeded,
                             int problemPhotoCount, Double latitude, Double longitude, String cancelReasonCategory,
                             String customerName, String slotEnd, String startedAt, String acceptedAt, String enRouteAt,
                             String arrivedAt) {}

    /**
     * A platform-mediated call session (B2). {@code mode} is the provider's honesty label: {@code mock} on
     * DEV/TEST means no real call was placed. Neither side's phone number ever appears here.
     */
    public record CallSessionView(UUID id, UUID bookingId, String customerName, String status, String mode, String expiresAt) {}

    /** Control audit entry. */
    public record AuditEntry(long id, String action, String actorRole, String actorSubject, String fromStatus,
                             String toStatus, String detail, String at) {}

    public record ProposeEstimate(@NotBlank @Pattern(regexp = "estimate|extra") String kind, @NotBlank @Size(max = 120) String title,
                                  @NotNull @Min(1) @Max(10000000) Integer amountTenge, @Size(max = 500) String note,
                                  @Size(max = 50) List<@jakarta.validation.Valid EstimateLineInput> lines) {}

    /** One priced position of an estimate: integer tenge, the total is qty * unit price. */
    public record EstimateLineInput(@NotBlank @Pattern(regexp = "service|material") String kind,
                                    @NotBlank @Size(max = 120) String title,
                                    @NotNull @Min(1) @Max(100000) Integer qty,
                                    @Size(max = 20) String unit,
                                    @NotNull @Min(1) @Max(10000000) Integer unitPriceTenge) {}

    public record EstimateLineView(UUID id, String kind, String title, int qty, String unit, int unitPriceTenge, int lineTotalTenge, int position) {}

    public record EstimateView(UUID id, UUID bookingId, String kind, String title, int amountTenge, String note, String status,
                               String createdAt, String decidedAt, List<EstimateLineView> lines, int revision, String revisedAt) {}

    public record RequestPhoto(@NotBlank @Pattern(regexp = "before|after|evidence") String kind,
                               @NotBlank @Pattern(regexp = "image/jpeg|image/png|image/webp") String contentType,
                               @NotNull @Min(1) @Max(10485760) Integer sizeBytes) {}

    public record PhotoView(UUID id, UUID bookingId, String kind, String contentType, int sizeBytes, String status, String createdAt) {}

    public record PhotoViewUrl(String url, String expiresAt) {}

    /** A photo of the problem attached by the customer (never the master's evidence). */
    public record ProblemPhotoView(UUID id, String contentType, int sizeBytes, String status, String createdAt) {}

    public record RequestOrderPhoto(@NotBlank @Pattern(regexp = "image/jpeg|image/png|image/webp") String contentType,
                                    @NotNull @Min(1) @Max(10485760) Integer sizeBytes) {}

    public record OrderPhotoUpload(ProblemPhotoView photo, String uploadUrl, String expiresAt) {}

    public record PhotoUpload(PhotoView photo, String uploadUrl, String expiresAt) {}

    /**
     * One review per order. The comment is at most 500 characters; the three criteria are independent and default to "not selected";
     * {@code photoIds} are the customer's own uploaded review photos (at most five).
     */
    public record SubmitReview(@NotNull @Min(1) @Max(5) Integer rating, @Size(max = 500) String comment, Boolean punctual,
                               Boolean quality, Boolean tidy, @Size(max = 5) List<@NotNull UUID> photoIds) {}

    /** The customer's review. {@code published} is Control's decision: only published reviews count in public ratings. */
    public record ReviewView(UUID id, UUID bookingId, int rating, String comment, String createdAt, OrderDtos.ReviewCriteria criteria,
                             boolean published, List<OrderDtos.ReviewPhotoView> photos) {}

    public record OpenDispute(@NotNull @Pattern(regexp = "price|quality|no_show|damage|other") String reason,
                              @NotBlank @Size(max = 1000) String description) {}

    public record ResolveDispute(@NotNull @Pattern(regexp = "resolved|rejected") String outcome, @NotBlank @Size(max = 1000) String resolution) {}

    public record DisputeView(UUID id, UUID bookingId, String reason, String description, String status, String resolution,
                              String createdAt, String resolvedAt) {}

    /**
     * Control's dispute queue row: the dispute plus its order context (all tenants).
     * No consumer identity is exposed; the client side of a dispute is read from its thread.
     */
    public record ControlDisputeView(UUID id, UUID bookingId, String reason, String description, String status, String resolution,
                                     String createdAt, String resolvedAt, String orderNumber, String serviceTitle,
                                     String partnerName, String specialistName, String priceType, Integer priceFrom,
                                     String currency, String slot, String completedAt) {}

    /** One message in a dispute or support thread. The client generates {@code id} so a retry replays instead of duplicating. */
    public record ThreadMessageInput(@NotNull UUID id, @NotBlank @Size(max = 1000) String body,
                                     @Size(max = 5) List<@NotNull UUID> photoIds) {}

    public record ThreadMessageView(UUID id, String authorRole, String body, List<ThreadPhotoView> photos, String createdAt) {}

    /** A photo reserved for a thread context (one dispute or one support request), attached to a message on send. */
    public record ThreadPhotoView(UUID id, String contentType, int sizeBytes, String status, String createdAt) {}

    public record ThreadPhotoUpload(ThreadPhotoView photo, String uploadUrl, String expiresAt) {}

    public record RequestThreadPhoto(@NotBlank @Pattern(regexp = "image/jpeg|image/png|image/webp") String contentType,
                                     @NotNull @Min(1) @Max(10485760) Integer sizeBytes) {}

    /** The customer's confirmation that the job was completed. */
    public record CompletionView(UUID bookingId, String confirmedAt) {}
}
