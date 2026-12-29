package com.zangar.beauty.appointment.api.shared;

import com.zangar.beauty.shared.Routed;
import org.springframework.security.core.Authentication;
import static com.zangar.beauty.security.PlatformRoles.ANY_ROLE;

import com.zangar.beauty.appointment.application.SlotsService;
import com.zangar.beauty.appointment.domain.SlotSelection;
import com.zangar.beauty.appointment.domain.SlotView;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class SlotController {
    private final SlotsService slots;

    public SlotController(SlotsService slots) {
        this.slots = slots;
    }

    @GetMapping("/api/v1/catalog/services/{id}/slots")
    @Routed(Routed.By.SERVICE)
    @PreAuthorize(ANY_ROLE)
    List<SlotView> slots(
            @PathVariable UUID id,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date,
            @RequestParam(required = false) UUID specialistId,
            @RequestParam(required = false) List<UUID> serviceIds,
            Authentication caller) {
        boolean salonSide = caller.getAuthorities().stream().anyMatch(a -> "ROLE_business".equals(a.getAuthority()));
        return slots.slots(SlotSelection.of(id, serviceIds), specialistId, date, !salonSide);
    }
}
