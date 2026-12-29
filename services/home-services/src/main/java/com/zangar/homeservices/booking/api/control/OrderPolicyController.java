package com.zangar.homeservices.booking.api.control;

import com.zangar.homeservices.booking.application.OrderPolicyService;
import com.zangar.homeservices.booking.application.PolicyViews.Policy;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Control order settings (slot 110). Reading needs role control; changing is audited and limited to super_admin operators. */
@RestController
@RequestMapping("/api/v1/control/settings/orders")
class OrderPolicyController {
    private static final String ORDERS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    record PolicyBody(@NotNull @Min(15) @Max(240) Integer decisionWindowMinutes,
                      @NotNull @Min(0) @Max(2880) Integer minLeadMinutes,
                      @NotNull @Min(0) Integer version) {}

    private final OrderPolicyService policy;

    OrderPolicyController(OrderPolicyService policy) {
        this.policy = policy;
    }

    @GetMapping
    @PreAuthorize(ORDERS_READ)
    Policy get() {
        return policy.policy();
    }

    @PutMapping
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'ADMINS_MANAGE')")
    Policy put(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody PolicyBody body) {
        return policy.change(actor, body.decisionWindowMinutes(), body.minLeadMinutes(), body.version());
    }
}
