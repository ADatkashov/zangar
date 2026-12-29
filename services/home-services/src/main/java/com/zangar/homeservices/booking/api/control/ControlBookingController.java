package com.zangar.homeservices.booking.api.control;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.application.OrderQueryDtos.*;
import com.zangar.homeservices.booking.application.control.ControlBookingService;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

/** Control's order oversight. */
@RestController
@RequestMapping("/api/v1")
class ControlBookingController {
    private static final String CLIENTS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CLIENTS_READ')";
    private static final String ORDERS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    private final ControlBookingService control;

    ControlBookingController(ControlBookingService control) {
        this.control = control;
    }

    @GetMapping("/control/performance")
    @PreAuthorize(ORDERS_READ)
    PerformanceReport performance(@RequestParam(required = false) UUID specialistId,
                                  @RequestParam(required = false) UUID partnerId) {
        return control.performance(specialistId, partnerId);
    }

    @GetMapping("/control/dashboard")
    @PreAuthorize(ORDERS_READ)
    DashboardSummary dashboard() { return control.dashboard(); }

    @GetMapping("/control/clients/page")
    @PreAuthorize(CLIENTS_READ)
    ControlClientPage clientPage(@RequestParam(defaultValue = "") String q, @RequestParam(defaultValue = "all") String activity,
            @RequestParam(defaultValue = "last") String sort, @RequestParam(defaultValue = "10") int limit,
            @RequestParam(defaultValue = "0") int offset) {
        return control.clientPage(q, activity, sort, limit, offset);
    }

    @GetMapping("/control/clients")
    @PreAuthorize(CLIENTS_READ)
    List<ControlClientView> controlClients() { return control.controlClients(); }

    @GetMapping("/control/order-history")
    @PreAuthorize(ORDERS_READ)
    ControlOrderPage orderHistory(@RequestParam(required = false) UUID partnerId,
                                  @RequestParam(required = false) UUID specialistId,
                                  @RequestParam(required = false) String status,
                                  @RequestParam(defaultValue = "") String q,
                                  @RequestParam(defaultValue = "0") int offset,
                                  @RequestParam(defaultValue = "8") int limit) {
        return control.orderHistory(partnerId, specialistId, status, q, offset, limit);
    }

    @GetMapping("/control/booking-requests")
    @PreAuthorize(ORDERS_READ)
    List<ControlOrderView> controlOrders(@RequestParam(required = false) String status,
                                         @RequestParam(required = false) UUID specialistId) {
        return control.controlOrders(status, specialistId);
    }

    @GetMapping("/control/booking-requests/{id}/events")
    @PreAuthorize(ORDERS_READ)
    List<AuditEntry> audit(@PathVariable UUID id) { return control.audit(id); }
}
