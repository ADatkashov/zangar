package com.zangar.homeservices.marketing.api.control;

import com.zangar.homeservices.marketing.application.ContentModels.ContentEvent;
import com.zangar.homeservices.marketing.application.ContentModels.ContentFilter;
import com.zangar.homeservices.marketing.application.ContentModels.ContentInput;
import com.zangar.homeservices.marketing.application.ContentModels.ContentItem;
import com.zangar.homeservices.marketing.application.ContentModels.ContentVersion;
import com.zangar.homeservices.marketing.application.ContentModels.Variants;
import com.zangar.homeservices.marketing.application.control.ContentLibraryService;
import com.zangar.homeservices.marketing.domain.ContentRules;
import com.zangar.homeservices.marketing.domain.ContentRules.Action;
import com.zangar.homeservices.marketing.domain.ContentRules.Variant;
import com.zangar.homeservices.web.ControlPage;
import com.zangar.homeservices.web.ControlQuery;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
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

/**
 * The marketing content library (Control only). MARKETING_READ reads, MARKETING_WRITE writes, MARKETING_APPROVE decides.
 * No endpoint publishes or sends anything.
 */
@RestController
@RequestMapping("/api/v1/control/marketing/content")
class ContentControlController {
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";
    private static final String MARKETING_APPROVE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_APPROVE')";
    private static final String CITY = "^[a-z][a-z-]{1,39}$";
    private static final String SERVICE = "^[a-z][a-z0-9_-]{1,39}$";

    record VariantBody(@NotBlank @Size(max = ContentRules.MAX_TITLE) String title,
            @NotBlank @Size(max = ContentRules.MAX_BODY) String body, @Size(max = ContentRules.MAX_KEYWORDS) String keywords) {
        Variant toVariant() {
            return new Variant(title.strip(), body.strip(), ControlQuery.blankToNull(keywords));
        }
    }

    record VariantsBody(@Valid VariantBody ru, @Valid VariantBody kk, @Valid VariantBody en) {
        Variants toVariants() {
            return new Variants(of(ru), of(kk), of(en));
        }

        private static Variant of(VariantBody b) {
            return b == null ? null : b.toVariant();
        }
    }

    /** {@code type} is used on creation; {@code expectedVersion} on an edit. */
    record ContentBody(@Pattern(regexp = ContentRules.TYPES) String type, @Min(1) Integer expectedVersion,
            @NotBlank @Size(max = 120) String name, @NotNull @Valid VariantsBody variants,
            @Size(max = 20) List<@Pattern(regexp = CITY) String> cities,
            @Size(max = 20) List<@Pattern(regexp = SERVICE) String> services, UUID campaignId) {
        ContentInput toInput() {
            return new ContentInput(name.strip(), variants.toVariants(), distinct(cities), distinct(services), campaignId);
        }

        private static List<String> distinct(List<String> values) {
            return values == null ? List.of() : values.stream().distinct().toList();
        }
    }

    record VersionBody(@NotNull @Min(1) Integer version) {}

    record DecisionBody(@NotNull @Min(1) Integer version, @Size(max = 300) String note) {}

    record ScheduleBody(@NotNull @Min(1) Integer version, @NotNull LocalDate date) {}

    private final ContentLibraryService library;

    ContentControlController(ContentLibraryService library) {
        this.library = library;
    }

    @GetMapping
    @PreAuthorize(MARKETING_READ)
    ControlPage<ContentItem> list(@RequestParam(required = false) String type, @RequestParam(required = false) String status,
            @RequestParam(required = false) String city, @RequestParam(required = false) String service,
            @RequestParam(required = false) UUID campaignId,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate scheduledFrom,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate scheduledTo,
            @RequestParam(defaultValue = "50") int limit, @RequestParam(defaultValue = "0") int offset) {
        known(type, ContentRules.TYPES);
        known(status, ContentRules.STATUSES);
        return library.page(new ContentFilter(type, status, city, service, campaignId, scheduledFrom, scheduledTo), limit, offset);
    }

    @PostMapping
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    ContentItem create(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody ContentBody body) {
        if (body.type() == null) throw ControlQuery.invalid("type is required");
        return library.create(actor, body.type(), body.toInput());
    }

    @GetMapping("/{id}")
    @PreAuthorize(MARKETING_READ)
    ContentItem get(@PathVariable UUID id) {
        return library.get(id);
    }

    @PutMapping("/{id}")
    @PreAuthorize(MARKETING_WRITE)
    ContentItem edit(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ContentBody body) {
        if (body.expectedVersion() == null) throw ControlQuery.invalid("expectedVersion is required");
        return library.edit(actor, id, body.expectedVersion(), body.toInput());
    }

    @GetMapping("/{id}/versions")
    @PreAuthorize(MARKETING_READ)
    ControlPage<ContentVersion> versions(@PathVariable UUID id, @RequestParam(defaultValue = "20") int limit,
            @RequestParam(defaultValue = "0") int offset) {
        return library.versions(id, limit, offset);
    }

    @GetMapping("/{id}/history")
    @PreAuthorize(MARKETING_READ)
    ControlPage<ContentEvent> history(@PathVariable UUID id, @RequestParam(defaultValue = "50") int limit,
            @RequestParam(defaultValue = "0") int offset) {
        return library.history(id, limit, offset);
    }

    @PostMapping("/{id}/submit")
    @PreAuthorize(MARKETING_WRITE)
    ContentItem submit(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody VersionBody body) {
        return library.submit(actor, id, body.version());
    }

    @PostMapping("/{id}/approve")
    @PreAuthorize(MARKETING_APPROVE)
    ContentItem approve(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody DecisionBody body) {
        return library.decide(actor, id, body.version(), Action.APPROVE, ControlQuery.blankToNull(body.note()));
    }

    @PostMapping("/{id}/reject")
    @PreAuthorize(MARKETING_APPROVE)
    ContentItem reject(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody DecisionBody body) {
        return library.decide(actor, id, body.version(), Action.REJECT, ControlQuery.blankToNull(body.note()));
    }

    @PostMapping("/{id}/schedule")
    @PreAuthorize(MARKETING_WRITE)
    ContentItem schedule(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ScheduleBody body) {
        return library.schedule(actor, id, body.version(), body.date());
    }

    @PostMapping("/{id}/unschedule")
    @PreAuthorize(MARKETING_WRITE)
    ContentItem unschedule(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return library.withdraw(actor, id, Action.UNSCHEDULE);
    }

    @PostMapping("/{id}/archive")
    @PreAuthorize(MARKETING_WRITE)
    ContentItem archive(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return library.withdraw(actor, id, Action.ARCHIVE);
    }

    private static void known(String value, String allowed) {
        if (value != null && !value.matches(allowed)) throw ControlQuery.invalid("Unknown filter value");
    }
}
