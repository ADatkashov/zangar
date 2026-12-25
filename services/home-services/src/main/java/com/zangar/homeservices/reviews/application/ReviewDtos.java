package com.zangar.homeservices.reviews.application;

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

public final class ReviewDtos {
    private ReviewDtos() {}

    /** A customer's review of one of the calling specialist's completed jobs. */
    public record ProReviewView(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String slot, int rating,
                                String comment, Boolean punctual, Boolean quality, Boolean tidy, boolean published, String createdAt) {}
}
