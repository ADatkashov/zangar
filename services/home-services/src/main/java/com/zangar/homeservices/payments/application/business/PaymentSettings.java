package com.zangar.homeservices.payments.application.business;

import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.MethodSetting;
import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.View;
import com.zangar.homeservices.payments.domain.DirectMethods;
import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.payments.infrastructure.PaymentSettingsRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Which methods a business accepts and which specialists may confirm receipt. Every change is audited. */
@Service
public class PaymentSettings {
    private final PaymentSettingsRepository settings;
    private final PaymentModes modes;

    public PaymentSettings(PaymentSettingsRepository settings, PaymentModes modes) {
        this.settings = settings;
        this.modes = modes;
    }

    @Transactional(readOnly = true)
    public View view(UUID partner, boolean canEdit) {
        var enabled = settings.enabledMethods(partner);
        var stored = settings.storedMethods(partner);
        var methods = DirectMethods.KINDS.stream().map(kind -> stored.stream().filter(m -> m.kind().equals(kind)).findFirst()
                .orElseGet(() -> new MethodSetting(kind, enabled.stream().anyMatch(m -> m.kind().equals(kind)), null))).toList();
        var collectors = settings.collectors(partner);
        // Direct payments never carry a commission, whatever rules or rates are configured.
        return new View(modes.mode(), 0, canEdit, methods, collectors);
    }

    @Transactional
    public View update(UUID partner, String actor, List<MethodSetting> methods) {
        if (methods.stream().map(MethodSetting::kind).distinct().count() != methods.size()
                || methods.stream().anyMatch(m -> !DirectMethods.KINDS.contains(m.kind()))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Unknown or repeated payment method");
        }
        settings.lockPartner(partner);
        var current = view(partner, true).methods();
        var merged = current.stream().map(old -> methods.stream().filter(m -> m.kind().equals(old.kind())).findFirst().orElse(old)).toList();
        if (merged.stream().noneMatch(MethodSetting::enabled)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Keep at least one payment method");
        }
        for (MethodSetting m : merged) {
            String instructions = m.instructions() == null || m.instructions().isBlank() ? null : m.instructions().strip();
            settings.saveMethod(partner, actor, m.kind(), m.enabled(), instructions);
        }
        settings.audit(partner, actor, "methods_changed",
                merged.stream().filter(MethodSetting::enabled).map(MethodSetting::kind).collect(Collectors.joining(",")));
        return view(partner, true);
    }

    @Transactional
    public View collector(UUID partner, String actor, UUID specialist, boolean canConfirm) {
        settings.lockSpecialist(partner, specialist);
        int changed = settings.setCollector(partner, actor, specialist, canConfirm);
        if (changed > 0) settings.audit(partner, actor, canConfirm ? "collector_granted" : "collector_revoked", specialist.toString());
        return view(partner, true);
    }
}
