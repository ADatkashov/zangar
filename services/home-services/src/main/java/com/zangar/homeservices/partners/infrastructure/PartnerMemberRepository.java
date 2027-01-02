package com.zangar.homeservices.partners.infrastructure;

import com.zangar.homeservices.partners.application.PartnerDtos.Member;
import com.zangar.homeservices.partners.domain.Membership;
import com.zangar.homeservices.partners.domain.PartnerRole;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** {@code partner_member}: who belongs to which business, with which role and linked specialist. */
@Repository
public class PartnerMemberRepository {
    private final JdbcClient db;

    PartnerMemberRepository(JdbcClient db) {
        this.db = db;
    }

    public Optional<Membership> membership(String subject) {
        return db.sql("SELECT partner_id, role FROM partner_member WHERE subject = :s").param("s", subject)
                .query((rs, n) -> new Membership(rs.getObject("partner_id", UUID.class), PartnerRole.valueOf(rs.getString("role"))))
                .optional();
    }

    public Optional<UUID> memberSpecialist(String subject) {
        return db.sql("SELECT specialist_id FROM partner_member WHERE subject = :s AND specialist_id IS NOT NULL").param("s", subject)
                .query(UUID.class).optional();
    }

    public Optional<UUID> partnerOf(String subject) {
        return db.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", subject)
                .query(UUID.class).optional();
    }

    public List<Member> members(UUID partner) {
        return db.sql("SELECT subject, role, created_at, specialist_id FROM partner_member WHERE partner_id = :p ORDER BY created_at, subject")
                .param("p", partner)
                .query((rs, n) -> new Member(rs.getString("subject"), rs.getString("role"),
                        rs.getObject("created_at", OffsetDateTime.class), rs.getObject("specialist_id", UUID.class))).list();
    }

    public Member member(String id) {
        return db.sql("SELECT subject, role, created_at, specialist_id FROM partner_member WHERE subject = :s").param("s", id)
                .query((rs, n) -> new Member(rs.getString("subject"), rs.getString("role"),
                        rs.getObject("created_at", OffsetDateTime.class), rs.getObject("specialist_id", UUID.class))).single();
    }

    /** True when {@code id} is the only owner of the partner. */
    public boolean isLastOwner(UUID partner, String id) {
        return db.sql("SELECT EXISTS(SELECT 1 FROM partner_member WHERE subject = :s AND partner_id = :p AND role = 'OWNER')")
                    .param("s", id).param("p", partner).query(Boolean.class).single()
                && !db.sql("SELECT EXISTS(SELECT 1 FROM partner_member WHERE partner_id = :p AND role = 'OWNER' AND subject <> :s)")
                    .param("s", id).param("p", partner).query(Boolean.class).single();
    }

    public int updateRole(UUID partner, String id, String role) {
        return db.sql("UPDATE partner_member SET role = :r WHERE subject = :s AND partner_id = :p")
                .param("r", role).param("s", id).param("p", partner).update();
    }

    public int remove(UUID partner, String id) {
        return db.sql("DELETE FROM partner_member WHERE subject = :s AND partner_id = :p").param("s", id).param("p", partner).update();
    }

    public Optional<String> role(UUID partner, String id) {
        return db.sql("SELECT role FROM partner_member WHERE subject = :s AND partner_id = :p").param("s", id).param("p", partner)
                .query(String.class).optional();
    }

    public boolean specialistBelongsTo(UUID partner, UUID specialist) {
        return db.sql("SELECT EXISTS(SELECT 1 FROM specialist WHERE id = :i AND partner_id = :p)").param("i", specialist).param("p", partner)
                .query(Boolean.class).single();
    }

    public boolean specialistLinkedToOther(UUID specialist, String id) {
        return db.sql("SELECT EXISTS(SELECT 1 FROM partner_member WHERE specialist_id = :i AND subject <> :s)").param("i", specialist).param("s", id)
                .query(Boolean.class).single();
    }

    public void linkSpecialist(String id, UUID specialist) {
        db.sql("UPDATE partner_member SET specialist_id = :i WHERE subject = :s").param("i", specialist).param("s", id).update();
    }

    public boolean isMember(String subject) {
        return db.sql("SELECT EXISTS(SELECT 1 FROM partner_member WHERE subject = :s)").param("s", subject).query(Boolean.class).single();
    }

    public void join(String subject, Object partner, Object role, Object invite) {
        db.sql("INSERT INTO partner_member(subject, partner_id, role, invite_id) VALUES (:s, :p, :r, :i)")
                .param("s", subject).param("p", partner).param("r", role).param("i", invite).update();
    }
}
