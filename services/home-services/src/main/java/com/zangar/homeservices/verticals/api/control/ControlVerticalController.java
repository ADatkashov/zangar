package com.zangar.homeservices.verticals.api.control;

import com.zangar.homeservices.verticals.application.VerticalService;
import com.zangar.homeservices.verticals.application.VerticalViews.VerticalInput;
import com.zangar.homeservices.verticals.application.VerticalViews.VerticalList;
import com.zangar.homeservices.verticals.application.VerticalViews.VerticalSettings;
import jakarta.validation.Valid;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control's management of the verticals. Changes need the catalog permission, like the Home screen. */
@RestController
@RequestMapping("/api/v1/control/verticals")
class ControlVerticalController {
    private final VerticalService verticals;

    ControlVerticalController(VerticalService verticals) {
        this.verticals = verticals;
    }

    @GetMapping
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')")
    VerticalList list() { return verticals.settings(); }

    @PutMapping("/{code}")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')")
    VerticalSettings save(@AuthenticationPrincipal Jwt actor, @PathVariable String code, @Valid @RequestBody VerticalInput in) {
        return verticals.save(actor, code, in);
    }
}
