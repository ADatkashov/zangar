package com.zangar.homeservices.clients.application;

import java.util.List;
import java.util.Map;

/**
 * Control's client directory views (ADR-017). Built from service-owned data only. Deliberately absent: phone, e-mail,
 * saved address book, payment methods, order notes, coordinates, device data (Identity or consumer-scope data).
 */
public final class ClientDtos {
    private ClientDtos() {}

    public record Block(String reason, String blockedAt, String blockedBy) {}

    public record OrderStats(long total, Map<String, Long> byStatus, String firstOrderAt, String lastOrderAt) {}

    public record ReviewStats(long total, long published, Double averageRating) {}

    public record DisputeStats(long total, long open) {}

    public record ClientOverview(String subject, String displayName, OrderStats orders, ReviewStats reviews, DisputeStats disputes, Block block) {}

    public record ClientOrder(String id, String orderNumber, String status, String serviceTitle, String partnerName, String slotStart,
                              String createdAt, String priceType, Integer priceFrom, String currency) {}

    public record ClientOrderPage(long total, List<ClientOrder> items) {}

    /** Delivery addresses the client used in orders (already visible to Control in order history), not the saved address book. */
    public record ClientAddress(String street, String apartment, String entrance, String floor, long orders, String lastUsedAt) {}

    public record ClientAddressPage(long total, List<ClientAddress> items) {}

    public record ClientReview(String id, String orderNumber, int rating, String comment, boolean published, String createdAt) {}

    public record ClientDispute(String id, String orderNumber, String reason, String status, String createdAt, String resolvedAt) {}

    /** kind selects which list is filled; the other is empty. total counts the selected kind. */
    public record ClientFeedbackPage(String kind, long total, List<ClientReview> reviews, List<ClientDispute> disputes) {}

    public record BlockRequest(@jakarta.validation.constraints.NotBlank @jakarta.validation.constraints.Size(max = 500) String reason) {}

    public record UnblockRequest(@jakarta.validation.constraints.Size(max = 500) String reason) {}

    public record BlockedClient(String subject, String displayName, String reason, String blockedAt, String blockedBy) {}

    public record BlockedPage(long total, List<BlockedClient> items) {}
}
