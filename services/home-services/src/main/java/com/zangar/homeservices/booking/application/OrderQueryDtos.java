package com.zangar.homeservices.booking.application;

import java.util.List;
import java.util.UUID;

public final class OrderQueryDtos {
    private OrderQueryDtos() {}

    /** Consumer-visible timeline entry: no actor identity. */
    /** Control's order list: every tenant, no customer identity. Coordinates are the customer map point, when present. */
    public record ControlOrderPage(List<ControlOrderView> items, boolean more) {}

    public record ControlOrderView(UUID id, String status, String serviceTitle, String partnerName, String specialistName,
                                   String slot, String street, String apartment, String createdAt,
                                   Double latitude, Double longitude, String orderNumber, String priceType,
                                   Integer priceFrom, String currency, Integer slotMinutes, UUID specialistId,
                                   UUID paymentIntentId, String city, UUID categoryId) {}

    public record TimelineEntry(String action, String status, String at) {}
}
