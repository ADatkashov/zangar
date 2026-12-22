package com.zangar.homeservices.booking;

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

    public record Master(String name, String photoUrl, BigDecimal rating, int reviews) {}

    public record Hours(String start, String end) {}

    /** {@code imageUrl} is a short-lived read URL of the cover (first available gallery image, else the legacy cover), or null. */
    public record ServiceView(UUID id, String title, String summary, int priceFrom, String currency, String city,
                              Master master, List<String> included, Hours hours, int slotMinutes, boolean active, UUID categoryId,
                              String imageUrl, boolean archived, String serviceType, int visitFee, String moderationState,
                              List<Addon> addons) {
        ServiceView withAddons(List<Addon> a) {
            return new ServiceView(id, title, summary, priceFrom, currency, city, master, included, hours, slotMinutes, active,
                    categoryId, imageUrl, archived, serviceType, visitFee, moderationState, a);
        }
    }

    public record Addon(String title, @Min(0) @Max(100_000_000) int price) {}

    public record AddonsInput(@NotNull @Size(max = 10) List<@NotNull @jakarta.validation.Valid AddonInput> items) {}

    public record AddonInput(@NotBlank @Size(max = 120) String title, @NotNull @Min(0) @Max(100_000_000) Integer price) {}

    /** Real counters only: views are detail-page opens recorded by the API; nothing is estimated. */
    public record AnalyticsDay(String date, long views, long orders) {}

    public record ServiceAnalytics(UUID serviceId, int days, long views, long orders, long completed, long cancelled,
                                   long declined, long revenueTenge, List<AnalyticsDay> daily) {}

    public record ModerationDecision(@NotBlank @Pattern(regexp = "^(approve|reject)$") String decision, @Size(max = 300) String reason) {}

    public record SlotView(String start, boolean available) {}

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

    public record CreateOffer(
            @NotBlank @Pattern(regexp = "^[a-z][a-z-]{1,39}$") String city,
            @NotBlank @Size(max = 120) String title,
            @NotBlank @Size(max = 500) String summary,
            @NotNull @Min(0) @Max(100_000_000) Integer priceFrom,
            @NotBlank @Size(max = 120) String masterName,
            @Pattern(regexp = "^https://\\S{1,492}$") String masterPhotoUrl,
            @DecimalMin("0.0") @DecimalMax("5.0") BigDecimal rating,
            @Min(0) Integer reviews,
            @Size(max = 12) List<@NotBlank @Size(max = 120) @Pattern(regexp = "^[^\\r\\n]+$") String> included,
            LocalTime workStart,
            LocalTime workEnd,
            @Min(15) @Max(480) Integer slotMinutes,
            UUID categoryId,
            @Pattern(regexp = "^(home|office|both)$") String serviceType,
            @Min(0) @Max(100_000_000) Integer visitFee) {}

    /** Editable fields of an existing offer. The city, rating and review count are never edited by the partner. */
    public record UpdateOffer(
            @NotBlank @Size(max = 120) String title,
            @NotBlank @Size(max = 500) String summary,
            @NotNull @Min(0) @Max(100_000_000) Integer priceFrom,
            @NotBlank @Size(max = 120) String masterName,
            @Size(max = 12) List<@NotBlank @Size(max = 120) @Pattern(regexp = "^[^\\r\\n]+$") String> included,
            LocalTime workStart,
            LocalTime workEnd,
            @Min(15) @Max(480) Integer slotMinutes,
            UUID categoryId,
            @Pattern(regexp = "^(home|office|both)$") String serviceType,
            @Min(0) @Max(100_000_000) Integer visitFee) {}

    public record CategoryView(UUID id, String titleRu, String titleKk, String titleEn, int sortOrder, boolean active) {}

    public record CategoryInput(@NotBlank @Size(max = 60) String titleRu, @NotBlank @Size(max = 60) String titleKk,
                                @NotBlank @Size(max = 60) String titleEn, @Min(0) @Max(10000) Integer sortOrder, Boolean active) {}

    /** Control's catalog row: an offer with its partner. */
    public record ControlServiceView(UUID id, String title, String partnerName, String city, int priceFrom, boolean active, UUID categoryId, boolean featured, String createdAt) {}

    /** Control's client row: a customer who placed orders. The phone number stays in Identity; no order content is shown. */
    public record PerformanceMonth(String month, long completed, long reviews, BigDecimal rating) {}
    public record PerformanceReport(long orders, long completed, long reviews, BigDecimal rating,
                                    long orders30, long completed30, long cancelled30, long punctual, long quality, long tidy,
                                    List<Long> stars, List<PerformanceMonth> months) {}
    public record DashboardBucket(int daysAgo, int hour, String status, long orders) {}
    public record DashboardSummary(String asOf, long needsAttention, long clients, long partners, List<DashboardBucket> buckets) {}
    public record ControlClientPage(long total, long active, long recent, long matched, List<ControlClientView> items) {}
    public record ControlClientView(String subject, String displayName, int orders, String lastOrderAt, String firstOrderAt) {}

    public record CreatePartner(@NotBlank @Size(max = 120) String name, @NotBlank @Size(max = 128) String memberSubject) {}

    public record PartnerView(UUID id, String name) {}

    /** Control's companies list row: tenant profile plus activity counters (no personal data). */
    public record ControlPartnerView(UUID id, String name, String tradeName, String city, String phone,
                                     String createdAt, long services, long orders, long specialists) {}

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
    public record PartnerEventView(String action, String fromStatus, String toStatus, String actorRole, String at) {}

    /** A dispute on one of the partner's bookings, newest first (no consumer identity). */
    public record PartnerDisputeView(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String slot, String reason,
                                     String description, String status, String resolution, String createdAt, String resolvedAt) {}

    /**
     * The caller's company profile as the Business app shows it. Editable fields come from the partner row
     * (backfilled from the ACTIVE application at V26); legal identity fields stay read-only from the approved
     * application. {@code city}/{@code sector} are slugs, resolved to labels by the client via setup options.
     */
    public record PartnerProfileView(String tradeName, String legalName, String city, String sector,
                                     String description, String address, String phone, String whatsapp, String status) {}

    /** Editable company profile fields; the same constraints as the onboarding profile step. Legal data never travels here. */
    public record PartnerProfileInput(@jakarta.validation.constraints.NotBlank @jakarta.validation.constraints.Size(max = 120) String tradeName,
                                      @jakarta.validation.constraints.NotBlank @jakarta.validation.constraints.Size(max = 300) String description,
                                      @jakarta.validation.constraints.NotBlank @jakarta.validation.constraints.Size(max = 40) String city,
                                      @jakarta.validation.constraints.NotBlank @jakarta.validation.constraints.Size(max = 240) String address,
                                      @jakarta.validation.constraints.NotBlank @jakarta.validation.constraints.Pattern(regexp = "\\+[1-9][0-9]{7,14}") String phone,
                                      @jakarta.validation.constraints.Pattern(regexp = "\\+[1-9][0-9]{7,14}") String whatsapp) {}

    /**
     * Partner-visible aggregates of one own specialist, computed from stored rows only: completed and live jobs,
     * Control-published reviews on those completed jobs and their rounded average (null without any published review).
     */
    public record TeamEmployee(UUID id, long completed, BigDecimal rating, long published) {}
    public record TeamStatsView(int activeEmployees, long completedOrders, long revenueTenge, BigDecimal ratingAvg,
                                List<Long> dailyCompleted, List<TeamEmployee> employees, int busy, int free, int inactive) {}

    public record SpecialistStatsView(UUID specialistId, long completedOrders, long activeOrders,
                                      long publishedReviews, java.math.BigDecimal ratingAvg) {}

    /**
     * Order counters of one own service, computed from stored bookings only. Views/conversion are
     * deliberately absent: the service records no view events, so there is nothing honest to count.
     */
    public record ServiceStatsView(UUID serviceId, long ordersTotal, long completedOrders, long activeOrders,
                                   long cancelledOrders, long declinedOrders) {}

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

    public record CreateSpecialist(@NotBlank @Size(max = 120) String name, @Size(max = 128) String memberSubject) {}

    public record LinkSpecialist(@NotBlank @Size(max = 128) String memberSubject) {}

    /**
     * Partner-visible specialist: identity/link state plus the partner-editable profile fields (all optional, may be null).
     * {@code inviteStatus} is pending/expired while an unlinked invitation is outstanding (B13), null otherwise.
     * {@code restricted} is the platform-level temporary restriction (ref 8, ADR-011), set only by Control.
     */
    /** Control's global specialists list row: identity, tenant, verification/link state (no Keycloak subject). */
    public record ControlSpecialistView(UUID id, String name, UUID partnerId, String partnerName,
                                        boolean linked, boolean active, boolean verified, boolean restricted,
                                        String createdAt, String phone,
                                        String specialtyRu, String specialtyKk, String specialtyEn,
                                        boolean available) {}

    public record SpecialistView(UUID id, String name, boolean linked, boolean active, boolean available,
                                 String phone, String specialtyRu, String specialtyKk, String specialtyEn, Integer experienceYears,
                                 String inviteStatus, boolean verified, boolean restricted) {}

    /** B13 invite input: the partner invites a master by phone; specialty/experience stay optional. */
    public record InviteSpecialist(@NotBlank @Size(max = 120) String name,
                                   @NotBlank @Pattern(regexp = "\\+[1-9][0-9]{7,14}") String phone,
                                   @Size(max = 80) String specialtyRu, @Size(max = 80) String specialtyKk,
                                   @Size(max = 80) String specialtyEn,
                                   @Min(0) @Max(60) Integer experienceYears) {}

    /** The partner adds a specialist by name; linking a login account stays with Control. Profile fields are optional. */
    public record PartnerCreateSpecialist(@NotBlank @Size(max = 120) String name,
                                          @Pattern(regexp = "\\+[1-9][0-9]{7,14}") String phone,
                                          @Size(max = 80) String specialtyRu, @Size(max = 80) String specialtyKk,
                                          @Size(max = 80) String specialtyEn,
                                          @Min(0) @Max(60) Integer experienceYears) {}

    /** Editable fields of a specialist. A null optional field leaves the stored value unchanged. */
    public record UpdateSpecialist(@NotBlank @Size(max = 120) String name, @NotNull Boolean active, @NotNull Boolean available,
                                   @Pattern(regexp = "\\+[1-9][0-9]{7,14}") String phone,
                                   @Size(max = 80) String specialtyRu, @Size(max = 80) String specialtyKk,
                                   @Size(max = 80) String specialtyEn,
                                   @Min(0) @Max(60) Integer experienceYears) {}

    /** One working day; times are HH:mm in Asia/Almaty. */
    public record ScheduleDay(@NotNull @Min(1) @Max(7) Integer weekday,
                              @NotBlank @Pattern(regexp = "([01]\\d|2[0-3]):[0-5]\\d") String start,
                              @NotBlank @Pattern(regexp = "([01]\\d|2[0-3]):[0-5]\\d") String end) {}

    /** An empty list means no schedule: every day within each offer's own hours. */
    public record Schedule(@NotNull @Size(max = 7) List<@jakarta.validation.Valid ScheduleDay> days) {}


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

    /**
     * The calling specialist's own profile: the company is named by the server (never chosen by the client),
     * {@code ratingAvg} is the mean of Control-published reviews on the specialist's completed jobs (null without any).
     */
    public record ProMeView(UUID id, String name, String partnerName, boolean active, boolean available,
                            BigDecimal ratingAvg, int publishedReviews, int totalReviews, int completedJobs,
                            String specialtyRu, String specialtyKk, String specialtyEn, boolean verified,
                            Integer experienceYears) {}

    /** The specialist toggles only their own availability for new assignments. */
    public record AvailabilityInput(@NotNull Boolean available) {}

    /** A customer's review of one of the calling specialist's completed jobs. */
    public record ProReviewView(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String slot, int rating,
                                String comment, Boolean punctual, Boolean quality, Boolean tidy, boolean published, String createdAt) {}

    /** A dispute on one of the calling specialist's jobs (no consumer identity). */
    public record ProDisputeView(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String slot, String reason,
                                 String description, String status, String resolution, String createdAt, String resolvedAt) {}

    /** Consumer-visible timeline entry: no actor identity. */
    /** Control's order list: every tenant, no customer identity. Coordinates are the customer map point, when present. */
    public record ControlOrderPage(List<ControlOrderView> items, boolean more) {}

    public record ControlOrderView(UUID id, String status, String serviceTitle, String partnerName, String specialistName,
                                   String slot, String street, String apartment, String createdAt,
                                   Double latitude, Double longitude, String orderNumber, String priceType,
                                   Integer priceFrom, String currency, Integer slotMinutes, UUID specialistId,
                                   UUID paymentIntentId, String city, UUID categoryId) {}

    public record TimelineEntry(String action, String status, String at) {}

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
                               String createdAt, String decidedAt, List<EstimateLineView> lines) {}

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
