package com.zangar.homeservices.partners.application;

import com.zangar.homeservices.shared.GlobalSync;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.partners.application.PartnerDtos.Member;
import com.zangar.homeservices.partners.domain.Membership;
import com.zangar.homeservices.partners.domain.PartnerRole;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.partners.infrastructure.PartnerAuditRepository;
import com.zangar.homeservices.partners.infrastructure.PartnerInvitationRepository;
import com.zangar.homeservices.partners.infrastructure.PartnerMemberRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** ADR 015 step 3: the caller's role and permissions, the member list and role changes inside one business. */
@Service
public class PartnerMembersService {
    private final PartnerAccess access;
    private final PartnerMemberRepository members;
    private final PartnerAuditRepository audit;

    private final SecurityEvents events;

    private final PartnerInvitationRepository invites;
    private final Clock clock;

    private final GlobalSync global;

    PartnerMembersService(PartnerAccess access, PartnerMemberRepository members, PartnerAuditRepository audit, SecurityEvents events,
                          PartnerInvitationRepository invites, Clock clock, GlobalSync global) {
        this.global = global;
        this.events = events;
        this.invites = invites;
        this.clock = clock;
        this.access = access;
        this.members = members;
        this.audit = audit;
    }

    public Map<String, Object> access(String subject) {
        Membership m = access.membership(subject);
        List<String> permissions = Arrays.stream(Permission.values())
                .filter(p -> PartnerAccess.allows(m.role(), p)).map(Enum::name).toList();
        return Map.of("role", m.role().name(), "permissions", permissions);
    }

    public List<Member> members(String subject) {
        var partner = access.require(subject, Permission.MEMBERS_INVITE_LOW);
        return members.members(partner);
    }

    @Transactional
    public Member changeRole(String subject, String id, String requestedRole) {
        var partner = access.require(subject, Permission.MEMBERS_MANAGE);
        PartnerRole role;
        try {
            role = PartnerRole.valueOf(requestedRole);
        } catch (IllegalArgumentException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Unknown role");
        }
        if (role != PartnerRole.OWNER && members.isLastOwner(partner, id)) {
            throw new ApiException(HttpStatus.CONFLICT, "last_owner", "A business keeps at least one owner");
        }
        try {
            int n = members.updateRole(partner, id, role.name());
            if (n == 0) throw new ApiException(HttpStatus.NOT_FOUND, "member_not_found", "No such member");
        } catch (DataIntegrityViolationException e) {
            throw new ApiException(HttpStatus.CONFLICT, "last_owner", "A business keeps at least one owner");
        }
        audit.record(partner, subject, "ROLE_CHANGED", id, role.name());
        if (role != PartnerRole.OWNER) {
            // Invitations the new role could not create must not outlive the old one.
            invites.revokeInvitedBy(partner, id, PartnerAccess.allows(role, Permission.MEMBERS_INVITE_LOW), now());
        }
        return members.member(id);
    }

    /** Removes another member of the caller's business: their access ends with the next request. */
    @Transactional
    public void remove(String subject, String id) {
        var partner = access.require(subject, Permission.MEMBERS_MANAGE);
        if (id.equals(subject)) {
            throw new ApiException(HttpStatus.CONFLICT, "self_removal_forbidden", "You cannot remove yourself");
        }
        String role = members.role(partner, id).orElseThrow(PartnerMembersService::noSuchMember);
        try {
            if (members.remove(partner, id) == 0) throw noSuchMember();
        } catch (DataIntegrityViolationException e) {
            throw new ApiException(HttpStatus.CONFLICT, "last_owner", "A business keeps at least one owner");
        }
        global.changed(GlobalSync.Record.COMPANY, partner);
        // Otherwise a removed member could rejoin through an invitation they left behind.
        invites.revokeInvitedBy(partner, id, false, now());
        audit.record(partner, subject, "MEMBER_REMOVED", id, role);
        events.record(SecurityEvents.Event.of(SecurityEvents.Type.COMPANY_MEMBER_REMOVED, "company.member_remove",
                "partner_member", id).inCityOf(partner));
    }

    private OffsetDateTime now() { return clock.instant().atOffset(ZoneOffset.UTC); }

    private static ApiException noSuchMember() {
        return new ApiException(HttpStatus.NOT_FOUND, "member_not_found", "No such member");
    }

    /** Links a member account to one of the business's own specialists (or unlinks with null). OWNER only. */
    @Transactional
    public Member linkSpecialist(String subject, String id, UUID spec) {
        var partner = access.require(subject, Permission.MEMBERS_MANAGE);
        String role = members.role(partner, id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "member_not_found", "No such member"));
        if (spec != null) {
            if (!members.specialistBelongsTo(partner, spec)) {
                throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "No such specialist in this business");
            }
            if (members.specialistLinkedToOther(spec, id)) {
                throw new ApiException(HttpStatus.CONFLICT, "specialist_taken", "This specialist is already linked to another member");
            }
        }
        members.linkSpecialist(id, spec);
        audit.record(partner, subject, spec == null ? "SPECIALIST_UNLINKED" : "SPECIALIST_LINKED", id, role);
        return members.member(id);
    }
}
