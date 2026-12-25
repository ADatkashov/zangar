package com.zangar.homeservices.orders.application;

import com.zangar.homeservices.booking.application.Dtos;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

/** Wire types of the Client order management screens (list, history, documents, review). api/openapi.yaml is the contract. */
public final class OrderDtos {
    private OrderDtos() {}

    /** The master as the customer may see them: the surname is abbreviated, no phone, no account identifier. */
    public record OrderMaster(String name, String photoUrl, String specialty, boolean verified, BigDecimal rating, long reviewCount) {}

    /**
     * One step of the progress line. {@code code} is one of accepted, master_waiting, master_assigned, master_en_route,
     * master_arrived, work, finish; {@code state} is done, current or upcoming. A step is done only when its event exists.
     */
    public record Stage(String code, String state) {}

    /** Review summary shown on a card. */
    public record ReviewBrief(int rating, boolean published) {}

    /**
     * An order as the list shows it. {@code tab} is the list it belongs to (active, completed, cancelled). {@code finalPrice} is whole
     * tenge: the approved estimates, or the fixed price of the service; null while there is no actual cost. {@code cancelReason} is the
     * customer's own reason, never anybody else's.
     */
    public record OrderCard(UUID id, String orderNumber, String status, String tab, UUID serviceId, String serviceTitle, String category,
                            String imageUrl, String slot, String slotEnd, String street, String apartment, String priceType,
                            Integer priceFrom, String currency, Integer finalPrice, String createdAt, String completedAt,
                            String cancelledAt, String cancelReason, String masterName, ReviewBrief review, List<Stage> stages,
                            String decisionDeadline, boolean autoDeclined) {}

    public record OrderCounts(int active, int completed, int cancelled) {}

    public record OrderPage(List<OrderCard> items, int total, OrderCounts counts, String nextCursor) {}

    /** A real event of the order. {@code detail} is set only where it is safe and useful (new slot, own cancel reason, master name). */
    public record OrderEvent(String code, String status, String at, String role, String detail) {}

    /** What the customer may do now, decided by the server from the order's status. The same rules guard the endpoints. */
    public record OrderActions(boolean cancel, boolean reschedule, boolean contact, boolean confirmCompletion, boolean dispute,
                               boolean review, boolean estimatePending) {}

    public record DisputeBrief(UUID id, String reason, String status, String createdAt) {}

    public record OrderDetail(OrderCard card, int version, String note, boolean urgent, boolean materialsNeeded, String entrance,
                              String floor, String addressComment, int problemPhotoCount, OrderMaster master,
                              List<OrderEvent> events, OrderActions actions, Dtos.ReviewView review, String completionConfirmedAt,
                              DisputeBrief dispute, List<OrderPhotoRef> photos) {}

    /** An uploaded photo of the master's work on this order (before, after or evidence); the bytes are read through a short-lived URL. */
    public record OrderPhotoRef(UUID id, String kind, String createdAt) {}

    /** type: estimate | completion_act. state: available | not_issued (no document exists yet; none is invented). */
    public record OrderDocument(String type, String state, String updatedAt, Integer total) {}

    public record EstimateLine(UUID id, String kind, String title, int amountTenge, String note, String status, String createdAt) {}

    /** The estimate of an order as a document: every line the master proposed with the customer's decision. */
    public record EstimateDocument(UUID orderId, String orderNumber, String serviceTitle, String masterName, String issuedAt,
                                   List<EstimateLine> lines, int approvedTotal, String currency) {}

    /**
     * Cancellation input. {@code category} is the structured reason partners and specialists may see (B5);
     * the free-text {@code reason} stays visible only to this customer and Control.
     */
    public record CancelOrder(@Size(max = 300) String reason,
                              @Pattern(regexp = "^changed_plans|wrong_time_or_address|price|specialist_request|no_longer_needed|other$") String category) {}

    // ---- reviews ------------------------------------------------------------------------------------------------

    public record ReviewCriteria(boolean punctual, boolean quality, boolean tidy) {}

    public record ReviewPhotoView(UUID id, String contentType, int sizeBytes, String status, String createdAt) {}

    public record ReviewPhotoUpload(ReviewPhotoView photo, String uploadUrl, String expiresAt) {}

    public record RequestReviewPhoto(@NotBlank @Pattern(regexp = "image/jpeg|image/png|image/webp") String contentType,
                                     @NotNull @Min(1) @Max(10485760) Integer sizeBytes) {}
}
