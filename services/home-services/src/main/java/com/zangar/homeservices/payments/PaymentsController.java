package com.zangar.homeservices.payments;

import com.zangar.homeservices.payments.PaymentsService.MethodView;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Consumer payments (after completion confirmation) and Control refunds. Amounts are server-computed. */
@RestController
@RequestMapping("/api/v1")
class PaymentsController {

    record ConfirmInput(UUID paymentMethodId, @Size(max = 20) String scenario) {}

    record CreateMethodInput(@NotBlank @Size(max = 40) String brand, @NotBlank @Pattern(regexp = "\\d{4}") String last4) {}

    record RefundInput(@Min(1) Integer amountTenge) {}

    private final PaymentsService service;
    private final PaymentWebhookService webhooks;
    private final PaymentRefundService refunds;
    private final SettlementQueries settlements;

    private final CommissionRules rules;
    private final FinanceReport reports;

    @GetMapping("/partner/finance/report")
    @PreAuthorize("hasAuthority('ROLE_business')")
    FinanceReport.View ownReport(@AuthenticationPrincipal Jwt jwt, @RequestParam java.time.LocalDate from,
                                 @RequestParam java.time.LocalDate to) {
        return reports.own(jwt.getSubject(),from,to);
    }

    @GetMapping("/control/payments/totals")
    @PreAuthorize("hasAuthority('ROLE_control')")
    FinanceReport.Totals totals() {
        return reports.totals();
    }

    @GetMapping("/control/payments/report")
    @PreAuthorize("hasAuthority('ROLE_control')")
    FinanceReport.View report(@RequestParam java.time.LocalDate from, @RequestParam java.time.LocalDate to,
                              @RequestParam(required=false) UUID partnerId, @RequestParam(required=false) String city,
                              @RequestParam(required=false) UUID categoryId, @RequestParam(required=false) String status) {
        return reports.report(from,to,partnerId,city,categoryId,status);
    }

    @GetMapping("/control/payments/rules")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<CommissionRules.Revision> rules() {
        return rules.history();
    }

    @PostMapping("/control/payments/rules")
    @PreAuthorize("hasAuthority('ROLE_control')")
    CommissionRules.Revision append(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody CommissionRules.Input input) {
        var roles = jwt.getClaimAsStringList("roles");
        if (roles == null || !roles.contains("finance_admin"))
            throw new org.springframework.security.access.AccessDeniedException("Financial administrator required");
        return rules.append(input, jwt.getSubject());
    }

    PaymentsController(PaymentsService service, CommissionRules rules, FinanceReport reports, SettlementQueries settlements,
                       PaymentWebhookService webhooks, PaymentRefundService refunds) {
        this.webhooks = webhooks;
        this.refunds = refunds;
        this.reports = reports;
        this.rules = rules;
        this.service = service;
        this.settlements = settlements;
    }

    @PostMapping("/me/orders/{id}/payment-intents")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<IntentView> createIntent(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                            @RequestHeader(value = "Idempotency-Key", required = false) String idempotencyKey) {
        PaymentsService.Created created = service.createIntent(jwt.getSubject(), id, idempotencyKey);
        return ResponseEntity.status(created.created() ? HttpStatus.CREATED : HttpStatus.OK).body(created.view());
    }

    @GetMapping("/me/orders/{id}/payment")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    IntentView orderPayment(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.orderPayment(jwt.getSubject(), id);
    }

    @PostMapping("/me/payments/{intentId}/confirm")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    IntentView confirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId, @Valid @RequestBody(required = false) ConfirmInput in) {
        return service.confirm(jwt.getSubject(), intentId, in == null ? null : in.paymentMethodId(), in == null ? null : in.scenario());
    }

    @PostMapping("/me/payments/{intentId}/cancel")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    IntentView cancel(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId) {
        return service.cancel(jwt.getSubject(), intentId);
    }

    @GetMapping("/me/payments")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<IntentView> mine(@AuthenticationPrincipal Jwt jwt) {
        return service.mine(jwt.getSubject());
    }

    @GetMapping("/me/payment-methods")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<MethodView> methods(@AuthenticationPrincipal Jwt jwt) {
        return service.methods(jwt.getSubject());
    }

    @PostMapping("/me/payment-methods")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.CREATED)
    MethodView createMethod(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody CreateMethodInput in) {
        return service.createMethod(jwt.getSubject(), in.brand(), in.last4());
    }

    @DeleteMapping("/me/payment-methods/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void deleteMethod(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        service.deleteMethod(jwt.getSubject(), id);
    }

    /** The caller's own company finance over its settlement legs (today + all time); tenant resolved server-side. */
    @GetMapping("/partner/finance/summary")
    @PreAuthorize("hasAuthority('ROLE_business')")
    SettlementQueries.PartnerFinanceView partnerFinance(@AuthenticationPrincipal Jwt jwt) {
        return settlements.partnerFinance(jwt.getSubject());
    }

    @PostMapping("/control/payments/{intentId}/refund")
    @PreAuthorize("hasAuthority('ROLE_control')")
    IntentView refund(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId,
                      @RequestHeader(value = "Idempotency-Key", required = false) UUID key,
                      @Valid @RequestBody(required = false) RefundInput in) {
        return refunds.refund(intentId, in == null ? null : in.amountTenge(), key, jwt.getSubject());
    }

    @GetMapping("/control/payments")
    @PreAuthorize("hasAuthority('ROLE_control')")
    java.util.List<SettlementQueries.ControlPaymentView> controlPayments() {
        return settlements.controlPayments();
    }

    @GetMapping("/control/payments/payouts")
    @PreAuthorize("hasAuthority('ROLE_control')")
    java.util.List<SettlementQueries.ControlPayoutView> controlPayouts(@RequestParam(required = false) UUID partnerId) {
        return settlements.controlPayouts(partnerId);
    }

    @GetMapping("/control/payments/payouts/{partnerId}/legs")
    @PreAuthorize("hasAuthority('ROLE_control')")
    java.util.List<SettlementQueries.PayoutLegView> controlPayoutLegs(@PathVariable UUID partnerId) {
        return settlements.controlPayoutLegs(partnerId);
    }

    @GetMapping("/control/payments/{intentId}/settlement")
    @PreAuthorize("hasAuthority('ROLE_control')")
    SettlementQueries.SettlementView settlement(@PathVariable UUID intentId) {
        return settlements.settlement(intentId);
    }

    /**
     * Signed PSP callback. Deliberately no {@code @PreAuthorize}: the caller is a payment provider,
     * authenticated by the HMAC signature (see {@link PaymentWebhookSignature}) and permitted only for
     * this path in {@code SecurityConfig}. The authorization guard test exempts exactly this path.
     */
    @PostMapping("/payments/webhooks/{provider}")
    IntentView webhook(@PathVariable String provider,
                       @RequestHeader(value = "X-Zangar-Signature", required = false) String signature,
                       @RequestBody(required = false) String rawBody) {
        return webhooks.applyWebhook(provider, signature, rawBody == null ? "" : rawBody);
    }
}
