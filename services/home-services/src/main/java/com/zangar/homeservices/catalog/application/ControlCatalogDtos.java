package com.zangar.homeservices.catalog.application;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

/** Control service editor contract (slots 054, 055, 060). */
public final class ControlCatalogDtos {
    private ControlCatalogDtos() {}

    public record AttributeView(String code, String value, int sortOrder) {}

    public record AttributeInput(@NotBlank @Pattern(regexp = "[a-z][a-z0-9_]{1,39}") String code,
                          @NotBlank @Size(max = 200) String value) {}

    public record AttributesInput(@NotNull @Size(max = 30) List<@Valid @NotNull AttributeInput> items) {}

    /**
     * {@code id} (create only) is a client-generated key: repeating the same create returns the existing service. A service
     * cannot move between partners, so {@code partnerId} must be omitted or equal on update.
     */
    public record ServiceInput(UUID id, UUID partnerId,
                        @NotBlank @Pattern(regexp = "[a-z][a-z-]{1,39}") String city,
                        @NotBlank @Size(max = 120) String title,
                        @NotBlank @Size(max = 500) String summary,
                        @Size(max = 120) String titleKk, @Size(max = 120) String titleEn,
                        @Size(max = 500) String summaryKk, @Size(max = 500) String summaryEn,
                        @NotNull UUID categoryId,
                        @NotNull @Min(0) @Max(100_000_000) Integer priceFrom,
                        @Pattern(regexp = "fixed|from|negotiable|after_diagnostics") String priceType,
                        @NotNull @Min(15) @Max(480) Integer durationMinutes,
                        Boolean active, Boolean featured, Boolean onlinePayment, Boolean requiresVisit,
                        @Min(1) @Max(120) Integer warrantyMonths) {}

    public record ServiceDetail(UUID id, UUID partnerId, String partnerName, String city, String title, String summary,
                         String titleKk, String titleEn, String summaryKk, String summaryEn, UUID categoryId,
                         int priceFrom, String currency, String priceType, int durationMinutes, boolean active,
                         boolean featured, boolean onlinePayment, boolean requiresVisit, Integer warrantyMonths,
                         long imageCount, long specialistCount, OffsetDateTime createdAt, List<AttributeView> attributes) {}
}
