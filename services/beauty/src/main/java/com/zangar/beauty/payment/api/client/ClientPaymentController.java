package com.zangar.beauty.payment.api.client;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.payment.application.ConsumerPaymentService;
import com.zangar.beauty.payment.domain.PaymentView;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Min;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Routed(Routed.By.APPOINTMENT)
public class ClientPaymentController {
    private final ConsumerPaymentService payments;

    public ClientPaymentController(ConsumerPaymentService payments) {
        this.payments = payments;
    }

    public record MethodWrite(@NotBlank String method) {}

    public record FinalPriceAnswer(@NotNull @Min(0) Integer amountTenge) {}

    @PostMapping("/api/v1/consumer/appointments/{id}/final-price/accept")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PaymentView acceptFinalPrice(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                 @Valid @RequestBody FinalPriceAnswer body) {
        return payments.decideFinalPrice(jwt.getSubject(), id, body.amountTenge(), true);
    }

    @PostMapping("/api/v1/consumer/appointments/{id}/final-price/decline")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PaymentView declineFinalPrice(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                  @Valid @RequestBody FinalPriceAnswer body) {
        return payments.decideFinalPrice(jwt.getSubject(), id, body.amountTenge(), false);
    }

    @GetMapping("/api/v1/consumer/appointments/{id}/payment")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PaymentView payment(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return payments.payment(jwt.getSubject(), id);
    }

    @PutMapping("/api/v1/consumer/appointments/{id}/payment")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PaymentView choose(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody MethodWrite body) {
        return payments.chooseMethod(jwt.getSubject(), id, body.method());
    }

    @PostMapping("/api/v1/consumer/appointments/{id}/payment/claim")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PaymentView claim(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return payments.claim(jwt.getSubject(), id);
    }
}
