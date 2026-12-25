package com.zangar.homeservices.payments.api.control;

import com.zangar.homeservices.payments.application.IntentView;
import com.zangar.homeservices.payments.application.PaymentRefundService;
import com.zangar.homeservices.payments.application.control.ControlSettlementQueries;
import com.zangar.homeservices.payments.application.control.ControlSettlementViews.ControlPaymentView;
import com.zangar.homeservices.payments.application.control.ControlSettlementViews.ControlPayoutView;
import com.zangar.homeservices.payments.application.control.ControlSettlementViews.PayoutLegView;
import com.zangar.homeservices.payments.application.control.ControlSettlementViews.SettlementView;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Provider refunds and the settlement ledger. */
@RestController
@RequestMapping("/api/v1")
class ControlPaymentController {

    record RefundInput(@Min(1) Integer amountTenge) {}

    private final PaymentRefundService refunds;
    private final ControlSettlementQueries settlements;

    ControlPaymentController(PaymentRefundService refunds, ControlSettlementQueries settlements) {
        this.refunds = refunds;
        this.settlements = settlements;
    }

    /** Provider refunds of online payments. Direct payments are returned by the business (see ControlFinanceController). */
    @PostMapping("/control/payments/{intentId}/refund")
    @PreAuthorize("hasAuthority('ROLE_control')")
    IntentView refund(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId,
                      @RequestHeader(value = "Idempotency-Key", required = false) UUID key,
                      @Valid @RequestBody(required = false) RefundInput in) {
        return refunds.refund(intentId, in == null ? null : in.amountTenge(), key, jwt.getSubject());
    }

    @GetMapping("/control/payments")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ControlPaymentView> controlPayments() {
        return settlements.controlPayments();
    }

    @GetMapping("/control/payments/payouts")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ControlPayoutView> controlPayouts(@RequestParam(required = false) UUID partnerId) {
        return settlements.controlPayouts(partnerId);
    }

    @GetMapping("/control/payments/payouts/{partnerId}/legs")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<PayoutLegView> controlPayoutLegs(@PathVariable UUID partnerId) {
        return settlements.controlPayoutLegs(partnerId);
    }

    @GetMapping("/control/payments/{intentId}/settlement")
    @PreAuthorize("hasAuthority('ROLE_control')")
    SettlementView settlement(@PathVariable UUID intentId) {
        return settlements.settlement(intentId);
    }
}
