package com.zangar.homeservices.marketing.api.control;

import com.zangar.homeservices.marketing.application.DeepLinkModels.LinkInput;
import com.zangar.homeservices.marketing.application.DeepLinkModels.LinkView;
import com.zangar.homeservices.marketing.application.DeepLinkModels.Links;
import com.zangar.homeservices.marketing.application.DeepLinkModels.Utm;
import com.zangar.homeservices.marketing.application.DeepLinkService;
import com.zangar.homeservices.web.ControlQuery;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** The deep link registry in Control: MARKETING_READ lists, MARKETING_WRITE creates and deactivates. */
@RestController
@RequestMapping("/api/v1/control/marketing/deep-links")
class DeepLinkControlController {
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";
    private static final String SLUG = "^[a-z0-9][a-z0-9_-]{0,39}$";

    record LinkBody(@NotBlank @Pattern(regexp = "^[a-z0-9][a-z0-9-]{2,39}$") String code,
            @NotNull @Pattern(regexp = "home|category|service|promo|partner_signup") String target,
            @Pattern(regexp = "^[A-Za-z0-9_-]{1,64}$") String targetRef,
            @NotBlank @Pattern(regexp = "^[a-z][a-z_]{1,39}$") String vertical,
            @Pattern(regexp = "^[a-z][a-z-]{1,39}$") String city, UUID campaignId,
            @NotBlank @Pattern(regexp = SLUG) String utmSource, @NotBlank @Pattern(regexp = SLUG) String utmMedium,
            @Pattern(regexp = SLUG) String utmCampaign, @Pattern(regexp = SLUG) String utmContent, OffsetDateTime expiresAt) {
        LinkInput toInput() {
            return new LinkInput(code, target, ControlQuery.blankToNull(targetRef), vertical, ControlQuery.blankToNull(city), campaignId,
                    new Utm(utmSource, utmMedium, ControlQuery.blankToNull(utmCampaign), ControlQuery.blankToNull(utmContent)), expiresAt);
        }
    }

    private final DeepLinkService links;

    DeepLinkControlController(DeepLinkService links) {
        this.links = links;
    }

    @GetMapping
    @PreAuthorize(MARKETING_READ)
    Links list() {
        return links.list();
    }

    @PostMapping
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    LinkView create(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody LinkBody body) {
        return links.create(actor, body.toInput());
    }

    @PostMapping("/{code}/deactivate")
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void deactivate(@AuthenticationPrincipal Jwt actor, @PathVariable String code) {
        links.deactivate(actor, code);
    }
}
