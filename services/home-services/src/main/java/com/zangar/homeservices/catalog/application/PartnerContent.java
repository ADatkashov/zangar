package com.zangar.homeservices.catalog.application;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;

/** What a partner maintains on a service and its specialists. */
public final class PartnerContent {
    private PartnerContent() {}

    /** One gallery row as the owning partner sees it, including hidden rows (available=false) so they can be told apart. */
    public record GalleryView(UUID id, String url, String revision, int order, boolean available) {}

    public record WorkItem(@NotBlank @Size(max = 160) String titleRu, @Size(max = 160) String titleKk, @Size(max = 160) String titleEn) {}

    public record Content(@Size(max = 120) String titleKk, @Size(max = 120) String titleEn,
                   @Size(max = 500) String summaryKk, @Size(max = 500) String summaryEn,
                   @NotNull @Pattern(regexp = "fixed|from|negotiable|after_diagnostics") String priceType,
                   @Min(1) @Max(120) Integer warrantyMonths,
                   @NotNull @Size(max = 30) List<@NotNull @Valid WorkItem> works) {}

    public record Profile(@NotBlank @Size(max = 80) String specialtyRu, @Size(max = 80) String specialtyKk, @Size(max = 80) String specialtyEn,
                   @NotNull @Min(0) @Max(60) Integer experienceYears) {}
}
