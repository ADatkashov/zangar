package com.zangar.homeservices.disputes.api.control;

import com.zangar.homeservices.analytics.application.ReportCsv;
import com.zangar.homeservices.disputes.application.ControlDisputeDtos.*;
import com.zangar.homeservices.disputes.application.control.ControlDisputeService;
import com.zangar.homeservices.operators.application.OperatorGuard;
import com.zangar.homeservices.web.ApiException;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control disputes 067-073: queue and history, card with evidence, decision with an optional refund. */
@RestController
@RequestMapping("/api/v1/control/dispute-cases")
class ControlDisputeController {
    private static final String READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";
    private static final String WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'DISPUTES_RESOLVE')";

    record DecisionBody(@NotBlank @Pattern(regexp = "resolved|rejected") String outcome, @NotBlank @Size(min = 5, max = 1000) String resolution,
                        @Min(1) Integer refundTenge,
                        @Pattern(regexp = "complete|cancel") String orderAction, @Min(1) @jakarta.validation.constraints.Max(10_000_000) Integer amountTenge) {}

    private final ControlDisputeService service;

    private final OperatorGuard operators;

    ControlDisputeController(ControlDisputeService service, OperatorGuard operators) {
        this.service = service;
        this.operators = operators;
    }

    private Detail forViewer(Authentication auth, Detail detail) {
        return operators.can(auth, "FINANCE_READ") ? detail : detail.withoutSettlement();
    }

    @GetMapping
    @PreAuthorize(READ)
    Page page(@RequestParam(required = false) String status, @RequestParam(required = false) String reason,
              @RequestParam(required = false) UUID partnerId, @RequestParam(defaultValue = "") String q,
              @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
              @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
              @RequestParam(defaultValue = "newest") String sort, @RequestParam(defaultValue = "20") int limit,
              @RequestParam(defaultValue = "0") int offset) {
        return service.page(status, reason, partnerId, q, from, to, sort, limit, offset);
    }

    @GetMapping("/export")
    @PreAuthorize(READ)
    ResponseEntity<byte[]> export(@AuthenticationPrincipal Jwt actor, @RequestParam(required = false) String status,
                                  @RequestParam(required = false) String reason, @RequestParam(defaultValue = "") String q,
                                  @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
                                  @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to) {
        ControlDisputeService.Export out = service.export(actor, status, reason, q, from, to);
        return ResponseEntity.ok().contentType(new MediaType("text", "csv", StandardCharsets.UTF_8))
                .header("Content-Disposition", "attachment; filename=\"disputes.csv\"")
                .header("X-Report-Rows", String.valueOf(out.rows().size()))
                .header("X-Report-Truncated", String.valueOf(out.truncated()))
                .header("Cache-Control", "no-store")
                .body(ReportCsv.render(out.header(), out.rows()));
    }

    @GetMapping("/{id}")
    @PreAuthorize(READ)
    Detail detail(Authentication auth, @PathVariable UUID id) {
        return forViewer(auth, service.detail(id));
    }

    /**
     * Decides an open dispute. {@code Idempotency-Key} (UUID) is mandatory; a retry with the same key and body replays the stored
     * outcome without a second refund. Completing for an amount the customer did not agree to needs FINANCE_WRITE. {@code refundTenge} returns that amount of the order's payment in the same transaction.
     */
    @PostMapping("/{id}/decision")
    @PreAuthorize(WRITE)
    Decision decide(Authentication auth, @AuthenticationPrincipal Jwt actor, @PathVariable UUID id,
                    @RequestHeader(value = "Idempotency-Key", required = false) String key, @Valid @RequestBody DecisionBody body) {
        UUID k;
        try {
            k = UUID.fromString(key == null ? "" : key.strip());
        } catch (IllegalArgumentException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_idempotency_key", "Idempotency-Key must be a UUID");
        }
        Decision out = service.decide(actor, id, k, body.outcome(), body.resolution(), body.refundTenge(), body.orderAction(), body.amountTenge(),
                operators.can(auth, "FINANCE_WRITE"));
        return new Decision(forViewer(auth, out.dispute()), out.refundedTenge(), out.replayed(), out.returnRequestedTenge());
    }
}
