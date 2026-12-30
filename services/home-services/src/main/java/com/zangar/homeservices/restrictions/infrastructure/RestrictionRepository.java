package com.zangar.homeservices.restrictions.infrastructure;

import com.zangar.homeservices.restrictions.application.RestrictionDtos.*;
import com.zangar.homeservices.restrictions.application.SubjectType;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** account_restriction and restriction_appeal. */
@Repository
public class RestrictionRepository {
    private static final String OVERDUE = "r.lifted_at IS NULL AND r.expires_at <= clock_timestamp()";
    private static final String ROWS = """
            SELECT r.id, r.subject_type, r.subject_id, coalesce(s.name, u.display_name) AS subject_name, r.reason,
                   r.party_note, r.source, r.created_by, r.created_at, r.expires_at, r.lifted_at, r.lifted_by, r.lift_kind,
                   r.lift_reason, r.erased_at, a.id AS appeal_id, a.message, a.status, a.created_at AS appealed_at, a.decided_by,
                   a.decided_at, a.decision_reason
            FROM account_restriction r
            LEFT JOIN restriction_appeal a ON a.restriction_id = r.id
            LEFT JOIN specialist s ON r.subject_type = 'specialist' AND s.id::text = r.subject_id
            LEFT JOIN user_profile u ON r.subject_type = 'client' AND u.subject = r.subject_id
            """;

    private final JdbcClient db;

    RestrictionRepository(JdbcClient db) {
        this.db = db;
    }

    /** {@code state} is active, ended or all. */
    public record Filter(List<String> types, String subjectId, String state, boolean pendingAppeal) {}

    public record Locked(String subjectType, String subjectId, boolean active, String appealStatus) {}

    public record Due(String subjectType, String subjectId) {}

    public record Active(String source, String partyNote, OffsetDateTime expiresAt) {}

    public void lockActive(String type, String subjectId) {
        db.sql("SELECT id FROM account_restriction WHERE subject_type = :t AND subject_id = :s AND lifted_at IS NULL FOR UPDATE")
                .param("t", type).param("s", subjectId).query(UUID.class).optional();
    }

    public Optional<Active> active(String type, String subjectId) {
        return db.sql("SELECT source, party_note, expires_at FROM account_restriction WHERE subject_type = :t AND subject_id = :s "
                        + "AND lifted_at IS NULL")
                .param("t", type).param("s", subjectId)
                .query((rs, i) -> new Active(rs.getString(1), rs.getString(2), rs.getObject(3, OffsetDateTime.class))).optional();
    }

    public void insert(UUID id, String type, String subjectId, Terms terms, String actor, String source) {
        db.sql("""
                INSERT INTO account_restriction (id, subject_type, subject_id, reason, party_note, source, created_by, expires_at)
                VALUES (:id, :t, :s, :reason, :note, :source, :by, CAST(:expires AS timestamptz))""")
                .param("id", id).param("t", type).param("s", subjectId).param("reason", terms.reason())
                .param("note", terms.partyNote()).param("source", source).param("by", actor)
                .param("expires", terms.expiresAt()).update();
    }

    public Optional<UUID> end(String type, String subjectId, String kind, String actor, String reason) {
        return db.sql("""
                UPDATE account_restriction SET lifted_at = clock_timestamp(), lifted_by = :by, lift_kind = :kind, lift_reason = :reason
                WHERE subject_type = :t AND subject_id = :s AND lifted_at IS NULL RETURNING id""")
                .param("t", type).param("s", subjectId).param("by", actor).param("kind", kind).param("reason", reason)
                .query(UUID.class).optional();
    }

    public void endOverdue(String type, String subjectId) {
        db.sql("UPDATE account_restriction r SET lifted_at = clock_timestamp(), lifted_by = 'system', lift_kind = 'expired' "
                        + "WHERE r.subject_type = :t AND r.subject_id = :s AND " + OVERDUE)
                .param("t", type).param("s", subjectId).update();
    }

    public boolean overdue(String type, String subjectId) {
        return db.sql("SELECT EXISTS (SELECT 1 FROM account_restriction r WHERE r.subject_type = :t AND r.subject_id = :s AND "
                + OVERDUE + ")").param("t", type).param("s", subjectId).query(Boolean.class).single();
    }

    /**
     * Rows another instance is ending are skipped, and so are specialists this shard no longer holds (a moved city):
     * a lift that cannot change the enforcement is never recorded.
     */
    public List<Due> lockOverdue(int limit) {
        return db.sql("SELECT r.subject_type, r.subject_id FROM account_restriction r WHERE " + OVERDUE
                        + " AND (r.subject_type <> 'specialist' OR EXISTS (SELECT 1 FROM specialist s "
                        + "WHERE s.id::text = r.subject_id AND city_open(s.city_id)))"
                        + " ORDER BY r.expires_at LIMIT :n FOR UPDATE SKIP LOCKED")
                .param("n", limit).query((rs, i) -> new Due(rs.getString(1), rs.getString(2))).list();
    }

    public Optional<Locked> lock(UUID id) {
        boolean there = db.sql("SELECT 1 FROM account_restriction WHERE id = :id FOR UPDATE").param("id", id)
                .query(Integer.class).optional().isPresent();
        if (!there) return Optional.empty();
        return db.sql("""
                        SELECT r.subject_type, r.subject_id,
                               r.lifted_at IS NULL AND (r.expires_at IS NULL OR r.expires_at > clock_timestamp()), a.status
                        FROM account_restriction r LEFT JOIN restriction_appeal a ON a.restriction_id = r.id WHERE r.id = :id""")
                .param("id", id)
                .query((rs, i) -> new Locked(rs.getString(1), rs.getString(2), rs.getBoolean(3), rs.getString(4))).optional();
    }

    public void insertAppeal(UUID id, UUID restriction, String message, String account) {
        db.sql("INSERT INTO restriction_appeal (id, restriction_id, message, created_by) VALUES (:id, :r, :m, :by)")
                .param("id", id).param("r", restriction).param("m", message).param("by", account).update();
    }

    public void decideAppeal(UUID restriction, String status, String actor, String reason) {
        db.sql("""
                UPDATE restriction_appeal SET status = :st, decided_by = :by, decided_at = clock_timestamp(), decision_reason = :reason
                WHERE restriction_id = :r AND status = 'pending'""")
                .param("r", restriction).param("st", status).param("by", actor).param("reason", reason).update();
    }

    public Restriction restriction(UUID id) {
        return db.sql(ROWS + " WHERE r.id = :id").param("id", id).query(RestrictionRepository::restriction).single();
    }

    public RestrictionPage page(Filter filter, int limit, int offset) {
        StringBuilder where = new StringBuilder(" WHERE r.subject_type IN (:types)");
        if (filter.subjectId() != null) where.append(" AND r.subject_id = :subject");
        if ("active".equals(filter.state())) where.append(" AND r.lifted_at IS NULL");
        if ("ended".equals(filter.state())) where.append(" AND r.lifted_at IS NOT NULL");
        if (filter.pendingAppeal()) where.append(" AND r.lifted_at IS NULL AND a.status = 'pending'");
        var params = new java.util.HashMap<String, Object>();
        params.put("types", filter.types());
        if (filter.subjectId() != null) params.put("subject", filter.subjectId());
        long total = db.sql("SELECT count(*) FROM account_restriction r LEFT JOIN restriction_appeal a ON a.restriction_id = r.id" + where)
                .params(params).query(Long.class).single();
        params.put("limit", limit);
        params.put("offset", offset);
        return new RestrictionPage(total, db.sql(ROWS + where + " ORDER BY r.created_at DESC, r.id LIMIT :limit OFFSET :offset")
                .params(params).query(RestrictionRepository::restriction).list());
    }

    /** Newest first, at most 20; {@code owned} is subject type to subject id. */
    public List<MyRestriction> ofSubjects(Map<String, String> owned) {
        if (owned.isEmpty()) return List.of();
        return db.sql(ROWS + """
                         WHERE (r.subject_type = 'client' AND r.subject_id = :client)
                            OR (r.subject_type = 'specialist' AND r.subject_id = :specialist)
                        ORDER BY r.created_at DESC, r.id LIMIT 20""")
                .param("client", owned.getOrDefault("client", "")).param("specialist", owned.getOrDefault("specialist", ""))
                .query((rs, i) -> mine(restriction(rs, i))).list();
    }

    private static MyRestriction mine(Restriction r) {
        Appeal a = r.appeal();
        boolean active = r.liftedAt() == null
                && (r.expiresAt() == null || OffsetDateTime.parse(r.expiresAt()).isAfter(OffsetDateTime.now()));
        return new MyRestriction(r.id(), r.subjectType(), SubjectType.of(r.subjectType()).refuses(), r.partyNote(), r.createdAt(),
                r.expiresAt(), r.liftedAt(), r.liftKind(),
                a == null ? null : new MyAppeal(a.message(), a.status(), a.createdAt(), a.decidedAt(), a.decisionReason()),
                active && a == null);
    }

    private static Restriction restriction(ResultSet rs, int i) throws SQLException {
        String appeal = rs.getString("appeal_id");
        return new Restriction(rs.getString("id"), rs.getString("subject_type"), rs.getString("subject_id"),
                rs.getString("subject_name"), rs.getString("reason"), rs.getString("party_note"), rs.getString("source"),
                rs.getString("created_by"), iso(rs, "created_at"), iso(rs, "expires_at"), iso(rs, "lifted_at"),
                rs.getString("lifted_by"), rs.getString("lift_kind"), rs.getString("lift_reason"), iso(rs, "erased_at"),
                appeal == null ? null : new Appeal(appeal, rs.getString("message"), rs.getString("status"), iso(rs, "appealed_at"),
                        rs.getString("decided_by"), iso(rs, "decided_at"), rs.getString("decision_reason")));
    }

    private static String iso(ResultSet rs, String column) throws SQLException {
        OffsetDateTime at = rs.getObject(column, OffsetDateTime.class);
        return at == null ? null : at.toInstant().toString();
    }
}
