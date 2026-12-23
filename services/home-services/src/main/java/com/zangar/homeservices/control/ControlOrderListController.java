package com.zangar.homeservices.control;

import com.zangar.homeservices.control.ControlOrderDtos.OrderPage;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Control orders list with server-side paging (036-038). */
@RestController
@RequestMapping("/api/v1/control")
class ControlOrderListController {
    private final ControlOrderListService service;

    ControlOrderListController(ControlOrderListService service) {
        this.service = service;
    }

    @GetMapping("/orders")
    @PreAuthorize("hasAuthority('ROLE_control')")
    OrderPage orders(@RequestParam(required = false) String status, @RequestParam(required = false) String city,
                     @RequestParam(required = false) UUID offerId, @RequestParam(required = false) UUID specialistId,
                     @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) OffsetDateTime from,
                     @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) OffsetDateTime to,
                     @RequestParam(required = false) Boolean problem, @RequestParam(defaultValue = "") String q,
                     @RequestParam(defaultValue = "1") int page, @RequestParam(defaultValue = "20") int size) {
        return service.list(status, city, offerId, specialistId, from, to, problem, q, page, size);
    }
}
