package com.zangar.homeservices.orders.api.client;

import com.zangar.homeservices.orders.application.OrderDtos.*;
import com.zangar.homeservices.orders.application.client.ClientOrderService;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The customer's order list, history, documents and completion. Identity comes only from the token; every call is scoped to it. */
@RestController
@RequestMapping("/api/v1")
class ClientOrderController {
    private final ClientOrderService orders;

    ClientOrderController(ClientOrderService orders) {
        this.orders = orders;
    }

    @GetMapping("/me/orders")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    OrderPage orders(@AuthenticationPrincipal Jwt jwt, @RequestParam(defaultValue = "active") String tab, @RequestParam(required = false) String q,
                     @RequestParam(defaultValue = "20") int limit, @RequestParam(required = false) String cursor,
                     @RequestParam(defaultValue = "ru") String lang) {
        return orders.list(jwt.getSubject(), tab, q, limit, cursor, lang);
    }

    @GetMapping("/me/orders/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    OrderDetail order(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @RequestParam(defaultValue = "ru") String lang) {
        return orders.detail(jwt.getSubject(), id, lang);
    }

    @GetMapping("/me/orders/{id}/documents")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<OrderDocument> documents(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return orders.documents(jwt.getSubject(), id); }

    @GetMapping("/me/orders/{id}/documents/estimate")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    EstimateDocument estimate(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @RequestParam(defaultValue = "ru") String lang) {
        return orders.estimate(jwt.getSubject(), id, lang);
    }

    @PostMapping("/booking-requests/{id}/confirm-completion")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    CompletionView confirmCompletion(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return orders.confirmCompletion(jwt.getSubject(), id); }

    @GetMapping("/booking-requests/{id}/completion")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    CompletionView consumerCompletion(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return orders.completion(jwt.getSubject(), id); }
}
