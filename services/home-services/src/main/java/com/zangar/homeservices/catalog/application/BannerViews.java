package com.zangar.homeservices.catalog.application;

import com.zangar.homeservices.web.ApiException;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;

/** Home banners as Control edits them. */
public final class BannerViews {
    private BannerViews() {}

    public record BannerView(UUID id, String titleRu, String titleKk, String titleEn,
                      String subtitleRu, String subtitleKk, String subtitleEn,
                      String ctaRu, String ctaKk, String ctaEn,
                      String actionType, UUID actionTarget, boolean hasImage,
                      int sortOrder, boolean active, String cities, String createdAt,
                      String startsAt, String endsAt, UUID campaignId, String imageUrl) {}

    public record BannerInput(
            @NotBlank @Size(max = 120) String titleRu,
            @NotBlank @Size(max = 120) String titleKk,
            @NotBlank @Size(max = 120) String titleEn,
            @Size(max = 240) String subtitleRu,
            @Size(max = 240) String subtitleKk,
            @Size(max = 240) String subtitleEn,
            @NotBlank @Size(max = 40) String ctaRu,
            @NotBlank @Size(max = 40) String ctaKk,
            @NotBlank @Size(max = 40) String ctaEn,
            @NotBlank @Pattern(regexp = "catalog|category|service") String actionType,
            UUID actionTarget,
            Integer sortOrder,
            Boolean active,
            List<@Pattern(regexp = "^[a-z][a-z-]{1,39}$") String> cities,
            OffsetDateTime startsAt,
            OffsetDateTime endsAt,
            UUID campaignId) {
        public BannerInput {
            subtitleRu = subtitleRu == null ? "" : subtitleRu;
            subtitleKk = subtitleKk == null ? "" : subtitleKk;
            subtitleEn = subtitleEn == null ? "" : subtitleEn;
            sortOrder = sortOrder == null ? 100 : sortOrder;
            active = active == null || active;
        }

        public void validateWindow() {
            if (startsAt != null && endsAt != null && !endsAt.isAfter(startsAt)) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "The banner period is invalid");
            }
        }

        public void validateAction() {
            if ("catalog".equals(actionType) != (actionTarget == null)) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_action",
                        "Catalog banners carry no target; category/service banners require one");
            }
        }
    }
}
