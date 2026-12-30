package com.zangar.homeservices.marketing.api.control;

import com.zangar.homeservices.marketing.application.BudgetModels.StopState;
import com.zangar.homeservices.marketing.application.control.EmergencyStopService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** The marketing Emergency Stop. Engaging is a budget right; releasing is the stronger spend confirmation right. */
@RestController
@RequestMapping("/api/v1/control/marketing/emergency-stop")
class EmergencyStopController {
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";
    private static final String MARKETING_BUDGET = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_BUDGET')";
    private static final String SPEND_CONFIRM = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_SPEND_CONFIRM')";

    record ReasonBody(@NotBlank @Size(max = 300) String reason) {}

    private final EmergencyStopService stop;

    EmergencyStopController(EmergencyStopService stop) {
        this.stop = stop;
    }

    @GetMapping
    @PreAuthorize(MARKETING_READ)
    StopState state() {
        return stop.state();
    }

    @PostMapping("/engage")
    @PreAuthorize(MARKETING_BUDGET)
    StopState engage(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody ReasonBody body) {
        return stop.engage(actor, body.reason());
    }

    @PostMapping("/release")
    @PreAuthorize(SPEND_CONFIRM)
    StopState release(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody ReasonBody body) {
        return stop.release(actor, body.reason());
    }
}
