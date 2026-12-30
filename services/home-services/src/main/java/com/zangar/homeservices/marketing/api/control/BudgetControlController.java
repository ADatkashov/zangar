package com.zangar.homeservices.marketing.api.control;

import com.zangar.homeservices.marketing.application.BudgetModels.BudgetInput;
import com.zangar.homeservices.marketing.application.BudgetModels.BudgetReport;
import com.zangar.homeservices.marketing.application.BudgetModels.GateStatus;
import com.zangar.homeservices.marketing.application.BudgetModels.JournalEntry;
import com.zangar.homeservices.marketing.application.BudgetModels.SpendEntry;
import com.zangar.homeservices.marketing.application.BudgetModels.SpendInput;
import com.zangar.homeservices.marketing.application.CalendarModels.Calendar;
import com.zangar.homeservices.marketing.application.control.BudgetAdminService;
import com.zangar.homeservices.marketing.application.control.MarketingCalendarService;
import com.zangar.homeservices.marketing.application.control.SpendAdminService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Budgets, real spend, owner spend confirmation and the marketing calendar for ZANGAR Control. */
@RestController
@RequestMapping("/api/v1/control/marketing")
class BudgetControlController {
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";
    private static final String MARKETING_BUDGET = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_BUDGET')";
    private static final String SPEND_CONFIRM = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_SPEND_CONFIRM')";
    /** Far above any real budget and low enough that sums and percentages cannot overflow. */
    private static final long MAX_TENGE = 1_000_000_000_000L;
    private static final String SLUG = "^[a-z][a-z-]{1,39}$";

    record BudgetBody(@NotBlank String scope, @Size(max = 40) String key, @NotBlank String month,
                      @NotNull @Min(0) @Max(MAX_TENGE) Long amountTenge, @Size(max = 300) String note) {}

    record SpendBody(LocalDate spentOn, @NotNull @Min(-MAX_TENGE) @Max(MAX_TENGE) Long amountTenge, String channel, UUID campaignId,
                     @Pattern(regexp = SLUG) String city, @Pattern(regexp = SLUG) String service, @NotBlank @Size(min = 3, max = 300) String sourceNote,
                     @NotBlank @Size(min = 8, max = 100) String idempotencyKey, Long correctsId) {}

    record ConfirmBody(@NotNull @Min(1) @Max(MAX_TENGE) Long amountTenge, @Size(max = 300) String note) {}

    private final BudgetAdminService budgets;
    private final SpendAdminService spend;
    private final MarketingCalendarService calendar;

    BudgetControlController(BudgetAdminService budgets, SpendAdminService spend, MarketingCalendarService calendar) {
        this.budgets = budgets;
        this.spend = spend;
        this.calendar = calendar;
    }

    @GetMapping("/budgets")
    @PreAuthorize(MARKETING_READ)
    BudgetReport budgets(@RequestParam(required = false) String month) {
        return budgets.report(month);
    }

    @PutMapping("/budgets")
    @PreAuthorize(MARKETING_BUDGET)
    BudgetReport setBudget(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody BudgetBody body) {
        return budgets.set(actor, new BudgetInput(body.scope(), body.key(), body.month(), body.amountTenge(), body.note()));
    }

    @GetMapping("/budgets/journal")
    @PreAuthorize(MARKETING_READ)
    List<JournalEntry> journal() {
        return budgets.journal();
    }

    @GetMapping("/spend")
    @PreAuthorize(MARKETING_READ)
    List<SpendEntry> spend(@RequestParam(required = false) String month) {
        return spend.list(month);
    }

    @PostMapping("/spend")
    @PreAuthorize(MARKETING_BUDGET)
    SpendEntry recordSpend(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody SpendBody b) {
        return spend.record(actor, new SpendInput(b.spentOn(), b.amountTenge(), b.channel(), b.campaignId(), b.city(), b.service(),
                b.sourceNote(), b.idempotencyKey(), b.correctsId()));
    }

    @GetMapping("/campaigns/{id}/spend-gate")
    @PreAuthorize(MARKETING_READ)
    GateStatus spendGate(@PathVariable UUID id) {
        return spend.gateStatus(id);
    }

    @PostMapping("/campaigns/{id}/spend-confirmation")
    @PreAuthorize(SPEND_CONFIRM)
    GateStatus confirmSpend(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ConfirmBody body) {
        return spend.confirm(actor, id, body.amountTenge(), body.note());
    }

    @GetMapping("/calendar")
    @PreAuthorize(MARKETING_READ)
    Calendar calendar(@RequestParam OffsetDateTime from, @RequestParam OffsetDateTime to) {
        return calendar.calendar(from, to);
    }
}
