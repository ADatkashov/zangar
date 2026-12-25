package com.zangar.homeservices.orders.application;

import com.zangar.homeservices.catalog.application.OfferDtos.Addon;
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
