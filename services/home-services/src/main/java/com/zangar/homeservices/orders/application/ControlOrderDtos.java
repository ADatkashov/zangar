package com.zangar.homeservices.orders.application;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

/** Control orders list (036-039): server-side paging, filters, client identity, the problem flag, tab counters and order details. */
public final class ControlOrderDtos {
    private ControlOrderDtos() {}

    /** problemReason is "dispute" (an open dispute) or "overdue" (a live order whose slot passed more than two hours ago). */
    public record OrderRow(UUID id, String orderNumber, String status, String serviceTitle, UUID offerId, String city, UUID categoryId,
                    String partnerName, UUID specialistId, String specialistName, String clientName, String clientSubject,
                    OffsetDateTime slot, OffsetDateTime createdAt, String street, String apartment, Double latitude, Double longitude,
                    Integer priceFrom, String currency, boolean problem, String problemReason,
                    Double specialistRating, long specialistReviews) {}

    public record OrderPage(int page, int size, long total, long problems, OrderSummary summary, List<OrderRow> items) {}

    /**
     * Tab and tile counters under the city, service, specialist, period and search filters; status, group and problem are
     * ignored so every tab keeps its number. "Today" is the Asia/Almaty calendar day.
     */
    public record OrderSummary(long all, long created, long assigned, long inWork, long completed, long cancelled, long problems,
                        long completedToday, long cancelledToday, long scheduled) {}

    /** What the list does not spread: the customer's note and the specialist's review aggregate (audited read). */
    public record OrderDetails(UUID id, String note, String clientName, String clientSubject, UUID specialistId,
                        Double specialistRating, long specialistReviews) {}

    // ---- operator actions and communication (044-046) ----

    public record Result(UUID orderId, String action, String status, String slotStart, boolean replayed) {}

    public record Item(String kind, String at, String actorRole, String action, String text) {}

    public record Feed(UUID orderId, List<Item> items, boolean truncated) {}
}
