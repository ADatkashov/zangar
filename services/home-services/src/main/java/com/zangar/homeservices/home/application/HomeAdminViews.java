package com.zangar.homeservices.home.application;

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

/** Home management as Control reads and writes it. */
public final class HomeAdminViews {
    private HomeAdminViews() {}

    private static final String CITY = "^[a-z][a-z-]{1,39}$";

    public record SectionSetting(@NotBlank String key, @NotNull Boolean enabled, @NotNull @Min(1) @Max(20) Integer limit,
                                 OffsetDateTime startsAt, OffsetDateTime endsAt) {}

    public record LayoutInput(@NotNull @Size(min = 1, max = 20) List<@Valid @NotNull SectionSetting> sections) {}

    public record SectionView(String key, boolean enabled, int limit, String startsAt, String endsAt) {}

    public record LayoutView(String city, boolean overridden, List<SectionView> sections) {}

    public record ServiceRef(UUID id, String title, String city, boolean active) {}

    public record CollectionView(UUID id, String section, String city, String titleRu, String titleKk, String titleEn, boolean active,
                                 String startsAt, String endsAt, int sortOrder, List<ServiceRef> services) {}

    public record CollectionInput(@NotBlank @Pattern(regexp = "seasonal|recommended") String section, @Pattern(regexp = CITY) String city,
                                  @Size(max = 60) String titleRu, @Size(max = 60) String titleKk, @Size(max = 60) String titleEn,
                                  Boolean active, OffsetDateTime startsAt, OffsetDateTime endsAt, Integer sortOrder,
                                  @NotNull @Size(max = 50) List<@NotNull UUID> serviceIds) {}

    public record OfferView(UUID id, UUID serviceId, String serviceTitle, String city, int percent, String subtitleRu, String subtitleKk,
                            String subtitleEn, boolean active, String startsAt, String endsAt, int sortOrder, String partnerAgreement,
                            int basePrice, int discountedPrice, String currency, String priceType, boolean live) {}

    public record OfferInput(@NotNull UUID serviceId, @NotNull @Min(1) @Max(90) Integer percent, @Size(max = 120) String subtitleRu,
                             @Size(max = 120) String subtitleKk, @Size(max = 120) String subtitleEn, Boolean active,
                             @NotNull OffsetDateTime startsAt, @NotNull OffsetDateTime endsAt, Integer sortOrder,
                             @NotBlank @Size(max = 300) String partnerAgreement) {}
}
