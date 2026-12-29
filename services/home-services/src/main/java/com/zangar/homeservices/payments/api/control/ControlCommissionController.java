package com.zangar.homeservices.payments.api.control;

import com.zangar.homeservices.payments.application.FinanceReport;
import com.zangar.homeservices.payments.application.control.ControlCommissionRules;
import com.zangar.homeservices.payments.domain.CommissionRule;
import com.zangar.homeservices.payments.domain.FinanceStatement;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Platform revenue: the finance report and the commission rules that produce it. */
@RestController
@RequestMapping("/api/v1")
class ControlCommissionController {
    private static final String FINANCE_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'FINANCE_READ')";
    private static final String FINANCE_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'FINANCE_WRITE')";

    private final ControlCommissionRules rules;
    private final FinanceReport reports;

    ControlCommissionController(ControlCommissionRules rules, FinanceReport reports) {
        this.rules = rules;
        this.reports = reports;
    }

    @GetMapping("/control/payments/totals")
    @PreAuthorize(FINANCE_READ)
    FinanceStatement.Totals totals() {
        return reports.totals();
    }

    @GetMapping("/control/payments/report")
    @PreAuthorize(FINANCE_READ)
    FinanceStatement.View report(@RequestParam java.time.LocalDate from, @RequestParam java.time.LocalDate to,
                                 @RequestParam(required=false) UUID partnerId, @RequestParam(required=false) String city,
                                 @RequestParam(required=false) UUID categoryId, @RequestParam(required=false) String status) {
        return reports.report(from,to,partnerId,city,categoryId,status);
    }

    @GetMapping("/control/payments/rules")
    @PreAuthorize(FINANCE_READ)
    List<CommissionRule.Revision> rules() {
        return rules.history();
    }

    @PostMapping("/control/payments/rules")
    @PreAuthorize(FINANCE_WRITE)
    CommissionRule.Revision append(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody CommissionRule.Input input) {
        return rules.append(input, jwt);
    }
}
