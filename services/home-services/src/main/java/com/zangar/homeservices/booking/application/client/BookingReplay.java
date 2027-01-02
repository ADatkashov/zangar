package com.zangar.homeservices.booking.application.client;

import com.zangar.homeservices.booking.application.Dtos.BookingView;
import com.zangar.homeservices.booking.application.Dtos.CreateBooking;
import com.zangar.homeservices.shared.Texts;
import com.zangar.homeservices.booking.infrastructure.CheckoutRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.springframework.http.HttpStatus;

/** Compare the original request before returning a booking for a previously used key. */
final class BookingReplay {
    private BookingReplay() {}

    /** {@code moved}: the order was rescheduled since, so its time no longer has to equal the original request's. */
    static void requireMatch(BookingView v, CreateBooking req, CheckoutRepository checkout, boolean moved) {
        boolean same = v.serviceId().equals(req.serviceId())
                && (moved || OffsetDateTime.parse(v.slot()).toInstant().equals(req.slot().toInstant()))
                && v.street().equals(req.street().strip()) && v.apartment().equals(req.apartment().strip())
                && v.urgent() == Boolean.TRUE.equals(req.urgent()) && v.materialsNeeded() == Boolean.TRUE.equals(req.materialsNeeded())
                && java.util.Objects.equals(v.note(), Texts.blankToNull(req.note()))
                && java.util.Objects.equals(v.latitude(), req.latitude()) && java.util.Objects.equals(v.longitude(), req.longitude())
                && java.util.Objects.equals(v.entrance(), Texts.blankToNull(req.entrance()))
                && java.util.Objects.equals(v.floor(), Texts.blankToNull(req.floor()))
                && java.util.Objects.equals(v.addressComment(), Texts.blankToNull(req.addressComment()))
                && v.photoCount() == (req.photoIds() == null ? 0 : req.photoIds().size())
                && checkout.problemPhotosOf(v.id()).stream().map(CheckoutRepository.ProblemPhoto::id).collect(java.util.stream.Collectors.toSet())
                        .equals(req.photoIds() == null ? java.util.Set.<UUID>of() : new java.util.HashSet<>(req.photoIds()));
        if (!same) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "idempotency_key_reused", "The Idempotency-Key was used for a different request");
        }
    }
}
