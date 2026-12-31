package com.zangar.homeservices.partners.application;

import com.zangar.homeservices.shared.GlobalSync;
import com.zangar.homeservices.account.domain.IdentityAdminClient;
import com.zangar.homeservices.partners.application.PartnerDtos.InviteView;
import com.zangar.homeservices.partners.domain.Membership;
import com.zangar.homeservices.partners.domain.PartnerRole;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.partners.infrastructure.PartnerAuditRepository;
import com.zangar.homeservices.partners.infrastructure.PartnerInvitationRepository;
import com.zangar.homeservices.partners.infrastructure.PartnerMemberRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * ADR 015 step 4: invitations into a business. An OWNER may invite any role except OWNER; a MANAGER only STAFF and VIEWER.
 * The invitee proves the number through the normal phone sign-in; acceptance reads the verified phone from Identity,
 * never from the request. Delivery is out of band for now (no SMS is sent): the response says {@code delivery: "not_sent"}.
 */
@Service
public class PartnerInvitationService {
    static final Duration WINDOW = Duration.ofDays(7);
    private final PartnerAccess access;
    private final PartnerInvitationRepository invites;
    private final PartnerMemberRepository members;
    private final PartnerAuditRepository audit;
    private final Clock clock;
    private final IdentityAdminClient identities;
    private final TransactionTemplate tx;

    private final GlobalSync global;

    PartnerInvitationService(PartnerAccess access, PartnerInvitationRepository invites, PartnerMemberRepository members,
                             PartnerAuditRepository audit, Clock clock, IdentityAdminClient identities, GlobalSync global,
                             PlatformTransactionManager transactions) {
        this.global = global;
        this.access = access;
        this.invites = invites;
        this.members = members;
        this.audit = audit;
        this.clock = clock;
        this.identities = identities;
        this.tx = new TransactionTemplate(transactions);
    }

    private OffsetDateTime now() { return clock.instant().atOffset(ZoneOffset.UTC); }

    /** Creating and revoking an invitation need the same right: a MANAGER invitation belongs to MEMBERS_MANAGE. */
    private static void requireMayManageInvite(Membership m, PartnerRole invited) {
        Permission needed = invited == PartnerRole.MANAGER ? Permission.MEMBERS_MANAGE : Permission.MEMBERS_INVITE_LOW;
        if (!PartnerAccess.allows(m.role(), needed)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "insufficient_role", "Your role does not allow this");
        }
    }

    @Transactional
    public InviteView create(String subject, String phone, String requestedRole) {
        Membership m = access.membership(subject);
        PartnerRole role;
        try {
            role = PartnerRole.valueOf(requestedRole);
        } catch (IllegalArgumentException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Unknown role");
        }
        if (role == PartnerRole.OWNER) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "An owner cannot be invited; promote a member");
        }
        requireMayManageInvite(m, role);
        OffsetDateTime now = now();
        // an expired pending invitation for the same number no longer blocks a new one
        invites.revokeExpired(m.partnerId(), phone, now);
        if (invites.hasPending(m.partnerId(), phone)) {
            throw new ApiException(HttpStatus.CONFLICT, "invite_exists", "An invitation for this number is already pending");
        }
        UUID id = UUID.randomUUID();
        try {
            invites.insert(id, m.partnerId(), phone, role.name(), subject, now.plus(WINDOW));
        } catch (org.springframework.dao.DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "invite_exists", "An invitation for this number is already pending");
        }
        audit.record(m.partnerId(), subject, "INVITE_CREATED", id.toString(), role.name());
        return invites.find(id);
    }

    public List<InviteView> pending(String subject) {
        UUID partner = access.require(subject, Permission.MEMBERS_INVITE_LOW);
        return invites.pending(partner, now());
    }

    @Transactional
    public void revoke(String subject, UUID id) {
        Membership m = access.permitted(subject, Permission.MEMBERS_INVITE_LOW);
        UUID partner = m.partnerId();
        String role = invites.openRole(partner, id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "invite_not_found", "No such pending invitation"));
        requireMayManageInvite(m, PartnerRole.valueOf(role));
        int n = invites.revoke(partner, id, now());
        if (n == 0) throw new ApiException(HttpStatus.NOT_FOUND, "invite_not_found", "No such pending invitation");
        audit.record(partner, subject, "INVITE_REVOKED", id.toString(), role);
    }

    private static ApiException ownApplication() {
        return new ApiException(HttpStatus.CONFLICT, "has_own_application", "This account has its own business application");
    }

    /**
     * The verified phone of the caller (from Identity) claims the single outstanding invitation for that number. A person who
     * already belongs to a business, or has their own onboarding application, is refused: one person, one partner.
     * Returns the role joined with.
     * Identity is asked before the transaction starts: waiting on it must not hold a pooled database connection.
     */
    public String accept(String subject) {
        requireUnaffiliated(subject); // refuse without calling Identity
        String phone = identities.verifiedPhone(subject)
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "invite_phone_not_verified", "No verified phone on this account"));
        return tx.execute(status -> join(subject, phone));
    }

    private void requireUnaffiliated(String subject) {
        if (members.isMember(subject)) {
            throw new ApiException(HttpStatus.CONFLICT, "already_member", "This account already belongs to a business");
        }
        if (invites.hasOpenApplication(subject)) {
            throw ownApplication();
        }
    }

    private String join(String subject, String phone) {
        requireUnaffiliated(subject); // may have changed while Identity answered
        List<Map<String, Object>> pending = invites.openFor(phone, now());
        if (pending.isEmpty()) throw new ApiException(HttpStatus.NOT_FOUND, "invite_not_found", "No invitation for this phone number");
        if (pending.size() > 1) throw new ApiException(HttpStatus.CONFLICT, "invite_conflict", "Several invitations match this phone number");
        var inv = pending.get(0);
        if (invites.foundedOtherThan(subject, inv.get("partner"))) throw ownApplication();
        int claimed = invites.claim(inv.get("id"), subject, now());
        if (claimed == 0) throw new ApiException(HttpStatus.CONFLICT, "invite_conflict", "The invitation was already claimed");
        members.join(subject, inv.get("partner"), inv.get("role"), inv.get("id"));
        global.changed(GlobalSync.Record.COMPANY, inv.get("partner"));
        audit.record((UUID) inv.get("partner"), subject, "INVITE_ACCEPTED", subject, (String) inv.get("role"));
        return (String) inv.get("role");
    }
}
