package com.zangar.beauty.oversight.application;

import com.zangar.beauty.appointment.application.SlotsService;
import com.zangar.beauty.operators.application.ControlAuditLog;
import com.zangar.beauty.oversight.domain.ModerationTarget;
import com.zangar.beauty.oversight.infrastructure.ModerationRepository;
import com.zangar.beauty.web.ApiException;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Suspend and restore. Idempotent: an unchanged state writes no audit row. */
@Service
public class ModerationService {
    private final ModerationRepository moderation;
    private final SlotsService slots;
    private final ControlAuditLog audit;

    ModerationService(ModerationRepository moderation, SlotsService slots, ControlAuditLog audit) {
        this.moderation = moderation;
        this.slots = slots;
        this.audit = audit;
    }

    @Transactional
    public void suspend(Jwt actor, ModerationTarget target, UUID id, String reason) {
        apply(actor, target, id, true, reason.strip());
    }

    @Transactional
    public void restore(Jwt actor, ModerationTarget target, UUID id, String reason) {
        apply(actor, target, id, false, reason);
    }

    private void apply(Jwt actor, ModerationTarget target, UUID id, boolean suspended, String reason) {
        UUID salon = moderation.salonOf(target, id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND,
                target.code() + "_not_found", "Nothing to moderate with this identifier"));
        slots.lockSalon(salon); // bookings of this salon wait, then see the new state
        if (moderation.setSuspended(target, id, suspended, suspended ? reason : null)) {
            audit.record(actor, target.code() + (suspended ? ".suspended" : ".restored"), target.code(), id,
                    Map.of("suspended", !suspended), Map.of("suspended", suspended), reason);
        }
    }
}
