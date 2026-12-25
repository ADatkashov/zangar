package com.zangar.homeservices.payments.application.control;

import com.zangar.homeservices.payments.domain.FinanceQuery;
import com.zangar.homeservices.payments.infrastructure.ControlAccrualRepository;
import com.zangar.homeservices.payments.infrastructure.ControlPaymentRepository;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Finance export (screen 066); every export is audited. */
@Service
public class ControlFinanceExport {
    static final int EXPORT_MAX = 20_000;

    public record Export(String filename, List<String> header, List<List<Object>> rows, boolean truncated) {}

    private final ControlPaymentRepository payments;
    private final ControlAccrualRepository accruals;

    public ControlFinanceExport(ControlPaymentRepository payments, ControlAccrualRepository accruals) {
        this.payments = payments;
        this.accruals = accruals;
    }

    @Transactional
    public Export export(Jwt actor, String kind, LocalDate from, LocalDate to) {
        Export out = rows(kind, from, to);
        payments.audit(actor, "finance.export", kind);
        return out;
    }

    private Export rows(String kind, LocalDate from, LocalDate to) {
        var range = FinanceQuery.Range.of(from, to);
        String stamp = (from == null ? "all" : from.toString()) + "_" + (to == null ? "all" : to.toString());
        List<List<Object>> rows = new ArrayList<>();
        switch (kind) {
            case "payments" -> {
                payments.export(range, EXPORT_MAX + 1).forEach(p -> rows.add(List.of(
                        p.createdAt(), p.orderNumber(), p.serviceTitle(), p.partnerName(), p.status(), p.provider(),
                        p.amountTenge(), p.commissionTenge(), p.refundedTenge(), p.currency(), p.intentId().toString(), p.mode(),
                        p.method() == null ? "" : p.method(), p.confirmedByRole() == null ? "" : p.confirmedByRole(),
                        p.confirmedAt() == null ? "" : p.confirmedAt())));
                return finish("payments-" + stamp, List.of("created_at", "order", "service", "partner", "status", "provider",
                        "amount_tenge", "commission_tenge", "refunded_tenge", "currency", "payment_id", "mode", "method",
                        "confirmed_by_role", "confirmed_at"), rows);
            }
            case "refunds" -> {
                accruals.exportRefunds(range, EXPORT_MAX + 1).forEach(x -> rows.add(List.of(
                        x.createdAt(), x.orderNumber(), x.serviceTitle(), x.partnerName(), x.amountTenge(),
                        x.actorName() == null ? (x.actorSubject() == null ? "" : x.actorSubject()) : x.actorName(),
                        x.reason() == null ? "" : x.reason(), x.intentId().toString())));
                return finish("refunds-" + stamp, List.of("created_at", "order", "service", "partner", "amount_tenge", "operator", "reason", "payment_id"), rows);
            }
            case "payouts" -> {
                accruals.exportPayouts(range, EXPORT_MAX + 1)
                        .forEach(x -> rows.add(List.of(x.partnerName(), x.payableTenge(), x.clawbackTenge(), x.netTenge(), x.legs(),
                                x.lastAt() == null ? "" : x.lastAt(), x.partnerId().toString())));
                return finish("payouts-" + stamp, List.of("partner", "payable_tenge", "clawback_tenge", "net_tenge", "legs", "last_leg_at", "partner_id"), rows);
            }
            default -> throw FinanceQuery.bad("kind must be payments, refunds or payouts");
        }
    }

    private static Export finish(String name, List<String> header, List<List<Object>> rows) {
        boolean truncated = rows.size() > EXPORT_MAX;
        return new Export(name + ".csv", header, truncated ? new ArrayList<>(rows.subList(0, EXPORT_MAX)) : rows, truncated);
    }
}
