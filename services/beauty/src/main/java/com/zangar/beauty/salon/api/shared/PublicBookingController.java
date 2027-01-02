package com.zangar.beauty.salon.api.shared;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.appointment.domain.SlotView;
import com.zangar.beauty.salon.application.SalonBookingQueryService;
import com.zangar.beauty.salon.domain.BookableMaster;
import com.zangar.beauty.salon.domain.NextSlot;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Guests see free time before they sign in. */
@RestController
@Routed(Routed.By.SALON)
public class PublicBookingController {
    private final SalonBookingQueryService booking;

    public PublicBookingController(SalonBookingQueryService booking) {
        this.booking = booking;
    }

    @GetMapping("/api/v1/public/salons/{id}/slots")
    @PreAuthorize("permitAll()")
    List<SlotView> slots(
            @PathVariable UUID id,
            @RequestParam List<UUID> serviceIds,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date,
            @RequestParam(required = false) UUID specialistId) {
        return booking.slots(id, serviceIds, specialistId, date);
    }

    @GetMapping("/api/v1/public/salons/{id}/next-slot")
    @PreAuthorize("permitAll()")
    NextSlot nextSlot(@PathVariable UUID id, @RequestParam List<UUID> serviceIds,
                      @RequestParam(required = false) UUID specialistId) {
        return booking.nextSlot(id, serviceIds, specialistId);
    }

    @GetMapping("/api/v1/public/salons/{id}/specialists")
    @PreAuthorize("permitAll()")
    List<BookableMaster> specialists(@PathVariable UUID id, @RequestParam List<UUID> serviceIds) {
        return booking.masters(id, serviceIds);
    }
}
