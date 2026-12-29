package com.zangar.beauty.oversight.api.control;

import com.zangar.beauty.shared.Merged;
import java.util.function.Function;
import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.oversight.application.OversightService;
import com.zangar.beauty.oversight.domain.ControlPartner;
import com.zangar.beauty.oversight.domain.ControlPartnerDetail;
import com.zangar.beauty.oversight.domain.ControlSummary;
import com.zangar.beauty.web.PageQuery;
import com.zangar.beauty.web.PageResult;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Salon directory, partner detail and dashboard figures. */
@RestController
@Routed(Routed.By.IN_HANDLER)
public class ControlDirectoryController {
    private static final String READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    private final Shards shards;
    private final OversightService oversight;

    public ControlDirectoryController(OversightService oversight, Shards shards) { this.shards = shards; this.oversight = oversight; }

    @GetMapping("/api/v1/control/partners")
    @PreAuthorize(READ)
    PageResult<ControlPartner> partners(
            @RequestParam(required = false) String city,
            @RequestParam(required = false) Boolean suspended,
            @RequestParam(defaultValue = "") String query,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        var requested = new PageQuery(page, size);
        Function<PageQuery, PageResult<ControlPartner>> read =
                p -> oversight.partners(city, suspended, query.strip(), p);
        if (city != null) {
            return shards.city(city, () -> read.apply(requested));
        }
        return Merged.page(shards, requested,
                Merged.byText(shards, ControlPartner::name, p -> p.id().toString()), read);
    }

    @GetMapping("/api/v1/control/partners/{id}")
    @Routed(Routed.By.SALON)
    @PreAuthorize(READ)
    ControlPartnerDetail partner(@PathVariable UUID id) {
        return oversight.partner(id);
    }

    @GetMapping("/api/v1/control/summary")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'ANALYTICS_READ')")
    ControlSummary summary(
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(required = false) String city) {
        if (city != null) {
            return shards.city(city, () -> oversight.summary(from, to, city));
        }
        return ControlSummary.total(shards.each(() -> oversight.summary(from, to, null)));
    }
}
