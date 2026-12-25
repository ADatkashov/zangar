package com.zangar.homeservices.payments.api;

import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.payments.application.DirectPaymentViews;
import com.zangar.homeservices.payments.application.DirectPayments;
import com.zangar.homeservices.payments.application.DirectReturns;
import com.zangar.homeservices.payments.application.IntentView;
import com.zangar.homeservices.payments.application.PaymentSettings;
import com.zangar.homeservices.web.ApiException;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/**
 * Direct payment for the client, the business and its specialists. The tenant and every right are resolved
 * from the token; another company's order or payment answers 404.
 */
@RestController
@RequestMapping("/api/v1")
class DirectPaymentController {
    record Reason(@NotBlank @Size(max = 500) String reason) {}

    record ConfirmReceipt(@NotNull @Min(1) Integer amountTenge, @NotNull @Pattern(regexp = DirectPayments.METHODS) String method) {}

    record MethodInput(@NotNull @Pattern(regexp = DirectPayments.METHODS) String kind, @NotNull Boolean enabled,
                       @Size(max = 500) String instructions) {}

    record SettingsInput(@NotNull @Size(min = 1, max = 5) List<@Valid MethodInput> methods) {}

    record CollectorInput(@NotNull Boolean canConfirm) {}

    record ReturnInput(@NotNull @Min(1) Integer amountTenge, @NotBlank @Size(max = 500) String reason,
                       @NotNull @Pattern(regexp = DirectPayments.METHODS) String method) {}

    record SendInput(@NotNull @Pattern(regexp = DirectPayments.METHODS) String method) {}

    private final JdbcClient jdbc;
    private final DirectPayments direct;
    private final DirectReturns returns;
    private final DirectPaymentViews views;
    private final PaymentSettings settings;

    DirectPaymentController(JdbcClient jdbc, DirectPayments direct, DirectReturns returns, DirectPaymentViews views, PaymentSettings settings) {
        this.jdbc = jdbc;
        this.direct = direct;
        this.returns = returns;
        this.views = views;
        this.settings = settings;
    }

    // ---- client -----------------------------------------------------------------------------------------------------

    @GetMapping("/me/payment-config")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    DirectPaymentViews.Config config() {
        return views.config();
    }

    @GetMapping("/me/orders/{id}/payment-options")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    DirectPaymentViews.Options options(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return views.options(jwt.getSubject(), id);
    }

    @PostMapping("/me/payments/{intentId}/claim")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    IntentView claim(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId) {
        return direct.claim(jwt.getSubject(), intentId);
    }

    @GetMapping("/me/payments/{intentId}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    DirectPaymentViews.Detail detail(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId) {
        return views.consumerDetail(jwt.getSubject(), intentId);
    }

    @PostMapping("/me/payments/{intentId}/returns/{returnId}/confirm")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    DirectPaymentViews.Detail confirmReturn(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId, @PathVariable UUID returnId) {
        ownReturn(jwt.getSubject(), intentId, returnId);
        returns.confirm(returnId, "consumer", jwt.getSubject(), null);
        return views.consumerDetail(jwt.getSubject(), intentId);
    }

    @PostMapping("/me/payments/{intentId}/returns/{returnId}/reject")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    DirectPaymentViews.Detail rejectReturn(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId, @PathVariable UUID returnId,
                                           @Valid @RequestBody Reason in) {
        ownReturn(jwt.getSubject(), intentId, returnId);
        returns.reject(returnId, jwt.getSubject(), in.reason().strip());
        return views.consumerDetail(jwt.getSubject(), intentId);
    }

    private void ownReturn(String consumer, UUID intentId, UUID returnId) {
        views.consumerDetail(consumer, intentId);
        if (!returns.get(returnId).intentId().equals(intentId)) throw notFound("payment_return_not_found", "Return not found");
    }

    // ---- business ---------------------------------------------------------------------------------------------------

    private UUID partner(Jwt jwt, Permission permission) {
        return PartnerAccess.require(jdbc, jwt.getSubject(), permission);
    }

    private void partnerOrder(UUID partner, UUID orderId) {
        jdbc.sql("SELECT 1 FROM booking_request WHERE id = :o AND partner_id = :p").param("o", orderId).param("p", partner)
                .query(Integer.class).optional().orElseThrow(() -> notFound("booking_not_found", "Booking request not found"));
    }

    private void partnerIntent(UUID partner, UUID intentId) {
        jdbc.sql("SELECT 1 FROM payment_intent pi JOIN booking_request b ON b.id = pi.order_id WHERE pi.id = :i AND b.partner_id = :p")
                .param("i", intentId).param("p", partner).query(Integer.class).optional()
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
    }

    @GetMapping("/partner/payment-settings")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PaymentSettings.View settings(@AuthenticationPrincipal Jwt jwt) {
        var membership = PartnerAccess.membership(jdbc, jwt.getSubject());
        return settings.view(partner(jwt, Permission.FINANCE_READ), PartnerAccess.allows(membership.role(), Permission.FINANCE_WRITE));
    }

    @PutMapping("/partner/payment-settings")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PaymentSettings.View updateSettings(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody SettingsInput in) {
        return settings.update(partner(jwt, Permission.FINANCE_WRITE), jwt.getSubject(),
                in.methods().stream().map(m -> new PaymentSettings.MethodSetting(m.kind(), m.enabled(), m.instructions())).toList());
    }

    @PutMapping("/partner/payment-settings/collectors/{specialistId}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PaymentSettings.View collector(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID specialistId, @Valid @RequestBody CollectorInput in) {
        return settings.collector(partner(jwt, Permission.FINANCE_WRITE), jwt.getSubject(), specialistId, in.canConfirm());
    }

    @GetMapping("/partner/payments")
    @PreAuthorize("hasAuthority('ROLE_business')")
    DirectPaymentViews.PartnerPage partnerPayments(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String status,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return views.partnerPayments(partner(jwt, Permission.FINANCE_READ), status, from, to, limit, offset);
    }

    @GetMapping("/partner/orders/{id}/payment")
    @PreAuthorize("hasAuthority('ROLE_business')")
    DirectPaymentViews.OrderPayment partnerOrderPayment(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        UUID partner = partner(jwt, Permission.FINANCE_READ);
        partnerOrder(partner, id);
        var membership = PartnerAccess.membership(jdbc, jwt.getSubject());
        return views.orderPayment(id, jwt.getSubject(), PartnerAccess.allows(membership.role(), Permission.PAYMENTS_CONFIRM), true);
    }

    @PostMapping("/partner/orders/{id}/payment/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    DirectPaymentViews.OrderPayment confirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ConfirmReceipt in) {
        partnerOrder(partner(jwt, Permission.PAYMENTS_CONFIRM), id);
        direct.confirm(id, "business", jwt.getSubject(), in.amountTenge(), in.method());
        return views.orderPayment(id, jwt.getSubject(), true, true);
    }

    @PostMapping("/partner/orders/{id}/payment/reject")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    DirectPaymentViews.OrderPayment reject(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Reason in) {
        partnerOrder(partner(jwt, Permission.PAYMENTS_CONFIRM), id);
        direct.reject(id, jwt.getSubject(), in.reason().strip());
        return views.orderPayment(id, jwt.getSubject(), true, true);
    }

    @PostMapping("/partner/payments/{intentId}/returns")
    @PreAuthorize("hasAuthority('ROLE_business')")
    DirectReturns.ReturnView recordReturn(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID intentId,
            @RequestHeader(value = "Idempotency-Key", required = false) UUID key, @Valid @RequestBody ReturnInput in) {
        partnerIntent(partner(jwt, Permission.PAYMENTS_CONFIRM), intentId);
        if (key == null) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_idempotency_key", "Idempotency-Key must be a UUID");
        return returns.create(intentId, in.amountTenge(), in.reason().strip(), in.method(), "business", jwt.getSubject(), key, null);
    }

    @PostMapping("/partner/payment-returns/{returnId}/send")
    @PreAuthorize("hasAuthority('ROLE_business')")
    DirectReturns.ReturnView sendReturn(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID returnId, @Valid @RequestBody SendInput in) {
        partnerIntent(partner(jwt, Permission.PAYMENTS_CONFIRM), returns.get(returnId).intentId());
        return returns.send(returnId, in.method(), jwt.getSubject());
    }

    // ---- specialist -------------------------------------------------------------------------------------------------

    private record Specialist(UUID id, boolean collector) {}

    /** The caller as an active specialist assigned to this job, and whether the owner lets them take money. */
    private Specialist assigned(String subject, UUID jobId) {
        record Row(UUID id, UUID partner) {}
        Row me = jdbc.sql("SELECT id, partner_id FROM specialist WHERE subject = :s AND active AND NOT restricted").param("s", subject)
                .query((rs, n) -> new Row(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class))).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_specialist", "No specialist account is linked"));
        jdbc.sql("SELECT 1 FROM booking_request WHERE id = :o AND specialist_id = :s AND partner_id = :p")
                .param("o", jobId).param("s", me.id()).param("p", me.partner()).query(Integer.class).optional()
                .orElseThrow(() -> notFound("booking_not_found", "Booking request not found"));
        boolean collector = jdbc.sql("SELECT count(*) FROM payment_collector WHERE specialist_id = :s AND partner_id = :p")
                .param("s", me.id()).param("p", me.partner()).query(Long.class).single() > 0;
        return new Specialist(me.id(), collector);
    }

    @GetMapping("/pro/jobs/{id}/payment")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    DirectPaymentViews.OrderPayment jobPayment(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return views.orderPayment(id, jwt.getSubject(), assigned(jwt.getSubject(), id).collector(), false);
    }

    @PostMapping("/pro/jobs/{id}/payment/confirm")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @Transactional
    DirectPaymentViews.OrderPayment jobConfirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ConfirmReceipt in) {
        if (!assigned(jwt.getSubject(), id).collector()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "not_collector", "Your company has not allowed you to confirm payments");
        }
        direct.confirm(id, "specialist", jwt.getSubject(), in.amountTenge(), in.method());
        return views.orderPayment(id, jwt.getSubject(), true, false);
    }
}
