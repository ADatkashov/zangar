package com.zangar.homeservices.realtime.domain;

import java.util.Set;
import java.util.UUID;

/**
 * What one signed-in session may be told, resolved on the server from its token and current memberships.
 *
 * @param partnerId    business app: the caller's company, or null
 * @param partnerWide  business app: the role reads every order of the company; otherwise only {@code specialistId}'s
 * @param specialistId pro app: the caller's specialist; business app: the specialist a STAFF member is linked to
 * @param permissions  control app: operator permissions held now
 */
public record Viewer(ClientApp app, String subject, UUID partnerId, boolean partnerWide, UUID specialistId,
                     Set<String> permissions) {
    /** Control events that every active operator may see. */
    public static final String ANY_OPERATOR = "ANY";

    public static Viewer client(String subject) { return new Viewer(ClientApp.CLIENT, subject, null, false, null, Set.of()); }

    public static Viewer pro(String subject, UUID specialistId) {
        return new Viewer(ClientApp.PRO, subject, null, false, specialistId, Set.of());
    }

    public static Viewer business(String subject, UUID partnerId, boolean wide, UUID specialistId) {
        return new Viewer(ClientApp.BUSINESS, subject, partnerId, wide, specialistId, Set.of());
    }

    public static Viewer control(String subject, Set<String> permissions) {
        return new Viewer(ClientApp.CONTROL, subject, null, false, null, Set.copyOf(permissions));
    }

    /** Deny by default: a session sees an event only through one of its own keys. */
    public boolean sees(RealtimeEvent event) {
        var r = event.routing();
        if (app != ClientApp.CONTROL && subject.equals(r.directSubject()) && r.directApps() != null
                && ("," + r.directApps() + ",").contains("," + app.code() + ",")) return true;
        return switch (app) {
            case CLIENT -> subject.equals(r.clientSubject());
            case BUSINESS -> partnerId != null && partnerId.equals(r.partnerId()) && (partnerWide || isMine(r));
            case PRO -> !"location".equals(event.topic()) && isMine(r);
            // No permission at all means no active operator assignment: such a session is told nothing.
            case CONTROL -> !permissions.isEmpty() && r.controlPermission() != null
                    && (ANY_OPERATOR.equals(r.controlPermission()) || permissions.contains(r.controlPermission()));
        };
    }

    private boolean isMine(RealtimeEvent.Routing r) {
        return specialistId != null
                && (specialistId.equals(r.specialistId()) || specialistId.equals(r.formerSpecialistId()));
    }
}
