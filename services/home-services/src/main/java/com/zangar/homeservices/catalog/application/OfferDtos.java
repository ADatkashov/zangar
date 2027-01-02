package com.zangar.homeservices.catalog.application;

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
import java.util.List;
import java.util.UUID;

/** Partner offer inputs and the offer lifecycle views (add-ons, analytics, moderation). */
public final class OfferDtos {
    private OfferDtos() {}

    public record Addon(String title, @Min(0) @Max(100_000_000) int price) {}

    public record AddonsInput(@NotNull @Size(max = 10) List<@NotNull @jakarta.validation.Valid AddonInput> items) {}

    public record AddonInput(@NotBlank @Size(max = 120) String title, @NotNull @Min(0) @Max(100_000_000) Integer price) {}

    /** Real counters only: views are detail-page opens recorded by the API; nothing is estimated. */
    public record AnalyticsDay(String date, long views, long orders) {}

    public record ServiceAnalytics(UUID serviceId, int days, long views, long orders, long completed, long cancelled,
                                   long declined, Long revenueTenge, List<AnalyticsDay> daily) {
        /** For a role without FINANCE_READ: the counters without the money. */
        public ServiceAnalytics withoutRevenue() {
            return new ServiceAnalytics(serviceId, days, views, orders, completed, cancelled, declined, null, daily);
        }
    }

    public record ModerationDecision(@NotBlank @Pattern(regexp = "^(approve|reject)$") String decision, @Size(max = 300) String reason) {}

    public record CreateOffer(
            @NotBlank @Pattern(regexp = "^[a-z][a-z-]{1,39}$") String city,
            @NotBlank @Size(max = 120) String title,
            @NotBlank @Size(max = 500) String summary,
            @NotNull @Min(0) @Max(100_000_000) Integer priceFrom,
            // Optional: a new service without a named master shows the company's name.
            @Size(max = 120) String masterName,
            @Pattern(regexp = "^https://\\S{1,492}$") String masterPhotoUrl,
            // Accepted for older apps and ignored: ratings come only from published reviews of completed orders.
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
}
