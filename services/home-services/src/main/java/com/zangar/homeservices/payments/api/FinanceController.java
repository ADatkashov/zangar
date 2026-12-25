package com.zangar.homeservices.payments.api;

import com.zangar.homeservices.payments.application.CommissionRules;
import com.zangar.homeservices.payments.application.FinanceReport;
import com.zangar.homeservices.payments.application.SettlementQueries;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
class FinanceController {
    private final SettlementQueries settlements;

    private final CommissionRules rules;
    private final FinanceReport reports;

    FinanceController(CommissionRules rules, FinanceReport reports, SettlementQueries settlements) {
        this.reports = reports;
        this.rules = rules;
        this.settlements = settlements;
    }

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

    @GetMapping("/partner/finance/summary")
    @PreAuthorize("hasAuthority('ROLE_business')")
    SettlementQueries.PartnerFinanceView partnerFinance(@AuthenticationPrincipal Jwt jwt) {
        return settlements.partnerFinance(jwt.getSubject());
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
}
