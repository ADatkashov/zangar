package com.zangar.homeservices.catalog.api.shared;

import com.zangar.homeservices.catalog.application.DetailsViews.Details;
import com.zangar.homeservices.catalog.application.ServiceDetailsService;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** The "service details" screen. Public: a consumer token personalizes it. */
@RestController
@RequestMapping("/api/v1")
class ServiceDetailsController {
    private final ServiceDetailsService details;

    ServiceDetailsController(ServiceDetailsService details) {
        this.details = details;
    }

    @GetMapping("/me/catalog/services/{id}")
    @Transactional(readOnly = true)
    Details details(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                    @RequestParam(required = false) String city, @RequestParam(defaultValue = "ru") String lang) {
        return details.details(jwt == null ? "" : jwt.getSubject(), id, city, lang);
    }
}
