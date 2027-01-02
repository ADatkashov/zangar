package com.zangar.beauty.payment.api.business;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.payment.application.PartnerPaymentService;
import com.zangar.beauty.payment.domain.PaymentView;
import com.zangar.beauty.security.TenantAccess;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Routed(Routed.By.MEMBER)
public class BusinessPaymentController {
    private final PartnerPaymentService payments;
    private final TenantAccess tenants;

    public BusinessPaymentController(PartnerPaymentService payments, TenantAccess tenants) {
        this.payments = payments;
        this.tenants = tenants;
    }

    public record ConfirmWrite(@NotNull @Min(0) Integer amountTenge, String method) {}

    public record FinalPriceWrite(@NotNull @Min(0) @Max(100_000_000) Integer amountTenge) {}

    public record RejectWrite(@NotBlank @Size(max = 300) String reason) {}

    @GetMapping("/api/v1/partner/appointments/{id}/payment")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PaymentView payment(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return payments.payment(tenants.partnerOf(jwt).id(), id);
    }

    @PostMapping("/api/v1/partner/appointments/{id}/payment/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PaymentView confirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ConfirmWrite body) {
        return payments.confirm(tenants.partnerOf(jwt).id(), jwt.getSubject(), id, body.amountTenge(), body.method());
    }

    @PostMapping("/api/v1/partner/appointments/{id}/final-price")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PaymentView finalPrice(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody FinalPriceWrite body) {
        return payments.proposeFinalPrice(tenants.partnerOf(jwt).id(), jwt.getSubject(), id, body.amountTenge());
    }

    @PostMapping("/api/v1/partner/appointments/{id}/payment/reject")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PaymentView reject(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody RejectWrite body) {
        return payments.reject(tenants.partnerOf(jwt).id(), jwt.getSubject(), id, body.reason());
    }
}
