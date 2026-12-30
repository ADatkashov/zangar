package com.zangar.homeservices.partners.infrastructure;

import com.zangar.homeservices.partners.application.PartnerDtos.InviteView;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** {@code partner_member_invite}: invitations into a business. */
@Repository
public class PartnerInvitationRepository {
    private final JdbcClient db;

    PartnerInvitationRepository(JdbcClient db) {
        this.db = db;
    }

    private static final String COLS = "id, phone, role, expires_at";

    private static InviteView view(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new InviteView(rs.getObject("id", UUID.class), rs.getString("phone"), rs.getString("role"),
                rs.getObject("expires_at", OffsetDateTime.class), "not_sent");
    }

    public void revokeExpired(UUID partner, String phone, OffsetDateTime now) {
        db.sql("UPDATE partner_member_invite SET revoked_at = :now WHERE partner_id = :p AND phone = :ph "
                        + "AND accepted_at IS NULL AND revoked_at IS NULL AND expires_at <= :now")
                .param("now", now).param("p", partner).param("ph", phone).update();
    }

    public boolean hasPending(UUID partner, String phone) {
        return db.sql("SELECT EXISTS(SELECT 1 FROM partner_member_invite WHERE partner_id = :p AND phone = :ph "
                        + "AND accepted_at IS NULL AND revoked_at IS NULL)")
                .param("p", partner).param("ph", phone).query(Boolean.class).single();
    }

    public void insert(UUID id, UUID partner, String phone, String role, String invitedBy, OffsetDateTime expiresAt) {
        db.sql("INSERT INTO partner_member_invite(id, partner_id, phone, role, invited_by, expires_at) "
                        + "VALUES (:id, :p, :ph, :r, :by, :exp)")
                .param("id", id).param("p", partner).param("ph", phone).param("r", role)
                .param("by", invitedBy).param("exp", expiresAt).update();
    }

    public InviteView find(UUID id) {
        return db.sql("SELECT " + COLS + " FROM partner_member_invite WHERE id = :id")
                .param("id", id).query(PartnerInvitationRepository::view).single();
    }

    public List<InviteView> pending(UUID partner, OffsetDateTime now) {
        return db.sql("SELECT " + COLS + " FROM partner_member_invite WHERE partner_id = :p AND accepted_at IS NULL "
                        + "AND revoked_at IS NULL AND expires_at > :now ORDER BY created_at, id")
                .param("p", partner).param("now", now).query(PartnerInvitationRepository::view).list();
    }

    public int revoke(UUID partner, UUID id, OffsetDateTime now) {
        return db.sql("UPDATE partner_member_invite SET revoked_at = :now WHERE id = :id AND partner_id = :p "
                        + "AND accepted_at IS NULL AND revoked_at IS NULL")
                .param("now", now).param("id", id).param("p", partner).update();
    }

    /** The role of the business's own not yet accepted or revoked invitation. */
    public java.util.Optional<String> openRole(UUID partner, UUID id) {
        return db.sql("SELECT role FROM partner_member_invite WHERE id = :id AND partner_id = :p "
                        + "AND accepted_at IS NULL AND revoked_at IS NULL")
                .param("id", id).param("p", partner).query(String.class).optional();
    }

    /** True while the person has an onboarding application that has not become a company. */
    public boolean hasOpenApplication(String subject) {
        return db.sql("SELECT EXISTS(SELECT 1 FROM business_application WHERE subject = :s AND partner_id IS NULL)")
                .param("s", subject).query(Boolean.class).single();
    }

    /** True when the person founded another company; a removed founder may still be invited back into their own. */
    public boolean foundedOtherThan(String subject, Object partner) {
        return db.sql("SELECT EXISTS(SELECT 1 FROM business_application WHERE subject = :s AND partner_id <> :p)")
                .param("s", subject).param("p", partner).query(Boolean.class).single();
    }

    /** Revokes what {@code inviter} left pending; {@code keepStaffAndViewer} for an inviter who may still invite those. */
    public void revokeInvitedBy(UUID partner, String inviter, boolean keepStaffAndViewer, OffsetDateTime now) {
        db.sql("UPDATE partner_member_invite SET revoked_at = :now WHERE partner_id = :p AND invited_by = :by "
                        + "AND accepted_at IS NULL AND revoked_at IS NULL AND NOT (:keep AND role IN ('STAFF', 'VIEWER'))")
                .param("now", now).param("p", partner).param("by", inviter).param("keep", keepStaffAndViewer).update();
    }

    /** Open invitations for a phone number: {@code id}, {@code partner}, {@code role}. */
    public List<Map<String, Object>> openFor(String phone, OffsetDateTime now) {
        return db.sql("SELECT id, partner_id, role FROM partner_member_invite WHERE phone = :ph AND accepted_at IS NULL "
                        + "AND revoked_at IS NULL AND expires_at > :now ORDER BY expires_at, id")
                .param("ph", phone).param("now", now)
                .query((rs, n) -> Map.<String, Object>of("id", rs.getObject("id", UUID.class), "partner", rs.getObject("partner_id", UUID.class),
                        "role", rs.getString("role"))).list();
    }

    public int claim(Object id, String subject, OffsetDateTime now) {
        return db.sql("UPDATE partner_member_invite SET accepted_at = :now, accepted_by = :s WHERE id = :id "
                        + "AND accepted_at IS NULL AND revoked_at IS NULL AND expires_at > :now")
                .param("now", now).param("s", subject).param("id", id).update();
    }
}
