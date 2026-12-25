package com.zangar.homeservices.partners.api.business;

import com.zangar.homeservices.account.infrastructure.IdentityAdminClient;
import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.application.PartnerAudit;
import com.zangar.homeservices.partners.domain.PartnerRole;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.web.ApiException;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import java.time.Clock;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/**
 * ADR 015 step 4: invitations into a business. An OWNER may invite any role except OWNER; a MANAGER only STAFF and VIEWER.
 * The invitee proves the number through the normal phone sign-in; acceptance reads the verified phone from Identity,
 * never from the request. Delivery is out of band for now (no SMS is sent): the response says {@code delivery: "not_sent"}.
 */
@RestController
@RequestMapping("/api/v1")
class PartnerInvitationsController {
    static final Duration WINDOW = Duration.ofDays(7);
    private final JdbcClient db;
    private final Clock clock;
    private final IdentityAdminClient identities;

    PartnerInvitationsController(JdbcClient db, Clock clock, IdentityAdminClient identities) {
        this.db = db;
        this.clock = clock;
        this.identities = identities;
    }

    record Invite(@NotBlank @Pattern(regexp = "\\+[1-9][0-9]{7,14}") String phone, @NotBlank String role) {}
    record InviteView(UUID id, String phone, String role, OffsetDateTime expiresAt, String delivery) {}

    private static final String COLS = "id, phone, role, expires_at";

    private static InviteView view(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new InviteView(rs.getObject("id", UUID.class), rs.getString("phone"), rs.getString("role"),
                rs.getObject("expires_at", OffsetDateTime.class), "not_sent");
    }

    private OffsetDateTime now() { return clock.instant().atOffset(ZoneOffset.UTC); }

    @PostMapping("/partner/invitations")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<InviteView> create(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Invite body) {
        PartnerAccess.Membership m = PartnerAccess.membership(db, jwt.getSubject());
        PartnerRole role;
        try {
            role = PartnerRole.valueOf(body.role());
        } catch (IllegalArgumentException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Unknown role");
        }
        if (role == PartnerRole.OWNER) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "An owner cannot be invited; promote a member");
        }
        Permission needed = role == PartnerRole.MANAGER ? Permission.MEMBERS_MANAGE : Permission.MEMBERS_INVITE_LOW;
        if (!PartnerAccess.allows(m.role(), needed)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "insufficient_role", "Your role does not allow this");
        }
        OffsetDateTime now = now();
        // an expired pending invitation for the same number no longer blocks a new one
        db.sql("UPDATE partner_member_invite SET revoked_at = :now WHERE partner_id = :p AND phone = :ph "
                        + "AND accepted_at IS NULL AND revoked_at IS NULL AND expires_at <= :now")
                .param("now", now).param("p", m.partnerId()).param("ph", body.phone()).update();
        if (db.sql("SELECT EXISTS(SELECT 1 FROM partner_member_invite WHERE partner_id = :p AND phone = :ph "
                        + "AND accepted_at IS NULL AND revoked_at IS NULL)")
                .param("p", m.partnerId()).param("ph", body.phone()).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.CONFLICT, "invite_exists", "An invitation for this number is already pending");
        }
        UUID id = UUID.randomUUID();
        try {
            db.sql("INSERT INTO partner_member_invite(id, partner_id, phone, role, invited_by, expires_at) "
                            + "VALUES (:id, :p, :ph, :r, :by, :exp)")
                    .param("id", id).param("p", m.partnerId()).param("ph", body.phone()).param("r", role.name())
                    .param("by", jwt.getSubject()).param("exp", now.plus(WINDOW)).update();
        } catch (org.springframework.dao.DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "invite_exists", "An invitation for this number is already pending");
        }
        PartnerAudit.record(db, m.partnerId(), jwt.getSubject(), "INVITE_CREATED", id.toString(), role.name());
        return ResponseEntity.status(HttpStatus.CREATED).body(db.sql("SELECT " + COLS + " FROM partner_member_invite WHERE id = :id")
                .param("id", id).query(PartnerInvitationsController::view).single());
    }

    @GetMapping("/partner/invitations")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<InviteView> pending(@AuthenticationPrincipal Jwt jwt) {
        UUID partner = PartnerAccess.require(db, jwt.getSubject(), Permission.MEMBERS_INVITE_LOW);
        return db.sql("SELECT " + COLS + " FROM partner_member_invite WHERE partner_id = :p AND accepted_at IS NULL "
                        + "AND revoked_at IS NULL AND expires_at > :now ORDER BY created_at, id")
                .param("p", partner).param("now", now()).query(PartnerInvitationsController::view).list();
    }

    @DeleteMapping("/partner/invitations/{id}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> revoke(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        UUID partner = PartnerAccess.require(db, jwt.getSubject(), Permission.MEMBERS_INVITE_LOW);
        int n = db.sql("UPDATE partner_member_invite SET revoked_at = :now WHERE id = :id AND partner_id = :p "
                        + "AND accepted_at IS NULL AND revoked_at IS NULL")
                .param("now", now()).param("id", id).param("p", partner).update();
        if (n == 0) throw new ApiException(HttpStatus.NOT_FOUND, "invite_not_found", "No such pending invitation");
        PartnerAudit.record(db, partner, jwt.getSubject(), "INVITE_REVOKED", id.toString(),
                db.sql("SELECT role FROM partner_member_invite WHERE id = :id").param("id", id).query(String.class).single());
        return ResponseEntity.noContent().build();
    }

    /**
     * Called by the Business app after sign-in. The token's verified phone (from Identity) claims the single
     * outstanding invitation for that number. A person who already belongs to a business, or has their own
     * onboarding application, is refused: one person, one partner.
     */
    @PostMapping("/business-onboarding/invitation/accept")
    @PreAuthorize("hasAuthority('ROLE_business_applicant')")
    @Transactional
    Map<String, String> accept(@AuthenticationPrincipal Jwt jwt) {
        String subject = jwt.getSubject();
        if (db.sql("SELECT EXISTS(SELECT 1 FROM partner_member WHERE subject = :s)").param("s", subject).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.CONFLICT, "already_member", "This account already belongs to a business");
        }
        if (db.sql("SELECT EXISTS(SELECT 1 FROM business_application WHERE subject = :s)").param("s", subject).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.CONFLICT, "has_own_application", "This account has its own business application");
        }
        String phone = identities.verifiedPhone(subject)
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "invite_phone_not_verified", "No verified phone on this account"));
        var pending = db.sql("SELECT id, partner_id, role FROM partner_member_invite WHERE phone = :ph AND accepted_at IS NULL "
                        + "AND revoked_at IS NULL AND expires_at > :now ORDER BY expires_at, id")
                .param("ph", phone).param("now", now())
                .query((rs, n) -> Map.of("id", rs.getObject("id", UUID.class), "partner", rs.getObject("partner_id", UUID.class),
                        "role", rs.getString("role"))).list();
        if (pending.isEmpty()) throw new ApiException(HttpStatus.NOT_FOUND, "invite_not_found", "No invitation for this phone number");
        if (pending.size() > 1) throw new ApiException(HttpStatus.CONFLICT, "invite_conflict", "Several invitations match this phone number");
        var inv = pending.get(0);
        int claimed = db.sql("UPDATE partner_member_invite SET accepted_at = :now, accepted_by = :s WHERE id = :id "
                        + "AND accepted_at IS NULL AND revoked_at IS NULL AND expires_at > :now")
                .param("now", now()).param("s", subject).param("id", inv.get("id")).update();
        if (claimed == 0) throw new ApiException(HttpStatus.CONFLICT, "invite_conflict", "The invitation was already claimed");
        db.sql("INSERT INTO partner_member(subject, partner_id, role, invite_id) VALUES (:s, :p, :r, :i)")
                .param("s", subject).param("p", inv.get("partner")).param("r", inv.get("role")).param("i", inv.get("id")).update();
        PartnerAudit.record(db, (UUID) inv.get("partner"), subject, "INVITE_ACCEPTED", subject, (String) inv.get("role"));
        return Map.of("role", (String) inv.get("role"));
    }
}
