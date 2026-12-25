package com.zangar.homeservices.payments.api;

import com.zangar.homeservices.analytics.application.ReportCsv;
import com.zangar.homeservices.payments.application.ControlFinanceService;
import com.zangar.homeservices.payments.application.DirectReturns;
import com.zangar.homeservices.payments.application.PaymentRefundService;
import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlAudit;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import static com.zangar.homeservices.payments.application.ControlFinanceDtos.*;

/** Control finance screens 061-066: payments, refunds, partner accruals, export. Reads need FINANCE_READ, money movement FINANCE_WRITE. */
@RestController
@RequestMapping("/api/v1/control/finance")
class ControlFinanceController {
    private static final String READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'FINANCE_READ')";
    private static final String WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'FINANCE_WRITE')";

    record RefundBody(@Min(1) Integer amountTenge, @NotBlank @Size(max = 300) String reason) {}

    record ReasonBody(@NotBlank @Size(max = 300) String reason) {}

    private final ControlFinanceService service;
    private final PaymentRefundService refunds;
    private final DirectReturns returns;
    private final JdbcClient jdbc;

    ControlFinanceController(ControlFinanceService service, PaymentRefundService refunds, DirectReturns returns, JdbcClient jdbc) {
        this.returns = returns;
        this.service = service;
        this.refunds = refunds;
        this.jdbc = jdbc;
    }

    @GetMapping("/payments")
    @PreAuthorize(READ)
    PaymentPage payments(@RequestParam(required = false) String status, @RequestParam(required = false) String provider,
                         @RequestParam(required = false) String mode, @RequestParam(required = false) String method,
                         @RequestParam(required = false) UUID partnerId, @RequestParam(defaultValue = "") String q,
                         @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
                         @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
                         @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return service.payments(status, provider, mode, method, partnerId, q, from, to, limit, offset);
    }

    @GetMapping("/payments/{id}")
    @PreAuthorize(READ)
    PaymentDetail payment(@PathVariable UUID id) {
        return service.payment(id);
    }

    /**
     * Refund with a mandatory reason and a mandatory {@code Idempotency-Key} (a UUID the client generates per submit attempt).
     * A retry with the same key and amount returns the current payment without acting twice; the same key with another
     * amount is a 409. For a direct payment no money can move here: this asks the business to return it.
     */
    @PostMapping("/payments/{id}/refund")
    @PreAuthorize(WRITE)
    @Transactional
    PaymentDetail refund(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id,
                         @RequestHeader(value = "Idempotency-Key", required = false) String key, @Valid @RequestBody RefundBody body) {
        UUID refundKey = parseKey(key);
        String mode = jdbc.sql("SELECT mode FROM payment_intent WHERE id = :i").param("i", id).query(String.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "payment_not_found", "Payment not found"));
        boolean direct = PaymentModes.DIRECT.equals(mode);
        boolean replay = jdbc.sql(direct ? "SELECT count(*) FROM payment_return WHERE intent_id = :i AND request_key = :k"
                        : "SELECT count(*) FROM payment_event WHERE intent_id = :i AND refund_key = :k")
                .param("i", id).param("k", refundKey).query(Long.class).single() > 0;
        if (direct) {
            returns.create(id, body.amountTenge(), body.reason().strip(), null, "control", actor.getSubject(), refundKey, null);
        } else {
            refunds.refund(id, body.amountTenge(), refundKey, actor.getSubject(), body.reason().strip(), null);
        }
        if (!replay) ControlAudit.record(jdbc, actor, direct ? "finance.return_request" : "finance.refund", id);
        return service.payment(id);
    }

    @GetMapping("/payment-returns")
    @PreAuthorize(READ)
    DirectReturns.Page paymentReturns(@RequestParam(required = false) String state, @RequestParam(defaultValue = "20") int limit,
                                      @RequestParam(defaultValue = "0") int offset) {
        ControlFinanceService.page(limit, offset, 100);
        return returns.page(state == null || state.isBlank() ? null : state, limit, offset);
    }

    @PostMapping("/payment-returns/{returnId}/confirm")
    @PreAuthorize(WRITE)
    @Transactional
    PaymentDetail confirmReturn(@AuthenticationPrincipal Jwt actor, @PathVariable UUID returnId, @Valid @RequestBody ReasonBody body) {
        UUID intent = returns.confirm(returnId, "control", actor.getSubject(), body.reason().strip()).intentId();
        ControlAudit.record(jdbc, actor, "finance.return_confirm", returnId);
        return service.payment(intent);
    }

    @PostMapping("/payment-returns/{returnId}/cancel")
    @PreAuthorize(WRITE)
    @Transactional
    PaymentDetail cancelReturn(@AuthenticationPrincipal Jwt actor, @PathVariable UUID returnId, @Valid @RequestBody ReasonBody body) {
        UUID intent = returns.cancel(returnId, actor.getSubject(), body.reason().strip()).intentId();
        ControlAudit.record(jdbc, actor, "finance.return_cancel", returnId);
        return service.payment(intent);
    }

    @GetMapping("/payment-mode")
    @PreAuthorize(READ)
    PaymentModeView paymentMode() {
        return service.paymentMode();
    }

    @GetMapping("/reconciliation")
    @PreAuthorize(READ)
    Reconciliation reconciliation() {
        return service.reconciliation();
    }

    @GetMapping("/refunds")
    @PreAuthorize(READ)
    RefundPage refunds(@RequestParam(required = false) UUID partnerId, @RequestParam(defaultValue = "") String q,
                       @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
                       @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
                       @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return service.refunds(partnerId, q, from, to, limit, offset);
    }

    @GetMapping("/payouts")
    @PreAuthorize(READ)
    PayoutPage payouts(@RequestParam(defaultValue = "") String q,
                       @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
                       @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
                       @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return service.payouts(q, from, to, limit, offset);
    }

    @GetMapping("/payouts/{partnerId}")
    @PreAuthorize(READ)
    PayoutDetail payout(@PathVariable UUID partnerId,
                        @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
                        @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
                        @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return service.payout(partnerId, from, to, limit, offset);
    }

    @GetMapping("/export")
    @PreAuthorize(READ)
    @Transactional
    ResponseEntity<byte[]> export(@AuthenticationPrincipal Jwt actor, @RequestParam String kind,
                                  @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
                                  @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to) {
        ControlFinanceService.Export out = service.export(kind, from, to);
        ControlAudit.record(jdbc, actor, "finance.export", kind);
        return ResponseEntity.ok().contentType(new MediaType("text", "csv", java.nio.charset.StandardCharsets.UTF_8))
                .header("Content-Disposition", "attachment; filename=\"" + out.filename() + "\"")
                .header("X-Report-Rows", String.valueOf(out.rows().size()))
                .header("X-Report-Truncated", String.valueOf(out.truncated()))
                .header("Cache-Control", "no-store")
                .body(ReportCsv.render(out.header(), out.rows()));
    }

    private static UUID parseKey(String key) {
        try {
            if (key != null) return UUID.fromString(key.strip());
        } catch (IllegalArgumentException ignored) {
            // falls through to the error below
        }
        throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_idempotency_key", "Idempotency-Key must be a UUID");
    }
}
