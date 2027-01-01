package com.zangar.homeservices.payments.api.business;

import com.zangar.homeservices.payments.application.business.BusinessPayments;
import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.MethodSetting;
import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.View;
import com.zangar.homeservices.payments.domain.DirectMethods;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
class BusinessPaymentSettingsController {

    record MethodInput(@NotNull @Pattern(regexp = DirectMethods.REGEX) String kind, @NotNull Boolean enabled,
                       @Size(max = 500) String instructions) {}

    record SettingsInput(@NotNull @Size(min = 1, max = 5) List<@NotNull @Valid MethodInput> methods) {}

    record CollectorInput(@NotNull Boolean canConfirm) {}

    private final BusinessPayments payments;

    BusinessPaymentSettingsController(BusinessPayments payments) {
        this.payments = payments;
    }

    @GetMapping("/partner/payment-settings")
    @PreAuthorize("hasAuthority('ROLE_business')")
    View settings(@AuthenticationPrincipal Jwt jwt) {
        return payments.settings(jwt.getSubject());
    }

    @PutMapping("/partner/payment-settings")
    @PreAuthorize("hasAuthority('ROLE_business')")
    View updateSettings(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody SettingsInput in) {
        return payments.updateSettings(jwt.getSubject(),
                in.methods().stream().map(m -> new MethodSetting(m.kind(), m.enabled(), m.instructions())).toList());
    }

    @PutMapping("/partner/payment-settings/collectors/{specialistId}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    View collector(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID specialistId, @Valid @RequestBody CollectorInput in) {
        return payments.collector(jwt.getSubject(), specialistId, in.canConfirm());
    }
}
