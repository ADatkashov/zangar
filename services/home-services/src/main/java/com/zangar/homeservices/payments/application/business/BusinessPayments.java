package com.zangar.homeservices.payments.application.business;

import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.payments.application.DirectPaymentViews.OrderPayment;
import com.zangar.homeservices.payments.application.DirectPaymentViews.ReturnView;
import com.zangar.homeservices.payments.application.DirectPayments;
import com.zangar.homeservices.payments.application.DirectReturns;
import com.zangar.homeservices.payments.application.OrderPaymentQueries;
import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.MethodSetting;
import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.PartnerPage;
import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.View;
import com.zangar.homeservices.payments.infrastructure.PaymentAccessRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Payments of the caller's company. The tenant and every right are resolved from the token; another company's order
 * or payment answers 404.
 */
@Service
public class BusinessPayments {
    private final PaymentAccessRepository access;
    private final PartnerAccess partners;
    private final PaymentSettings settings;
    private final PartnerPaymentQueries queries;
    private final OrderPaymentQueries orderPayments;
    private final DirectPayments direct;
    private final DirectReturns returns;

    public BusinessPayments(PaymentAccessRepository access, PartnerAccess partners, PaymentSettings settings, PartnerPaymentQueries queries,
                            OrderPaymentQueries orderPayments, DirectPayments direct, DirectReturns returns) {
        this.access = access;
        this.partners = partners;
        this.settings = settings;
        this.queries = queries;
        this.orderPayments = orderPayments;
        this.direct = direct;
        this.returns = returns;
    }

    private UUID partner(String subject, Permission permission) {
        return partners.require(subject, permission);
    }

    public View settings(String subject) {
        var membership = partners.membership(subject);
        return settings.view(partner(subject, Permission.FINANCE_READ), PartnerAccess.allows(membership.role(), Permission.FINANCE_WRITE));
    }

    public View updateSettings(String subject, List<MethodSetting> methods) {
        return settings.update(partner(subject, Permission.FINANCE_WRITE), subject, methods);
    }

    public View collector(String subject, UUID specialistId, boolean canConfirm) {
        return settings.collector(partner(subject, Permission.FINANCE_WRITE), subject, specialistId, canConfirm);
    }

    public PartnerPage payments(String subject, String status, LocalDate from, LocalDate to, int limit, int offset) {
        return queries.partnerPayments(partner(subject, Permission.FINANCE_READ), status, from, to, limit, offset);
    }

    public OrderPayment orderPayment(String subject, UUID orderId) {
        UUID partner = partner(subject, Permission.FINANCE_READ);
        access.partnerOrder(partner, orderId);
        var membership = partners.membership(subject);
        return orderPayments.orderPayment(orderId, subject, PartnerAccess.allows(membership.role(), Permission.PAYMENTS_CONFIRM), true);
    }

    @Transactional
    public OrderPayment confirm(String subject, UUID orderId, int amountTenge, String method) {
        access.partnerOrder(partner(subject, Permission.PAYMENTS_CONFIRM), orderId);
        direct.confirm(orderId, "business", subject, amountTenge, method);
        return orderPayments.orderPayment(orderId, subject, true, true);
    }

    @Transactional
    public OrderPayment reject(String subject, UUID orderId, String reason) {
        access.partnerOrder(partner(subject, Permission.PAYMENTS_CONFIRM), orderId);
        direct.reject(orderId, subject, reason);
        return orderPayments.orderPayment(orderId, subject, true, true);
    }

    public ReturnView recordReturn(String subject, UUID intentId, UUID key, int amountTenge, String reason, String method) {
        access.partnerIntent(partner(subject, Permission.PAYMENTS_CONFIRM), intentId);
        if (key == null) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_idempotency_key", "Idempotency-Key must be a UUID");
        return returns.create(intentId, amountTenge, reason, method, "business", subject, key, null);
    }

    public ReturnView sendReturn(String subject, UUID returnId, String method) {
        access.partnerIntent(partner(subject, Permission.PAYMENTS_CONFIRM), returns.get(returnId).intentId());
        return returns.send(returnId, method, subject);
    }
}
