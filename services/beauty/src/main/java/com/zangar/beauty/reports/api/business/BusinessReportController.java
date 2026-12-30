package com.zangar.beauty.reports.api.business;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.reports.application.ReportService;
import com.zangar.beauty.reports.domain.FinanceReport;
import com.zangar.beauty.security.TenantAccess;
import java.time.LocalDate;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Routed(Routed.By.MEMBER)
public class BusinessReportController {
    private final ReportService reports;
    private final TenantAccess tenants;

    public BusinessReportController(ReportService reports, TenantAccess tenants) {
        this.reports = reports;
        this.tenants = tenants;
    }

    @GetMapping("/api/v1/partner/reports/finance")
    @PreAuthorize("hasAuthority('ROLE_business')")
    FinanceReport finance(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to) {
        return reports.finance(tenants.partnerOf(jwt).id(), from, to);
    }
}
