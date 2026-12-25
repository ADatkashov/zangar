package com.zangar.homeservices.payments.api.pro;

import com.zangar.homeservices.payments.api.shared.DirectPaymentRequests.ConfirmReceipt;
import com.zangar.homeservices.payments.application.DirectPaymentViews.OrderPayment;
import com.zangar.homeservices.payments.application.pro.ProJobPayments;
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
class ProJobPaymentController {
    private final ProJobPayments payments;

    ProJobPaymentController(ProJobPayments payments) {
        this.payments = payments;
    }

    @GetMapping("/pro/jobs/{id}/payment")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    OrderPayment jobPayment(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return payments.payment(jwt.getSubject(), id);
    }

    @PostMapping("/pro/jobs/{id}/payment/confirm")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @Transactional
    OrderPayment jobConfirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ConfirmReceipt in) {
        return payments.confirm(jwt.getSubject(), id, in.amountTenge(), in.method());
    }
}
