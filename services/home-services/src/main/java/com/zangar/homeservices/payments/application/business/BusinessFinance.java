package com.zangar.homeservices.payments.application.business;

import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.payments.application.FinanceReport;
import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.PartnerFinanceView;
import com.zangar.homeservices.payments.domain.FinanceStatement;
import com.zangar.homeservices.payments.infrastructure.PaymentAccessRepository;
import com.zangar.homeservices.payments.infrastructure.SettlementQueryRepository;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The finance figures of the caller's own company. */
@Service
public class BusinessFinance {
    private final PaymentAccessRepository access;
    private final PartnerAccess partners;
    private final FinanceReport reports;
    private final SettlementQueryRepository settlements;

    public BusinessFinance(PaymentAccessRepository access, PartnerAccess partners, FinanceReport reports, SettlementQueryRepository settlements) {
        this.access = access;
        this.partners = partners;
        this.reports = reports;
        this.settlements = settlements;
    }

    @Transactional(readOnly = true)
    public FinanceStatement.View report(String subject, LocalDate from, LocalDate to) {
        UUID partner = partners.require(subject, Permission.FINANCE_READ);
        return reports.report(from,to,partner,null,null,null);
    }

    @Transactional(readOnly = true)
    public PartnerFinanceView summary(String subject) {
        return settlements.partnerFinance(partners.require(subject, Permission.FINANCE_READ));
    }
}
