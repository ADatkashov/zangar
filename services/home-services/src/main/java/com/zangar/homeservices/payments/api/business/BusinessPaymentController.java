package com.zangar.homeservices.payments.api.business;

import com.zangar.homeservices.payments.api.shared.DirectPaymentRequests.ConfirmReceipt;
import com.zangar.homeservices.payments.api.shared.DirectPaymentRequests.Reason;
import com.zangar.homeservices.payments.application.DirectPaymentViews.OrderPayment;
import com.zangar.homeservices.payments.application.DirectPaymentViews.ReturnView;
import com.zangar.homeservices.payments.application.business.BusinessPayments;
import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.PartnerPage;
import com.zangar.homeservices.payments.domain.DirectMethods;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
class BusinessPaymentController {

    record ReturnInput(@NotNull @Min(1) Integer amountTenge, @NotBlank @Size(max = 500) String reason,
                       @NotNull @Pattern(regexp = DirectMethods.REGEX) String method) {}

    record SendInput(@NotNull @Pattern(regexp = DirectMethods.REGEX) String method) {}

    private final BusinessPayments payments;

    BusinessPaymentController(BusinessPayments payments) {
        this.payments = payments;
    }

    @GetMapping("/partner/payments")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerPage partnerPayments(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String status,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return payments.payments(jwt.getSubject(), status, from, to, limit, offset);
    }

    @GetMapping("/partner/orders/{id}/payment")
    @PreAuthorize("hasAuthority('ROLE_business')")
    OrderPayment partnerOrderPayment(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return payments.orderPayment(jwt.getSubject(), id);
    }

    @PostMapping("/partner/orders/{id}/payment/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    OrderPayment confirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ConfirmReceipt in) {
        return payments.confirm(jwt.getSubject(), id, in.amountTenge(), in.method());
    }

    @PostMapping("/partner/orders/{id}/payment/reject")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    OrderPayment reject(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Reason in) {
        return payments.reject(jwt.getSubject(), id, in.reason().strip());
    }

    @PostMapping("/partner/payments/{intentId}/returns")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ReturnView recordReturn(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId,
            @RequestHeader(value = "Idempotency-Key", required = false) UUID key, @Valid @RequestBody ReturnInput in) {
        return payments.recordReturn(jwt.getSubject(), intentId, key, in.amountTenge(), in.reason().strip(), in.method());
    }

    @PostMapping("/partner/payment-returns/{returnId}/send")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ReturnView sendReturn(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID returnId, @Valid @RequestBody SendInput in) {
        return payments.sendReturn(jwt.getSubject(), returnId, in.method());
    }
}
