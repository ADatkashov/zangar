package com.zangar.homeservices.analytics.api.control;

import com.zangar.homeservices.analytics.application.OverviewService;
import com.zangar.homeservices.analytics.application.ReportCsv;
import com.zangar.homeservices.analytics.application.ReportFilter;
import com.zangar.homeservices.analytics.application.ReportService;
import com.zangar.homeservices.analytics.application.ReportTemplateService;
import com.zangar.homeservices.analytics.application.RetentionService;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlAudit;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Control analytics: period overview (088-090, 094), conversion and retention (095) and reports with export and templates (096). Role control only. */
@RestController
@RequestMapping("/api/v1/control/analytics")
class AnalyticsController {
    record TemplateBody(@NotBlank @Size(max = 80) String name, @NotBlank String type, @NotNull @Valid ReportTemplateService.Params params) {}

    private final RetentionService retention;
    private final ReportService reports;
    private final OverviewService overviews;
    private final ReportTemplateService templates;
    private final JdbcClient jdbc;

    AnalyticsController(RetentionService retention, ReportService reports, ReportTemplateService templates, JdbcClient jdbc,
                        OverviewService overviews) {
        this.retention = retention;
        this.reports = reports;
        this.overviews = overviews;
        this.templates = templates;
        this.jdbc = jdbc;
    }

    @GetMapping("/retention")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'ANALYTICS_READ')")
    RetentionService.Retention retention(@RequestParam(required = false) OffsetDateTime from, @RequestParam(required = false) OffsetDateTime to) {
        OffsetDateTime end = to == null ? OffsetDateTime.now().plusDays(1) : to;
        return retention.retention(from == null ? end.minus(Duration.ofDays(30)) : from, end);
    }

    @GetMapping("/overview")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'ANALYTICS_READ')")
    OverviewService.Overview overview(@RequestParam OffsetDateTime from, @RequestParam OffsetDateTime to,
                                      @RequestParam(required = false) String city, @RequestParam(required = false) UUID categoryId) {
        return overviews.overview(ReportFilter.of("orders", from, to, null, city, categoryId, null, null, false));
    }

    @GetMapping("/reports/preview")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'ANALYTICS_READ')")
    ReportService.Preview preview(@RequestParam String type, @RequestParam OffsetDateTime from, @RequestParam OffsetDateTime to,
                                  @RequestParam(required = false) String group, @RequestParam(required = false) String city,
                                  @RequestParam(required = false) UUID categoryId, @RequestParam(required = false) UUID partnerId,
                                  @RequestParam(required = false) List<String> status, @RequestParam(defaultValue = "false") boolean paidOnly) {
        return reports.preview(ReportFilter.of(type, from, to, group, city, categoryId, partnerId, status, paidOnly));
    }

    @GetMapping("/reports/export")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'ANALYTICS_READ')")
    @Transactional
    ResponseEntity<byte[]> export(@AuthenticationPrincipal Jwt actor, @RequestParam String type, @RequestParam OffsetDateTime from,
                                  @RequestParam OffsetDateTime to, @RequestParam(required = false) String group,
                                  @RequestParam(required = false) String city, @RequestParam(required = false) UUID categoryId,
                                  @RequestParam(required = false) UUID partnerId, @RequestParam(required = false) List<String> status,
                                  @RequestParam(defaultValue = "false") boolean paidOnly, @RequestParam(defaultValue = "csv") String format) {
        if (!"csv".equals(format)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "unsupported_format", "Only csv export is available");
        }
        ReportService.Export out = reports.export(ReportFilter.of(type, from, to, group, city, categoryId, partnerId, status, paidOnly));
        ControlAudit.record(jdbc, actor, "analytics.report.export", type);
        return ResponseEntity.ok().contentType(new MediaType("text", "csv", java.nio.charset.StandardCharsets.UTF_8))
                .header("Content-Disposition", "attachment; filename=\"" + out.filename() + "\"")
                .header("X-Report-Rows", String.valueOf(out.rows().size()))
                .header("X-Report-Truncated", String.valueOf(out.truncated()))
                .header("Cache-Control", "no-store")
                .body(ReportCsv.render(out));
    }

    @GetMapping("/reports/templates")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'ANALYTICS_READ')")
    List<ReportTemplateService.Template> templates() {
        return templates.list();
    }

    @PostMapping("/reports/templates")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'ANALYTICS_READ')")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    ReportTemplateService.Template createTemplate(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody TemplateBody body) {
        ReportTemplateService.Template t = templates.create(actor.getSubject(), body.name(), body.type(), body.params());
        ControlAudit.record(jdbc, actor, "analytics.template.create", t.id());
        return t;
    }

    @DeleteMapping("/reports/templates/{id}")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'ANALYTICS_READ')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Transactional
    void deleteTemplate(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        templates.delete(id);
        ControlAudit.record(jdbc, actor, "analytics.template.delete", id);
    }
}
