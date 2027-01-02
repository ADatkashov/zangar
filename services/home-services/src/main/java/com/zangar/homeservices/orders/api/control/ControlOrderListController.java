package com.zangar.homeservices.orders.api.control;

import com.zangar.homeservices.orders.application.ControlOrderDtos.OrderDetails;
import com.zangar.homeservices.orders.application.ControlOrderDtos.OrderPage;
import com.zangar.homeservices.orders.application.control.ControlOrderListService;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Control orders list with server-side paging (036-038) and the details of one order (039). */
@RestController
@RequestMapping("/api/v1/control")
class ControlOrderListController {
    private final ControlOrderListService service;

    ControlOrderListController(ControlOrderListService service) {
        this.service = service;
    }

    @GetMapping("/orders")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')")
    OrderPage orders(@RequestParam(required = false) String status, @RequestParam(required = false) String city,
                     @RequestParam(required = false) UUID offerId, @RequestParam(required = false) UUID specialistId,
                     @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) OffsetDateTime from,
                     @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) OffsetDateTime to,
                     @RequestParam(required = false) Boolean problem, @RequestParam(defaultValue = "") String q,
                     @RequestParam(defaultValue = "1") int page, @RequestParam(defaultValue = "20") int size,
                     @RequestParam(required = false) String group) {
        return service.list(status, city, offerId, specialistId, from, to, problem, q, page, size, group);
    }

    @GetMapping("/orders/{id}/details")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')")
    OrderDetails details(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return service.details(actor, id);
    }
}
