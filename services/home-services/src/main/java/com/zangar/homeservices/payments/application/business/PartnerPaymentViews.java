package com.zangar.homeservices.payments.application.business;

import com.zangar.homeservices.payments.application.DirectPaymentViews.ReturnView;
import com.zangar.homeservices.payments.application.IntentView;
import java.util.List;
import java.util.UUID;

/** What the business app reads about payments and payment settings. */
public final class PartnerPaymentViews {
    private PartnerPaymentViews() {}

    public record PartnerItem(IntentView payment, String serviceTitle, List<ReturnView> returns) {}

    public record PartnerPage(long total, long awaitingConfirmation, long receivedTenge, long returnedTenge, long commissionTenge,
                       List<PartnerItem> items) {}

    public record MethodSetting(String kind, boolean enabled, String instructions) {}

    public record Collector(UUID specialistId, String name, boolean linked, boolean canConfirm) {}

    public record View(String mode, int commissionBps, boolean canEdit, List<MethodSetting> methods, List<Collector> collectors) {}

    /**
     * Partner finance summary over the settlement ledger the service itself wrote: payable legs minus
     * clawback legs (refunds). "Today" is the Asia/Almaty calendar day of the leg (the business timezone
     * the slot grid already uses). Simulated accounting only until a real PSP settles for real (see
     * PAYMENTS.md); the amounts are always sums over stored legs, never client-supplied.
     */
    public record PartnerFinanceView(String currency, long todayRevenueTenge, long totalPayableTenge,
                                     long succeededPayments, long refundedTenge, Long todayAverageTenge) {}
}
