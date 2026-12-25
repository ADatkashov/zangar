package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.payments.infrastructure.PaymentIntentRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/** Read models of the direct payment screens; every query is scoped to the caller resolved by the controller. */
@Service
public class DirectPaymentViews {
    public record Config(String mode, boolean savedMethodsSupported) {}

    public record Options(String mode, UUID orderId, Integer amountTenge, String currency, boolean payable, String blockedReason,
                   String partnerName, List<DirectPayments.MethodOption> methods) {}

    public record Detail(IntentView payment, List<DirectPayments.HistoryEntry> history, List<DirectReturns.ReturnView> returns) {}

    public record OrderPayment(String mode, UUID orderId, Integer amountTenge, boolean payable, boolean canConfirm, List<String> methods,
                        IntentView payment, List<DirectReturns.ReturnView> returns, List<DirectPayments.HistoryEntry> history) {}

    record PartnerItem(IntentView payment, String serviceTitle, List<DirectReturns.ReturnView> returns) {}

    public record PartnerPage(long total, long awaitingConfirmation, long receivedTenge, long returnedTenge, long commissionTenge,
                       List<PartnerItem> items) {}

    private final JdbcClient jdbc;
    private final PaymentModes modes;
    private final DirectPayments direct;
    private final DirectReturns returns;
    private final PaymentIntentRepository intents;

    public DirectPaymentViews(JdbcClient jdbc, PaymentModes modes, DirectPayments direct, DirectReturns returns, PaymentIntentRepository intents) {
        this.jdbc = jdbc;
        this.modes = modes;
        this.direct = direct;
        this.returns = returns;
        this.intents = intents;
    }

    public Config config() {
        return new Config(modes.mode(), !modes.direct() && !"none".equals(modes.provider()));
    }

    @Transactional(readOnly = true)
    public Options options(String consumer, UUID orderId) {
        OrderMoney order = OrderMoney.of(jdbc, orderId, false);
        if (!order.consumer().equals(consumer)) throw notFound("booking_not_found", "Booking request not found");
        String blocked = order.blockedReason();
        return new Options(modes.mode(), orderId, order.amount(), "KZT", blocked == null, blocked, order.partnerName(),
                modes.direct() ? direct.enabledMethods(order.partnerId()) : List.of());
    }

    @Transactional(readOnly = true)
    public Detail consumerDetail(String consumer, UUID intentId) {
        boolean owned = jdbc.sql("SELECT 1 FROM payment_intent WHERE id = :i AND consumer_subject = :c")
                .param("i", intentId).param("c", consumer).query(Integer.class).optional().isPresent();
        if (!owned) throw notFound("payment_not_found", "Payment not found");
        return new Detail(intents.viewById(intentId), direct.history(intentId), returns.of(intentId));
    }

    /** The order as the business side sees it. {@code authorised} is the caller's right to confirm, decided by the caller. */
    @Transactional(readOnly = true)
    public OrderPayment orderPayment(UUID orderId, String actor, boolean authorised, boolean withHistory) {
        OrderMoney order = OrderMoney.of(jdbc, orderId, false);
        IntentView payment = direct.latest(orderId).orElse(null);
        boolean open = payment != null && PaymentModes.DIRECT.equals(payment.mode())
                && ("created".equals(payment.status()) || "processing".equals(payment.status()));
        boolean startable = order.blockedReason() == null && modes.direct()
                && (payment == null || List.of("cancelled", "failed").contains(payment.status()));
        boolean canConfirm = authorised && !order.consumer().equals(actor) && !order.paid() && (open || startable);
        Integer amount = payment != null && (open || order.paid()) ? Integer.valueOf(payment.amountTenge()) : order.amount();
        var methods = direct.enabledMethods(order.partnerId()).stream().map(DirectPayments.MethodOption::kind).toList();
        return new OrderPayment(modes.mode(), orderId, amount, order.blockedReason() == null, canConfirm, methods, payment,
                withHistory ? returns.ofOrder(orderId) : List.of(),
                withHistory && payment != null ? direct.history(payment.id()) : List.of());
    }

    @Transactional(readOnly = true)
    public PartnerPage partnerPayments(UUID partner, String status, LocalDate from, LocalDate to, int limit, int offset) {
        ControlFinanceService.page(limit, offset, 100);
        if (status != null && !ControlFinanceService.STATUSES.contains(status)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Unknown status");
        }
        var range = ControlFinanceService.Range.of(from, to);
        String where = " WHERE b.partner_id = :p AND (CAST(:from AS timestamptz) IS NULL OR pi.created_at >= :from)"
                + " AND (CAST(:to AS timestamptz) IS NULL OR pi.created_at < :to)";
        String byStatus = where + " AND (CAST(:st AS text) IS NULL OR pi.status = :st)";
        List<PartnerItem> items = jdbc.sql("SELECT " + PaymentIntentRepository.VIEW_COLUMNS
                        + ", (SELECT o.title FROM service_offer o WHERE o.id = b.offer_id) AS service_title"
                        + PaymentIntentRepository.VIEW_FROM.stripTrailing() + byStatus + " ORDER BY pi.created_at DESC, pi.id LIMIT :limit OFFSET :offset")
                .param("p", partner).param("st", status).param("from", range.from()).param("to", range.to())
                .param("limit", limit).param("offset", offset)
                .query((rs, n) -> new PartnerItem(PaymentIntentRepository.view(rs, n), rs.getString("service_title"), List.of())).list()
                .stream().map(i -> new PartnerItem(i.payment(), i.serviceTitle(), returns.of(i.payment().id()))).toList();
        long total = jdbc.sql("SELECT count(*)" + PaymentIntentRepository.VIEW_FROM.stripTrailing() + byStatus)
                .param("p", partner).param("st", status).param("from", range.from()).param("to", range.to()).query(Long.class).single();
        long[] sums = jdbc.sql("SELECT count(*) FILTER (WHERE pi.mode = 'direct' AND pi.status = 'processing'),"
                        + " coalesce(sum(pi.amount_tenge) FILTER (WHERE pi.status IN ('succeeded','partially_refunded','refunded')), 0),"
                        + " coalesce(sum(pi.refunded_tenge), 0),"
                        + " coalesce(sum(pi.commission_tenge) FILTER (WHERE pi.status IN ('succeeded','partially_refunded','refunded')), 0)"
                        + PaymentIntentRepository.VIEW_FROM.stripTrailing() + where)
                .param("p", partner).param("from", range.from()).param("to", range.to())
                .query((rs, n) -> new long[] {rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4)}).single();
        return new PartnerPage(total, sums[0], sums[1], sums[2], sums[3], items);
    }
}
