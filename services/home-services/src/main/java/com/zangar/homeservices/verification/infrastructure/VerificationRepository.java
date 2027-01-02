package com.zangar.homeservices.verification.infrastructure;

import com.zangar.homeservices.verification.application.VerificationModels.Document;
import com.zangar.homeservices.verification.application.VerificationModels.HistoryEntry;
import com.zangar.homeservices.verification.application.VerificationModels.Request;
import com.zangar.homeservices.verification.application.VerificationModels.Subject;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.function.UnaryOperator;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class VerificationRepository {
    /** An approval past its date reads as expired even before the sweeper records it. */
    private static final String STATUS =
            "CASE WHEN r.status = 'APPROVED' AND r.expires_at <= :now THEN 'EXPIRED' ELSE r.status END";
    private static final String SELECT = "SELECT r.id, r.subject_type, r.subject_id, r.subject_name, p.name AS partner_name, r.type, "
            + STATUS + " AS effective_status, r.version, r.previous_id, r.appealed, r.provider, r.decision_reason, r.expires_at, "
            + "r.submitted_at, r.decided_at, r.created_at, r.submitted_by FROM verification_request r JOIN partner p ON p.id = r.partner_id ";

    public record Row(Request view, String submittedBy) {}

    public record Filter(String status, String subjectType, String type, String text) {}

    public record StoredDocument(UUID id, String storageKey, String contentType, int sizeBytes, boolean confirmed) {}

    private final JdbcClient jdbc;

    VerificationRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static OffsetDateTime at(Instant instant) {
        return instant == null ? null : instant.atOffset(ZoneOffset.UTC);
    }

    private static Instant instant(ResultSet rs, String column) throws SQLException {
        OffsetDateTime value = rs.getObject(column, OffsetDateTime.class);
        return value == null ? null : value.toInstant();
    }

    private static Row row(ResultSet rs, int n) throws SQLException {
        return new Row(new Request(rs.getObject("id", UUID.class), rs.getString("subject_type"), rs.getObject("subject_id", UUID.class),
                rs.getString("subject_name"), rs.getString("partner_name"), rs.getString("type"), rs.getString("effective_status"),
                rs.getInt("version"), rs.getObject("previous_id", UUID.class), rs.getBoolean("appealed"), rs.getString("provider"),
                rs.getString("decision_reason"), instant(rs, "expires_at"), instant(rs, "submitted_at"), instant(rs, "decided_at"),
                instant(rs, "created_at")), rs.getString("submitted_by"));
    }

    public Optional<String> partnerName(UUID partnerId) {
        return jdbc.sql("SELECT name FROM partner WHERE id = :id").param("id", partnerId).query(String.class).optional();
    }

    public Optional<UUID> partnerOfSpecialist(UUID specialist) {
        return jdbc.sql("SELECT partner_id FROM specialist WHERE id = :id").param("id", specialist).query(UUID.class).optional();
    }

    public Optional<Boolean> specialistVerified(UUID specialist) {
        return jdbc.sql("SELECT verified FROM specialist WHERE id = :id").param("id", specialist).query(Boolean.class).optional();
    }

    public Optional<Row> byId(UUID id, Instant now, boolean lock) {
        return jdbc.sql(SELECT + "WHERE r.id = :id" + (lock ? " FOR UPDATE OF r" : ""))
                .param("id", id).param("now", at(now)).query(VerificationRepository::row).optional();
    }

    /** The newest request of this subject and type. */
    public Optional<Row> latest(Subject subject, String type, Instant now) {
        return jdbc.sql(SELECT + "WHERE r.subject_type = :st AND r.subject_id = :sid AND r.type = :type "
                        + "ORDER BY r.created_at DESC, r.id LIMIT 1")
                .param("st", subject.type()).param("sid", subject.id()).param("type", type).param("now", at(now))
                .query(VerificationRepository::row).optional();
    }

    public List<Request> ofSubject(Subject subject, Instant now) {
        return jdbc.sql(SELECT + "WHERE r.subject_type = :st AND r.subject_id = :sid ORDER BY r.created_at DESC, r.id LIMIT 100")
                .param("st", subject.type()).param("sid", subject.id()).param("now", at(now))
                .query(VerificationRepository::row).list().stream().map(Row::view).toList();
    }

    /** Control's queue: drafts are the applicant's own business and are not listed. */
    private static final String QUEUE = "WHERE r.status <> 'DRAFT' AND r.submitted_at IS NOT NULL "
            + "AND (CAST(:status AS text) IS NULL OR " + STATUS + " = :status) "
            + "AND (CAST(:subjectType AS text) IS NULL OR r.subject_type = :subjectType) "
            + "AND (CAST(:type AS text) IS NULL OR r.type = :type) "
            + "AND (:q = '' OR position(lower(:q) in lower(r.subject_name || ' ' || p.name)) > 0) ";

    private JdbcClient.StatementSpec filtered(String sql, Filter filter, Instant now) {
        return jdbc.sql(sql).param("status", filter.status()).param("subjectType", filter.subjectType())
                .param("type", filter.type()).param("q", filter.text()).param("now", at(now));
    }

    public long count(Filter filter, Instant now) {
        return filtered("SELECT count(*) FROM verification_request r JOIN partner p ON p.id = r.partner_id " + QUEUE, filter, now)
                .query(Long.class).single();
    }

    public List<Request> queue(Filter filter, Instant now, int limit, int offset) {
        return filtered(SELECT + QUEUE + "ORDER BY r.submitted_at DESC, r.id LIMIT :limit OFFSET :offset", filter, now)
                .param("limit", limit).param("offset", offset).query(VerificationRepository::row).list()
                .stream().map(Row::view).toList();
    }

    public void insert(UUID id, Subject subject, String type, UUID previous, String actor, String provider) {
        jdbc.sql("""
                INSERT INTO verification_request (id, subject_type, subject_id, subject_name, partner_id, type, status,
                                                  previous_id, submitted_by, provider)
                VALUES (:id, :st, :sid, :name, :partner, :type, 'DRAFT', :previous, :actor, :provider)
                """).param("id", id).param("st", subject.type()).param("sid", subject.id()).param("name", subject.name())
                .param("partner", subject.partnerId()).param("type", type).param("previous", previous).param("actor", actor)
                .param("provider", provider).update();
    }

    /** Submission or appeal: back in the queue, waiting for a decision. */
    public void submitted(UUID id, String actor, boolean appeal) {
        jdbc.sql("""
                UPDATE verification_request SET status = 'SUBMITTED', submitted_by = :actor, submitted_at = clock_timestamp(),
                       appealed = appealed OR :appeal, decision_reason = NULL, decided_at = NULL,
                       version = version + 1, updated_at = clock_timestamp()
                WHERE id = :id
                """).param("id", id).param("actor", actor).param("appeal", appeal).update();
    }

    public void transition(UUID id, String status, String reason, Instant expiresAt) {
        jdbc.sql("""
                UPDATE verification_request SET status = :status, decision_reason = :reason,
                       expires_at = coalesce(:expires, expires_at),
                       decided_at = CASE WHEN :status = 'IN_REVIEW' THEN NULL ELSE clock_timestamp() END,
                       version = version + 1, updated_at = clock_timestamp()
                WHERE id = :id
                """).param("id", id).param("status", status).param("reason", reason).param("expires", at(expiresAt)).update();
    }

    public void event(UUID request, String action, String reason, String actor, String role) {
        jdbc.sql("INSERT INTO verification_event (request_id, action, reason, actor_subject, actor_role) "
                        + "VALUES (:id, :action, :reason, :actor, :role)")
                .param("id", request).param("action", action).param("reason", reason).param("actor", actor).param("role", role).update();
    }

    public List<HistoryEntry> history(UUID request, boolean withActors) {
        return jdbc.sql("SELECT action, reason, actor_role, actor_subject, created_at FROM verification_event "
                        + "WHERE request_id = :id ORDER BY id")
                .param("id", request)
                .query((rs, n) -> new HistoryEntry(rs.getString(1), rs.getString(2), rs.getString(3),
                        withActors ? rs.getString(4) : null, instant(rs, "created_at"))).list();
    }

    public List<Document> documents(UUID request) {
        return jdbc.sql("SELECT id, content_type, size_bytes, created_at FROM verification_document "
                        + "WHERE request_id = :id AND confirmed_at IS NOT NULL ORDER BY created_at, id")
                .param("id", request)
                .query((rs, n) -> new Document(rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3), instant(rs, "created_at")))
                .list();
    }

    public int documentCount(UUID request) {
        return jdbc.sql("SELECT count(*) FROM verification_document WHERE request_id = :id").param("id", request)
                .query(Integer.class).single();
    }

    public void addDocument(UUID id, UUID request, String key, String contentType, int size, String uploader) {
        jdbc.sql("INSERT INTO verification_document (id, request_id, storage_key, content_type, size_bytes, uploaded_by) "
                        + "VALUES (:id, :request, :key, :type, :size, :by)")
                .param("id", id).param("request", request).param("key", key).param("type", contentType).param("size", size)
                .param("by", uploader).update();
    }

    public Optional<StoredDocument> document(UUID request, UUID id) {
        return jdbc.sql("SELECT id, storage_key, content_type, size_bytes, confirmed_at IS NOT NULL FROM verification_document "
                        + "WHERE request_id = :request AND id = :id")
                .param("request", request).param("id", id)
                .query(VerificationRepository::storedDocument).optional();
    }

    public void confirmDocument(UUID id, String key) {
        jdbc.sql("UPDATE verification_document SET confirmed_at = clock_timestamp(), storage_key = :key WHERE id = :id")
                .param("id", id).param("key", key).update();
    }

    public void deleteDocument(UUID id) {
        jdbc.sql("DELETE FROM verification_document WHERE id = :id").param("id", id).update();
    }

    /** Approvals past their date. */
    public List<UUID> dueIds(Instant now) {
        return jdbc.sql("SELECT id FROM verification_request WHERE status = 'APPROVED' AND expires_at <= :now ORDER BY expires_at, id")
                .param("now", at(now)).query(UUID.class).list();
    }

    /** The request if it is still an approval past its date, locked until the expiry is recorded. */
    public Optional<Request> lockLapsed(UUID id, Instant now) {
        return jdbc.sql(SELECT + "WHERE r.id = :id AND r.status = 'APPROVED' AND r.expires_at <= :now FOR UPDATE OF r")
                .param("id", id).param("now", at(now)).query(VerificationRepository::row).optional().map(Row::view);
    }

    /** Whether this person had a hand in the request: asked for it, added a document to it, or owns the company behind it. */
    public boolean involves(UUID request, String subject) {
        return jdbc.sql("""
                SELECT EXISTS (SELECT 1 FROM verification_request WHERE id = :id AND submitted_by = :s)
                    OR EXISTS (SELECT 1 FROM verification_event WHERE request_id = :id AND actor_subject = :s
                               AND actor_role IN ('business', 'pro'))
                    OR EXISTS (SELECT 1 FROM verification_document WHERE request_id = :id AND uploaded_by = :s)
                    OR EXISTS (SELECT 1 FROM verification_request r JOIN partner_member m ON m.partner_id = r.partner_id
                               WHERE r.id = :id AND m.subject = :s AND m.role = 'OWNER')
                    OR EXISTS (SELECT 1 FROM verification_request r JOIN specialist sp ON sp.id = r.subject_id
                               WHERE r.id = :id AND r.subject_type = 'specialist' AND sp.subject = :s)
                """).param("id", request).param("s", subject).query(Boolean.class).single();
    }

    /** What a person's erasure reaches: specialist requests and unsubmitted company drafts they started or added to. Locked. */
    public List<Row> erasable(String subject, Instant now) {
        return jdbc.sql(SELECT + "WHERE (r.subject_type = 'specialist' OR r.status IN ('DRAFT', 'CANCELLED')) AND (r.submitted_by = :s "
                        + "OR EXISTS (SELECT 1 FROM verification_document d WHERE d.request_id = r.id AND d.uploaded_by = :s)) "
                        + "FOR UPDATE OF r")
                .param("s", subject).param("now", at(now)).query(VerificationRepository::row).list();
    }

    /** Every file this person added to a request, confirmed or not. */
    public List<StoredDocument> uploadedBy(UUID request, String subject) {
        return documents(" AND uploaded_by = :s", spec -> spec.param("s", subject), request);
    }

    /** Every stored document of a request, confirmed or not. */
    public List<StoredDocument> stored(UUID request) {
        return documents("", spec -> spec, request);
    }

    private List<StoredDocument> documents(String condition, UnaryOperator<JdbcClient.StatementSpec> params, UUID request) {
        return params.apply(jdbc.sql("SELECT id, storage_key, content_type, size_bytes, confirmed_at IS NOT NULL "
                        + "FROM verification_document WHERE request_id = :id" + condition).param("id", request))
                .query(VerificationRepository::storedDocument).list();
    }

    private static StoredDocument storedDocument(ResultSet rs, int n) throws SQLException {
        return new StoredDocument(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getInt(4), rs.getBoolean(5));
    }

    /** Removes what identifies the person from one request and its history; type, statuses and dates stay. */
    public void erase(UUID request) {
        jdbc.sql("""
                UPDATE verification_request SET subject_name = 'erased',
                       decision_reason = CASE WHEN status IN ('REJECTED', 'REVOKED') THEN 'erased' END,
                       version = version + 1, updated_at = clock_timestamp()
                WHERE id = :id
                """).param("id", request).update();
        jdbc.sql("UPDATE verification_event SET reason = NULL WHERE request_id = :id AND reason IS NOT NULL").param("id", request).update();
    }

    public void forgetActor(String subject) {
        jdbc.sql("UPDATE verification_event SET actor_subject = 'erased' WHERE actor_subject = :s").param("s", subject).update();
        jdbc.sql("UPDATE verification_request SET submitted_by = 'erased' WHERE submitted_by = :s").param("s", subject).update();
        jdbc.sql("UPDATE verification_document SET uploaded_by = 'erased' WHERE uploaded_by = :s").param("s", subject).update();
    }
}
