package com.zangar.homeservices.payments.api.client;

import com.zangar.homeservices.payments.api.shared.DirectPaymentRequests.Reason;
import com.zangar.homeservices.payments.application.DirectPayments;
import com.zangar.homeservices.payments.application.IntentView;
import com.zangar.homeservices.payments.application.client.ClientDirectPayments;
import com.zangar.homeservices.payments.application.client.ClientPaymentViews.Config;
import com.zangar.homeservices.payments.application.client.ClientPaymentViews.Detail;
import com.zangar.homeservices.payments.application.client.ClientPaymentViews.Options;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
class ClientDirectPaymentController {
    private final ClientDirectPayments payments;
    private final DirectPayments direct;

    ClientDirectPaymentController(ClientDirectPayments payments, DirectPayments direct) {
        this.payments = payments;
        this.direct = direct;
    }

    @GetMapping("/me/payment-config")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Config config() {
        return payments.config();
    }

    @GetMapping("/me/orders/{id}/payment-options")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Options options(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return payments.options(jwt.getSubject(), id);
    }

    @PostMapping("/me/payments/{intentId}/claim")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    IntentView claim(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId) {
        return direct.claim(jwt.getSubject(), intentId);
    }

    @GetMapping("/me/payments/{intentId}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Detail detail(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId) {
        return payments.detail(jwt.getSubject(), intentId);
    }

    @PostMapping("/me/payments/{intentId}/returns/{returnId}/confirm")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    Detail confirmReturn(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId, @PathVariable UUID returnId) {
        return payments.confirmReturn(jwt.getSubject(), intentId, returnId);
    }

    @PostMapping("/me/payments/{intentId}/returns/{returnId}/reject")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    Detail rejectReturn(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId, @PathVariable UUID returnId,
                        @Valid @RequestBody Reason in) {
        return payments.rejectReturn(jwt.getSubject(), intentId, returnId, in.reason().strip());
    }
}
