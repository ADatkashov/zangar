package com.zangar.beauty.partner.infrastructure;

import com.zangar.beauty.shared.Shards;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/**
 * Account links, invites and their history. Writers lock the specialist row first, then touch invites,
 * so concurrent issue, revoke and redeem cannot deadlock or both win.
 */
@Repository
public class SpecialistAccountRepository {
    private final Shards shards;
    private final JdbcClient jdbc;

    SpecialistAccountRepository(JdbcClient jdbc, Shards shards) {
        this.shards = shards;
        this.jdbc = jdbc;
    }

    public record Account(UUID id, UUID partnerId, String subject, boolean active) {}
    public record Invite(UUID id, UUID specialistId, UUID partnerId, String acceptedBy, boolean open) {}

    public Optional<Account> lock(UUID specialistId) {
        return jdbc.sql("SELECT id, partner_id, subject, active FROM specialist WHERE id = :id FOR NO KEY UPDATE")
                .param("id", specialistId)
                .query((rs, i) -> new Account(rs.getObject("id", UUID.class), rs.getObject("partner_id", UUID.class),
                        rs.getString("subject"), rs.getBoolean("active")))
                .optional();
    }

    public Optional<Account> bySubject(String subject) {
        return jdbc.sql("SELECT id, partner_id, subject, active FROM specialist WHERE subject = :subject FOR NO KEY UPDATE")
                .param("subject", subject)
                .query((rs, i) -> new Account(rs.getObject("id", UUID.class), rs.getObject("partner_id", UUID.class),
                        rs.getString("subject"), rs.getBoolean("active")))
                .optional();
    }

    public void setSubject(UUID specialistId, String subject) {
        jdbc.sql("UPDATE specialist SET subject = :subject, updated_at = current_timestamp WHERE id = :id")
                .param("subject", subject).param("id", specialistId).update();
    }

    public void insertInvite(UUID id, UUID specialistId, UUID partnerId, String codeHash, String actor, Instant expiresAt) {
        jdbc.sql("""
                        INSERT INTO specialist_invite (id, specialist_id, partner_id, code_hash, created_by_subject, expires_at)
                        VALUES (:id, :specialist, :partner, :hash, :actor, :expires)
                        """)
                .param("id", id).param("specialist", specialistId).param("partner", partnerId)
                .param("hash", codeHash).param("actor", actor).param("expires", utc(expiresAt))
                .update();
    }

    public int revokeOpenInvites(UUID specialistId, Instant now) {
        return jdbc.sql("""
                        UPDATE specialist_invite SET revoked_at = :now
                        WHERE specialist_id = :specialist AND accepted_at IS NULL AND revoked_at IS NULL
                        """)
                .param("specialist", specialistId).param("now", utc(now)).update();
    }

    /** An invite of an active salon by code hash; {@code open} means it can still be redeemed. */
    public Optional<Invite> findInvite(String codeHash, Instant now) {
        return jdbc.sql("""
                        SELECT i.id, i.specialist_id, i.partner_id, i.accepted_by_subject,
                               i.accepted_at IS NULL AND i.revoked_at IS NULL AND i.expires_at > :now AS open
                        FROM specialist_invite i JOIN partner p ON p.id = i.partner_id AND p.active
                        WHERE i.code_hash = :hash
                        """)
                .param("hash", codeHash).param("now", utc(now))
                .query((rs, i) -> new Invite(rs.getObject("id", UUID.class), rs.getObject("specialist_id", UUID.class),
                        rs.getObject("partner_id", UUID.class), rs.getString("accepted_by_subject"), rs.getBoolean("open")))
                .optional();
    }

    public void markAccepted(UUID inviteId, String subject, Instant now) {
        jdbc.sql("UPDATE specialist_invite SET accepted_at = :now, accepted_by_subject = :subject WHERE id = :id")
                .param("now", utc(now)).param("subject", subject).param("id", inviteId).update();
    }

    public void addEvent(UUID specialistId, UUID partnerId, String actorRole, String actor, String action, UUID inviteId) {
        jdbc.sql("""
                        INSERT INTO specialist_account_event
                            (specialist_id, partner_id, actor_role, actor_subject, action, invite_id)
                        VALUES (:specialist, :partner, :role, :actor, :action, CAST(:invite AS uuid))
                        """)
                .param("specialist", specialistId).param("partner", partnerId).param("role", actorRole)
                .param("actor", actor).param("action", action).param("invite", inviteId)
                .update();
    }

    /** Serialises redemption attempts of one account, so parallel guesses cannot slip past the limit. */
    public void lockAttempts(String subject) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtextextended(:key, 0))")
                .param("key", "beauty.invite." + subject)
                .query((rs, i) -> 0)
                .single();
    }

    public int failuresSince(String subject, Instant since) {
        return shards.global().sql("SELECT count(*) FROM specialist_invite_failure WHERE subject = :subject AND created_at > :since")
                .param("subject", subject).param("since", utc(since))
                .query(Integer.class).single();
    }

    public void addFailure(String subject, Instant now) {
        shards.global().sql("INSERT INTO specialist_invite_failure (subject, created_at) VALUES (:subject, :now)")
                .param("subject", subject).param("now", utc(now)).update();
    }

    private static OffsetDateTime utc(Instant instant) {
        return instant.atOffset(ZoneOffset.UTC);
    }
}
