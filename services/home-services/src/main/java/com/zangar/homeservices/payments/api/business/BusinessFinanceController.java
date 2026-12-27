package com.zangar.homeservices.payments.api.business;

import com.zangar.homeservices.payments.application.business.BusinessFinance;
import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.PartnerFinanceView;
import com.zangar.homeservices.payments.domain.FinanceStatement;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
class BusinessFinanceController {
    private final BusinessFinance finance;

    BusinessFinanceController(BusinessFinance finance) {
        this.finance = finance;
    }

    @GetMapping("/partner/finance/report")
    @PreAuthorize("hasAuthority('ROLE_business')")
    FinanceStatement.View ownReport(@AuthenticationPrincipal Jwt jwt, @RequestParam java.time.LocalDate from,
                                    @RequestParam java.time.LocalDate to) {
        return finance.report(jwt.getSubject(),from,to);
    }

    @GetMapping("/partner/finance/summary")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerFinanceView partnerFinance(@AuthenticationPrincipal Jwt jwt) {
        return finance.summary(jwt.getSubject());
    }
}
