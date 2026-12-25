package com.zangar.homeservices.partners.application;

import com.zangar.homeservices.partners.domain.Membership;
import com.zangar.homeservices.partners.domain.PartnerPermissions;
import com.zangar.homeservices.partners.domain.PartnerRole;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.partners.infrastructure.PartnerMemberRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/**
 * Partner-side authorisation: resolves a token subject to (partner, role) and applies the ADR 015 matrix.
 * The tenant is always the caller's own partner, never request input.
 */
@Component
public class PartnerAccess {
    private final PartnerMemberRepository members;

    PartnerAccess(PartnerMemberRepository members) {
        this.members = members;
    }

    public static boolean allows(PartnerRole role, Permission permission) {
        return PartnerPermissions.allows(role, permission);
    }

    private static ApiException notAPartner() {
        return new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No partner account is linked");
    }

    private static ApiException insufficientRole() {
        return new ApiException(HttpStatus.FORBIDDEN, "insufficient_role", "Your role does not allow this");
    }

    /** The caller's membership, or 403 {@code not_a_partner}. */
    public Membership membership(String subject) {
        return members.membership(subject).orElseThrow(PartnerAccess::notAPartner);
    }

    /** The caller's membership when their role holds {@code permission}; 403 {@code not_a_partner} or {@code insufficient_role}. */
    public Membership permitted(String subject, Permission permission) {
        Membership m = membership(subject);
        if (!allows(m.role(), permission)) throw insufficientRole();
        return m;
    }

    /** The caller's partner when their role holds {@code permission}; 403 {@code not_a_partner} or {@code insufficient_role}. */
    public UUID require(String subject, Permission permission) {
        return permitted(subject, permission).partnerId();
    }

    /** The caller's partner regardless of role, or 403 {@code not_a_partner}. */
    public UUID linkedPartner(String subject) {
        return members.partnerOf(subject).orElseThrow(PartnerAccess::notAPartner);
    }

    /** The specialist a member account is linked to (ADR 015 scope for STAFF), if any. */
    public Optional<UUID> memberSpecialist(String subject) {
        return members.memberSpecialist(subject);
    }

    /** STAFF may call only assigned bookings (false); OWNER and MANAGER any (true); VIEWER 403 {@code insufficient_role}. */
    public static boolean callsAnyBooking(Membership m) {
        if (allows(m.role(), Permission.BOOKINGS_WRITE)) return true;
        if (!allows(m.role(), Permission.BOOKINGS_WRITE_ASSIGNED)) throw insufficientRole();
        return false;
    }

    /** Which bookings the caller's disputes view covers: {@code null} = the whole company, otherwise only that specialist's (STAFF; unlinked STAFF sees none). */
    public UUID readScope(String subject) {
        Membership m = membership(subject);
        if (allows(m.role(), Permission.BOOKINGS_READ_ALL)) return null;
        return memberSpecialist(subject).orElse(new UUID(0, 0));
    }
}
