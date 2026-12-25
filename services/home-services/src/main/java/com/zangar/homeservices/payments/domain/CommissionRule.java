package com.zangar.homeservices.payments.domain;

import com.zangar.homeservices.web.ApiException;
import jakarta.validation.constraints.*;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;

/** Commission rules (ADR 013): an append-only list of scoped revisions; the narrowest active one binds a price. */
public final class CommissionRule {
    private CommissionRule() {}

    public record Input(@NotNull UUID requestId,
                 @NotNull @Pattern(regexp="global|home-services|city|category|partner|promo|grace") String tier,
                 UUID partnerId, UUID categoryId, @Pattern(regexp="[a-z][a-z-]{1,39}") String city,
                 @NotNull OffsetDateTime startsAt, OffsetDateTime endsAt, @NotNull Boolean enabled,
                 @NotNull @Min(0) @Max(10000) Integer bps, @NotBlank @Size(max=500) String reason) {
        public Input {
            startsAt = normalize(startsAt);
            endsAt = normalize(endsAt);
        }

        private static OffsetDateTime normalize(OffsetDateTime date) {
            return date == null ? null : date.withOffsetSameInstant(java.time.ZoneOffset.UTC)
                    .truncatedTo(java.time.temporal.ChronoUnit.MICROS);
        }

        /** Rejects a scope or interval that does not fit the tier. */
        public void requireValidScope() {
            boolean temporary = List.of("promo","grace").contains(tier);
            if ((endsAt != null && !endsAt.isAfter(startsAt))
                    || (temporary && endsAt == null)
                    || ("grace".equals(tier) && bps != 0)
                    || (!temporary && (("partner".equals(tier) != (partnerId != null))
                        || ("category".equals(tier) != (categoryId != null))
                        || ("city".equals(tier) != (city != null))))) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid commission scope or interval");
            }
        }
    }

    public record Revision(long revision, UUID requestId, String tier, UUID partnerId, UUID categoryId,
                    String city, OffsetDateTime startsAt, OffsetDateTime endsAt, boolean enabled,
                    int bps, Integer previousBps, String reason, String actor, OffsetDateTime recordedAt) {}

    /** The rate bound to one order; {@code revision} is null when the configured default applies. */
    public record Rate(Long revision, int bps) {}

    /** The rate an offer would get now. */
    public record Terms(UUID offerId, String title, String city, int bps, String tier, OffsetDateTime endsAt) {}
}
