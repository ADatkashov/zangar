package com.zangar.homeservices.partners.application;

import com.zangar.homeservices.partners.domain.PartnerRole;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.web.ApiException;
import java.util.EnumSet;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import static com.zangar.homeservices.partners.domain.Permission.*;

/**
 * Resolves (subject) -> (partner, role) from {@code partner_member} and decides permissions by the ADR 015 matrix.
 * Default deny: a permission not listed for a role is refused. The tenant is always the caller's own partner.
 */
public final class PartnerAccess {
    private PartnerAccess() {}

    public record Membership(UUID partnerId, PartnerRole role) {}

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

    /** The caller's membership, or 403 {@code not_a_partner}. */
    public static Membership membership(JdbcClient jdbc, String subject) {
        return jdbc.sql("SELECT partner_id, role FROM partner_member WHERE subject = :s").param("s", subject)
                .query((rs, n) -> new Membership(rs.getObject("partner_id", UUID.class), PartnerRole.valueOf(rs.getString("role"))))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked"));
    }

    /** The caller's partner when their role holds {@code permission}; 403 {@code not_a_partner} or {@code insufficient_role}. */
    public static UUID require(JdbcClient jdbc, String subject, Permission permission) {
        Membership m = membership(jdbc, subject);
        if (!allows(m.role(), permission)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "insufficient_role", "Your role does not allow this");
        }
        return m.partnerId();
    }

    /** STAFF may call only assigned bookings (false); OWNER and MANAGER any (true); VIEWER 403 {@code insufficient_role}. */
    public static boolean callsAnyBooking(Membership m) {
        if (allows(m.role(), BOOKINGS_WRITE)) {
            return true;
        }
        if (!allows(m.role(), BOOKINGS_WRITE_ASSIGNED)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "insufficient_role", "Your role does not allow this");
        }
        return false;
    }
}
