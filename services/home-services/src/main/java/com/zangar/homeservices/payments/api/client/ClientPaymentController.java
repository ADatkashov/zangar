package com.zangar.homeservices.payments.api.client;

import com.zangar.homeservices.payments.application.IntentView;
import com.zangar.homeservices.payments.application.client.ClientPaymentViews.Created;
import com.zangar.homeservices.payments.application.client.ClientPayments;
import com.zangar.homeservices.payments.domain.DirectMethods;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
class ClientPaymentController {

    record IntentInput(@Pattern(regexp = DirectMethods.REGEX) String method) {}

    record ConfirmInput(UUID paymentMethodId, @Size(max = 20) String scenario) {}

    private final ClientPayments payments;

    ClientPaymentController(ClientPayments payments) {
        this.payments = payments;
    }

    @PostMapping("/me/orders/{id}/payment-intents")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<IntentView> createIntent(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                            @RequestHeader(value = "Idempotency-Key", required = false) String idempotencyKey,
                                            @Valid @RequestBody(required = false) IntentInput in) {
        Created created = payments.createIntent(jwt.getSubject(), id, idempotencyKey, in == null ? null : in.method());
        return ResponseEntity.status(created.created() ? HttpStatus.CREATED : HttpStatus.OK).body(created.view());
    }

    @GetMapping("/me/orders/{id}/payment")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    IntentView orderPayment(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return payments.orderPayment(jwt.getSubject(), id);
    }

    @PostMapping("/me/payments/{intentId}/confirm")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    IntentView confirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId, @Valid @RequestBody(required = false) ConfirmInput in) {
        return payments.confirm(jwt.getSubject(), intentId, in == null ? null : in.paymentMethodId(), in == null ? null : in.scenario());
    }

    @PostMapping("/me/payments/{intentId}/cancel")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    IntentView cancel(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId) {
        return payments.cancel(jwt.getSubject(), intentId);
    }

    @GetMapping("/me/payments")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<IntentView> mine(@AuthenticationPrincipal Jwt jwt) {
        return payments.mine(jwt.getSubject());
    }
}
