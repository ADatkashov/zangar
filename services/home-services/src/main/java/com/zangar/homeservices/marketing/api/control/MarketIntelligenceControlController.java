package com.zangar.homeservices.marketing.api.control;

import com.zangar.homeservices.marketing.application.MarketModels.Competitor;
import com.zangar.homeservices.marketing.application.MarketModels.CompetitorInput;
import com.zangar.homeservices.marketing.application.MarketModels.MarketReport;
import com.zangar.homeservices.marketing.application.MarketModels.Observation;
import com.zangar.homeservices.marketing.application.MarketModels.ObservationFilter;
import com.zangar.homeservices.marketing.application.MarketModels.ObservationInput;
import com.zangar.homeservices.marketing.application.control.MarketIntelligenceService;
import com.zangar.homeservices.web.ControlPage;
import com.zangar.homeservices.web.ControlQuery;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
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
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Market intelligence: MARKETING_READ reads, MARKETING_WRITE edits. */
@RestController
@RequestMapping("/api/v1/control/marketing/market")
class MarketIntelligenceControlController {
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";
    private static final String DIRECTION = "home-services|beauty";

    record CompetitorBody(@NotBlank @Size(max = 120) String name, @Pattern(regexp = DIRECTION) String direction,
            @Size(max = 500) String websiteUrl, @Size(max = 500) String note, Boolean active) {
        CompetitorInput toInput() {
            return new CompetitorInput(name.strip(), direction, ControlQuery.blankToNull(websiteUrl),
                    ControlQuery.blankToNull(note), active == null || active);
        }
    }

    record ObservationBody(UUID competitorId,
            @NotBlank @Pattern(regexp = "feature|tariff|strategy|public_offer|market_fact|opportunity|recommendation") String category,
            @NotBlank @Pattern(regexp = "confirmed_fact|assumption|recommendation") String kind,
            @Pattern(regexp = "manual|ai") String origin,
            @Pattern(regexp = DIRECTION) String direction,
            @Pattern(regexp = "^[a-z][a-z-]{1,39}$") String city,
            @NotBlank @Size(max = 160) String title, @NotBlank @Size(max = 2000) String body,
            @Size(max = 500) String sourceUrl, LocalDate retrievedOn) {
        ObservationInput toInput() {
            return new ObservationInput(competitorId, category, kind, origin == null ? "manual" : origin, direction, city,
                    title.strip(), body.strip(), ControlQuery.blankToNull(sourceUrl), retrievedOn);
        }
    }

    private final MarketIntelligenceService market;

    MarketIntelligenceControlController(MarketIntelligenceService market) {
        this.market = market;
    }

    @GetMapping("/competitors")
    @PreAuthorize(MARKETING_READ)
    List<Competitor> competitors() {
        return market.competitors();
    }

    @PostMapping("/competitors")
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    Competitor createCompetitor(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody CompetitorBody body) {
        return market.createCompetitor(actor, body.toInput());
    }

    @PutMapping("/competitors/{id}")
    @PreAuthorize(MARKETING_WRITE)
    Competitor updateCompetitor(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody CompetitorBody body) {
        return market.updateCompetitor(actor, id, body.toInput());
    }

    @GetMapping("/observations")
    @PreAuthorize(MARKETING_READ)
    ControlPage<Observation> observations(@RequestParam(required = false) UUID competitorId,
            @RequestParam(required = false) String category, @RequestParam(required = false) String kind,
            @RequestParam(required = false) String direction,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(defaultValue = "false") boolean includeArchived,
            @RequestParam(defaultValue = "50") int limit, @RequestParam(defaultValue = "0") int offset) {
        return market.page(new ObservationFilter(competitorId, category, kind, direction, from, to, includeArchived), limit, offset);
    }

    @PostMapping("/observations")
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    Observation create(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody ObservationBody body) {
        return market.create(actor, body.toInput());
    }

    @PutMapping("/observations/{id}")
    @PreAuthorize(MARKETING_WRITE)
    Observation update(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ObservationBody body) {
        return market.update(actor, id, body.toInput());
    }

    @PostMapping("/observations/{id}/archive")
    @PreAuthorize(MARKETING_WRITE)
    Observation archive(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return market.archive(actor, id);
    }

    @GetMapping("/report")
    @PreAuthorize(MARKETING_READ)
    MarketReport report(@RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(required = false) String direction) {
        return market.report(from, to, direction);
    }
}
