package com.zangar.homeservices.booking.api.control;

import com.zangar.homeservices.booking.application.OrderPolicyService;
import com.zangar.homeservices.web.ControlAudit;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Control order settings (slot 110). Reading needs role control; changing is audited and limited to super_admin operators. */
@RestController
@RequestMapping("/api/v1/control/settings/orders")
class OrderPolicyController {
    record PolicyBody(@NotNull @Min(15) @Max(240) Integer decisionWindowMinutes,
                      @NotNull @Min(0) @Max(2880) Integer minLeadMinutes,
                      @NotNull @Min(0) Integer version) {}

    private final OrderPolicyService policy;
    private final JdbcClient jdbc;

    OrderPolicyController(OrderPolicyService policy, JdbcClient jdbc) {
        this.policy = policy;
        this.jdbc = jdbc;
    }

    @GetMapping
    @PreAuthorize("hasAuthority('ROLE_control')")
    OrderPolicyService.Policy get() {
        return policy.policy();
    }

    @PutMapping
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'ADMINS_MANAGE')")
    @Transactional
    OrderPolicyService.Policy put(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody PolicyBody body) {
        policy.update(actor.getSubject(), body.decisionWindowMinutes(), body.minLeadMinutes(), body.version());
        ControlAudit.record(jdbc, actor, OrderPolicyService.ACTION,
                "window=" + body.decisionWindowMinutes() + ";lead=" + body.minLeadMinutes());
        return policy.policy();
    }
}
