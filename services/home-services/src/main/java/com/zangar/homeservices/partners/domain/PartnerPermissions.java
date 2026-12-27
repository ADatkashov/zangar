package com.zangar.homeservices.partners.domain;


import static com.zangar.homeservices.partners.domain.Permission.*;

import java.util.EnumSet;
import java.util.Map;
import java.util.Set;

/** The ADR 015 role matrix. Default deny: a permission not listed for a role is refused. */
public final class PartnerPermissions {
    private PartnerPermissions() {}

    private static final Map<PartnerRole, Set<Permission>> MATRIX = Map.of(
            PartnerRole.OWNER, EnumSet.allOf(Permission.class),
            PartnerRole.MANAGER, EnumSet.of(OFFERS_READ, OFFERS_WRITE, SCHEDULE_READ, SCHEDULE_WRITE, SCHEDULE_WRITE_OWN,
                    BOOKINGS_READ, BOOKINGS_READ_ALL, BOOKINGS_WRITE, BOOKINGS_WRITE_ASSIGNED, BOOKINGS_COMPLETE, DISPUTES_READ, DISPUTES_WRITE,
                    FINANCE_READ, PAYMENTS_CONFIRM, MEMBERS_INVITE_LOW, PROFILE_READ),
            PartnerRole.STAFF, EnumSet.of(OFFERS_READ, SCHEDULE_READ, SCHEDULE_WRITE_OWN, BOOKINGS_READ,
                    BOOKINGS_WRITE_ASSIGNED, DISPUTES_READ),
            PartnerRole.VIEWER, EnumSet.of(OFFERS_READ, SCHEDULE_READ, BOOKINGS_READ, BOOKINGS_READ_ALL, DISPUTES_READ));

    public static boolean allows(PartnerRole role, Permission permission) {
        return role != null && permission != null && MATRIX.getOrDefault(role, Set.of()).contains(permission);
    }
}
