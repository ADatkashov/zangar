package com.zangar.homeservices.catalog.application;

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

public final class CatalogDtos {
    private CatalogDtos() {}


    public record Master(String name, String photoUrl, BigDecimal rating, int reviews) {}

    public record Hours(String start, String end) {}

    /** {@code imageUrl} is a short-lived read URL of the cover (first available gallery image, else the legacy cover), or null. */
    public record ServiceView(UUID id, String title, String summary, int priceFrom, String currency, String city,
                              Master master, List<String> included, Hours hours, int slotMinutes, boolean active, UUID categoryId,
                              String imageUrl, boolean archived, String serviceType, int visitFee, String moderationState,
                              List<Addon> addons) {
        public ServiceView withAddons(List<Addon> a) {
            return new ServiceView(id, title, summary, priceFrom, currency, city, master, included, hours, slotMinutes, active,
                    categoryId, imageUrl, archived, serviceType, visitFee, moderationState, a);
        }
    }

    public record SlotView(String start, boolean available) {}

    public record CategoryView(UUID id, String titleRu, String titleKk, String titleEn, int sortOrder, boolean active) {}

    public record CategoryInput(@NotBlank @Size(max = 60) String titleRu, @NotBlank @Size(max = 60) String titleKk,
                                @NotBlank @Size(max = 60) String titleEn, @Min(0) @Max(10000) Integer sortOrder, Boolean active) {}

    /** Control's catalog row: an offer with its partner. */
    public record ControlServiceView(UUID id, String title, String partnerName, String city, int priceFrom, boolean active, UUID categoryId, boolean featured, String createdAt) {}
}
