package com.zangar.beauty.shared;

import java.time.Instant;
import java.util.UUID;

/**
 * Changes this service reports to platform-core (ADR-025). Every method runs in the caller's transaction, after the
 * change, and reports the row as it now is. There is an implementation only while the channel is switched on.
 */
public interface GlobalEvents {
    void operatorChanged(String subject);

    /** A registration that no longer exists is reported as removed. */
    void deviceChanged(String app, UUID installationId);

    void preferenceChanged(String subject, String app);

    void partnerChanged(UUID partnerId);

    /** A row of the Control audit log, for the central security audit. A failure never undoes the action. */
    void controlAction(long auditId, Instant at, String actor, String action, String targetType, String targetId);
}
