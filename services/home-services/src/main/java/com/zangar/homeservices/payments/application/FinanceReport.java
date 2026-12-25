package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.domain.FinanceStatement;
import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.payments.infrastructure.CommissionRuleRepository;
import com.zangar.homeservices.payments.infrastructure.FinanceReportRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/** The finance report, platform-wide for Control or for one company (the caller decides which). */
@Service
public class FinanceReport {
    private final FinanceReportRepository reports;
    private final CommissionRuleRepository rules;
    private final PaymentModes modes;
    private final int fallback;

    public FinanceReport(FinanceReportRepository reports, CommissionRuleRepository rules, PaymentModes modes,
                         @Value("${zangar.payments.commission-bps:0}") int fallback) {
        this.reports = reports;
        this.rules = rules;
        this.modes = modes;
        this.fallback = fallback;
    }

    public FinanceStatement.Totals totals() {
        var online = reports.onlineTotals();
        var direct = reports.directTotals();
        return online.plusDirect(direct.receivedTenge(), direct.returnedTenge());
    }

    public FinanceStatement.View report(LocalDate from, LocalDate to, UUID partner, String city, UUID category, String status) {
        if (to.isBefore(from) || to.toEpochDay()-from.toEpochDay() > 365)
            throw new ApiException(HttpStatus.BAD_REQUEST,"validation_failed","Choose 1 to 366 days");
        var online = reports.onlineRows(from, to, partner, city, category, status);
        var direct = reports.directRows(from, to, partner, city, category, status);
        return FinanceStatement.of(online, direct,
                partner == null || modes.direct() ? List.of() : rules.terms(partner,fallback));
    }
}
