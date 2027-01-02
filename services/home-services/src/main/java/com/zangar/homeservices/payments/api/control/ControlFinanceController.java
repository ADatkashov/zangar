package com.zangar.homeservices.payments.api.control;

import com.zangar.homeservices.analytics.application.ReportCsv;
import com.zangar.homeservices.payments.application.DirectPaymentViews;
import com.zangar.homeservices.payments.application.control.ControlAccrualQueries;
import com.zangar.homeservices.payments.application.control.ControlFinanceExport;
import com.zangar.homeservices.payments.application.control.ControlPaymentActions;
import com.zangar.homeservices.payments.application.control.ControlPaymentQueries;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;
import static com.zangar.homeservices.payments.application.control.ControlFinanceDtos.*;

/** Control finance screens 061-066: payments, refunds, partner accruals, export. Reads need FINANCE_READ, money movement FINANCE_WRITE. */
@RestController
@RequestMapping("/api/v1/control/finance")
class ControlFinanceController {
    private static final String READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'FINANCE_READ')";
    private static final String WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'FINANCE_WRITE')";

    record RefundBody(@Min(1) Integer amountTenge, @NotBlank @Size(max = 300) String reason) {}

    record ReasonBody(@NotBlank @Size(max = 300) String reason) {}

    private final ControlPaymentQueries payments;
    private final ControlAccrualQueries accruals;
    private final ControlPaymentActions actions;
    private final ControlFinanceExport exports;

    ControlFinanceController(ControlPaymentQueries payments, ControlAccrualQueries accruals, ControlPaymentActions actions,
                             ControlFinanceExport exports) {
        this.payments = payments;
        this.accruals = accruals;
        this.actions = actions;
        this.exports = exports;
    }

    @GetMapping("/payments")
    @PreAuthorize(READ)
    PaymentPage payments(@RequestParam(required = false) String status, @RequestParam(required = false) String provider,
                         @RequestParam(required = false) String mode, @RequestParam(required = false) String method,
                         @RequestParam(required = false) UUID partnerId, @RequestParam(defaultValue = "") String q,
                         @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
                         @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
                         @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return payments.payments(status, provider, mode, method, partnerId, q, from, to, limit, offset);
    }

    @GetMapping("/payments/{id}")
    @PreAuthorize(READ)
    PaymentDetail payment(@PathVariable UUID id) {
        return payments.payment(id);
    }

    @PostMapping("/payments/{id}/refund")
    @PreAuthorize(WRITE)
    PaymentDetail refund(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id,
                         @RequestHeader(value = "Idempotency-Key", required = false) String key, @Valid @RequestBody RefundBody body) {
        return actions.refund(actor, id, key, body.amountTenge(), body.reason());
    }

    @GetMapping("/payment-returns")
    @PreAuthorize(READ)
    DirectPaymentViews.Page paymentReturns(@RequestParam(required = false) String state, @RequestParam(defaultValue = "20") int limit,
                                           @RequestParam(defaultValue = "0") int offset,
                                           @RequestParam(required = false) java.time.OffsetDateTime from,
                                           @RequestParam(required = false) java.time.OffsetDateTime to) {
        return actions.paymentReturns(state, from, to, limit, offset);
    }

    @PostMapping("/payment-returns/{returnId}/confirm")
    @PreAuthorize(WRITE)
    PaymentDetail confirmReturn(@AuthenticationPrincipal Jwt actor, @PathVariable UUID returnId, @Valid @RequestBody ReasonBody body) {
        return actions.confirmReturn(actor, returnId, body.reason());
    }

    @PostMapping("/payment-returns/{returnId}/cancel")
    @PreAuthorize(WRITE)
    PaymentDetail cancelReturn(@AuthenticationPrincipal Jwt actor, @PathVariable UUID returnId, @Valid @RequestBody ReasonBody body) {
        return actions.cancelReturn(actor, returnId, body.reason());
    }

    @GetMapping("/payment-mode")
    @PreAuthorize(READ)
    PaymentModeView paymentMode() {
        return payments.paymentMode();
    }

    @GetMapping("/reconciliation")
    @PreAuthorize(READ)
    Reconciliation reconciliation() {
        return payments.reconciliation();
    }

    @GetMapping("/refunds")
    @PreAuthorize(READ)
    RefundPage refunds(@RequestParam(required = false) UUID partnerId, @RequestParam(defaultValue = "") String q,
                       @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
                       @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
                       @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return accruals.refunds(partnerId, q, from, to, limit, offset);
    }

    @GetMapping("/payouts")
    @PreAuthorize(READ)
    PayoutPage payouts(@RequestParam(defaultValue = "") String q,
                       @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
                       @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
                       @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return accruals.payouts(q, from, to, limit, offset);
    }

    @GetMapping("/payouts/{partnerId}")
    @PreAuthorize(READ)
    PayoutDetail payout(@PathVariable UUID partnerId,
                        @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
                        @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
                        @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return accruals.payout(partnerId, from, to, limit, offset);
    }

    @GetMapping("/export")
    @PreAuthorize(READ)
    ResponseEntity<byte[]> export(@AuthenticationPrincipal Jwt actor, @RequestParam String kind,
                                  @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
                                  @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to) {
        ControlFinanceExport.Export out = exports.export(actor, kind, from, to);
        return ResponseEntity.ok().contentType(new MediaType("text", "csv", java.nio.charset.StandardCharsets.UTF_8))
                .header("Content-Disposition", "attachment; filename=\"" + out.filename() + "\"")
                .header("X-Report-Rows", String.valueOf(out.rows().size()))
                .header("X-Report-Truncated", String.valueOf(out.truncated()))
                .header("Cache-Control", "no-store")
                .body(ReportCsv.render(out.header(), out.rows()));
    }
}
