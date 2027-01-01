package com.zangar.homeservices.trust.infrastructure;

import com.zangar.homeservices.shared.Shards;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.trust.application.TrustDtos.CaseEvent;
import com.zangar.homeservices.trust.application.TrustDtos.CaseView;
import com.zangar.homeservices.trust.application.TrustDtos.RuleView;
import com.zangar.homeservices.trust.application.TrustDtos.SignalView;
import com.zangar.homeservices.trust.domain.RuleMode;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Rule versions, signals and fraud cases, plus the counts the rules are computed from. */
@Repository
public class FraudRepository {
    public record Observation(String subject, int observed) {}

    /** Per rule: subjects with at least {@code :threshold} occurrences since {@code :since}. */
    private static final java.util.Map<String, String> COUNTS = java.util.Map.of(
            "client_booking_burst", """
                    SELECT consumer_subject AS subject, count(*) AS n FROM booking_request
                    WHERE created_at > :since GROUP BY 1""",
            "client_cancellation_burst", """
                    SELECT actor_subject AS subject, count(*) AS n FROM booking_event
                    WHERE created_at > :since AND action = 'cancel' AND actor_role = 'consumer' GROUP BY 1""",
            "repeated_access_denied", """
                    SELECT actor_subject AS subject, count(*) AS n FROM security_event
                    WHERE occurred_at > :since AND type = 'access_denied' GROUP BY 1""",
            "client_dispute_burst", """
                    SELECT consumer_subject AS subject, count(*) AS n FROM dispute
                    WHERE created_at > :since AND opened_by = 'consumer' GROUP BY 1""");

    /** Per rule: the newest occurrences counted for one subject, as time and reference (ids and codes only). */
    private static final java.util.Map<String, String> FACTS = java.util.Map.of(
            "client_booking_burst", """
                    SELECT created_at AS at, 'order ' || id AS ref FROM booking_request
                    WHERE consumer_subject = :subject AND created_at > :since
                      AND status <> 'declined'""",
            "client_cancellation_burst", """
                    SELECT created_at AS at, 'order ' || booking_id AS ref FROM booking_event
                    WHERE actor_subject = :subject AND created_at > :since AND action = 'cancel' AND actor_role = 'consumer'""",
            "repeated_access_denied", """
                    SELECT occurred_at AS at, action AS ref FROM security_event
                    WHERE actor_subject = :subject AND occurred_at > :since AND type = 'access_denied'""",
            "client_dispute_burst", """
                    SELECT created_at AS at, 'dispute ' || id AS ref FROM dispute
                    WHERE consumer_subject = :subject AND created_at > :since AND opened_by = 'consumer'""");
    private static final int FACT_LIMIT = 20;

    private final JdbcClient db;

    private final Shards shards;

    FraudRepository(JdbcClient db, Shards shards) {
        this.db = db;
        this.shards = shards;
    }

    /** Held until commit: one evaluation at a time across instances. */
    public void lockEvaluation() {
        db.sql("SELECT pg_advisory_xact_lock(hashtextextended('risk_evaluation', 0))").query((rs, i) -> 0).single();
    }

    /** The rule in force, read on the primary shard, which owns the rules, also while an order of another is written. */
    public RuleView ruleInForce(String key) {
        JdbcClient primary = shards.several() ? JdbcClient.create(shards.router().sideDataSource(shards.primary())) : db;
        return primary.sql("SELECT * FROM risk_rule WHERE rule_key = :k ORDER BY version DESC LIMIT 1").param("k", key)
                .query((rs, i) -> rule(rs)).single();
    }

    public boolean severalShards() {
        return shards.several();
    }

    /** Held until the order's transaction ends. */
    public void lockSubject(String subject) {
        db.sql("SELECT pg_advisory_xact_lock(hashtextextended('risk_subject:' || :s, 0))").param("s", subject).query(rs -> {});
    }

    /** Occurrences of one subject since a moment, over every shard. */
    public long count(String ruleKey, String subject, OffsetDateTime since) {
        String sql = "SELECT count(*) FROM (" + FACTS.get(ruleKey) + ") f";
        return everyDatabase().stream().mapToLong(d -> d.sql(sql).param("subject", subject).param("since", since)
                .query(Long.class).single()).sum();
    }

    /** The newest counted occurrences, "time reference"; at most twenty. */
    public List<String> facts(String ruleKey, String subject, OffsetDateTime since) {
        String sql = "SELECT at, ref FROM (" + FACTS.get(ruleKey) + ") f ORDER BY at DESC, ref LIMIT " + FACT_LIMIT;
        return everyDatabase().stream().flatMap(d -> d.sql(sql).param("subject", subject).param("since", since)
                        .query((rs, i) -> time(rs, "at") + " " + rs.getString("ref")).list().stream())
                .sorted(java.util.Comparator.reverseOrder()).limit(FACT_LIMIT).toList();
    }

    private List<JdbcClient> everyDatabase() {
        return shards.several()
                ? shards.codes().stream().map(c -> JdbcClient.create(shards.router().sideDataSource(c))).toList()
                : List.of(db);
    }

    public void erase(String subject) {
        for (String statement : new String[] {
                "DELETE FROM fraud_case_event WHERE case_id IN (SELECT id FROM fraud_case WHERE subject_id = :s)",
                "DELETE FROM fraud_case WHERE subject_id = :s",
                "DELETE FROM risk_signal WHERE subject_id = :s"}) {
            db.sql(statement).param("s", subject).update();
        }
    }

    public List<RuleView> currentRules() {
        return db.sql("SELECT DISTINCT ON (rule_key) * FROM risk_rule ORDER BY rule_key, version DESC")
                .query((rs, i) -> rule(rs)).list();
    }

    public List<RuleView> history(String key) {
        return db.sql("SELECT * FROM risk_rule WHERE rule_key = :k ORDER BY version DESC").param("k", key)
                .query((rs, i) -> rule(rs)).list();
    }

    public void insertRule(RuleView r) {
        db.sql("""
                INSERT INTO risk_rule (rule_key, version, mode, threshold, window_minutes, reason, changed_by)
                VALUES (:k, :v, :mode, :t, :w, :reason, :by)""")
                .param("k", r.key()).param("v", r.version()).param("mode", r.mode()).param("t", r.threshold())
                .param("w", r.windowMinutes()).param("reason", r.reason()).param("by", r.changedBy()).update();
    }

    public List<Observation> observe(String ruleKey, int threshold, OffsetDateTime since) {
        String counts = COUNTS.get(ruleKey);
        if (counts == null) return List.of();
        if (shards.several()) return observeAcross(counts, threshold, since);
        return db.sql("SELECT subject, n FROM (" + counts + ") c WHERE n >= :threshold ORDER BY n DESC, subject LIMIT 500")
                .param("since", since).param("threshold", threshold)
                .query((rs, i) -> new Observation(rs.getString("subject"), rs.getInt("n"))).list();
    }

    /**
     * Orders and denials are written on the shard that served them, so a subject's occurrences are added up over every
     * shard before the threshold applies. A shard that cannot answer fails the run: a partial count would miss signals.
     */
    private List<Observation> observeAcross(String counts, int threshold, OffsetDateTime since) {
        java.util.Map<String, Integer> totals = new java.util.HashMap<>();
        for (String code : shards.codes()) {
            JdbcClient.create(shards.router().sideDataSource(code)).sql("SELECT subject, n FROM (" + counts + ") c")
                    .param("since", since)
                    .query(rs -> { totals.merge(rs.getString("subject"), rs.getInt("n"), Integer::sum); });
        }
        return totals.entrySet().stream().filter(e -> e.getValue() >= threshold)
                .map(e -> new Observation(e.getKey(), e.getValue()))
                .sorted(java.util.Comparator.comparingInt(Observation::observed).reversed().thenComparing(Observation::subject))
                .limit(500).toList();
    }

    public boolean signalled(RuleView rule, String subject, OffsetDateTime since) {
        return db.sql("""
                SELECT EXISTS (SELECT 1 FROM risk_signal WHERE rule_key = :k AND rule_version = :v AND subject_id = :s
                               AND created_at > :since)""")
                .param("k", rule.key()).param("v", rule.version()).param("s", subject).param("since", since)
                .query(Boolean.class).single();
    }

    public long insertSignal(RuleView rule, Observation o, String explanation, List<String> facts, OffsetDateTime now) {
        return db.sql("""
                INSERT INTO risk_signal (rule_key, rule_version, subject_id, observed, threshold, window_minutes, explanation,
                                         facts, created_at)
                VALUES (:k, :v, :s, :o, :t, :w, :e, :facts, :now) RETURNING id""")
                .param("facts", facts.toArray(String[]::new))
                .param("k", rule.key()).param("v", rule.version()).param("s", o.subject()).param("o", o.observed())
                .param("t", rule.threshold()).param("w", rule.windowMinutes()).param("e", explanation).param("now", now)
                .query(Long.class).single();
    }

    /** False when an open case for this rule and subject already exists. */
    public boolean openCase(UUID id, String ruleKey, String subject, long signal, OffsetDateTime now) {
        return db.sql("""
                INSERT INTO fraud_case (id, rule_key, subject_id, signal_id, status, created_at, updated_at)
                VALUES (:id, :k, :s, :signal, 'OPEN', :now, :now)
                ON CONFLICT (rule_key, subject_id) WHERE status = 'OPEN' DO NOTHING""")
                .param("id", id).param("k", ruleKey).param("s", subject).param("signal", signal).param("now", now).update() == 1;
    }

    /** 0 when the case is not open any more. */
    public int decide(UUID id, String status) {
        return db.sql("UPDATE fraud_case SET status = :st, updated_at = clock_timestamp() WHERE id = :id AND status = 'OPEN'")
                .param("st", status).param("id", id).update();
    }

    public void appendCaseEvent(UUID id, String status, String reason, String actor) {
        db.sql("INSERT INTO fraud_case_event (case_id, status, reason, actor_subject) VALUES (:c, :st, :r, :a)")
                .param("c", id).param("st", status).param("r", reason).param("a", actor).update();
    }

    public Optional<CaseView> findCase(UUID id) {
        return db.sql("SELECT * FROM fraud_case WHERE id = :id").param("id", id).query((rs, i) -> fraudCase(rs)).optional();
    }

    private static final String CASE_WHERE = """
             WHERE (CAST(:status AS text) IS NULL OR status = :status) AND (CAST(:rule AS text) IS NULL OR rule_key = :rule)""";

    public long countCases(String status, String rule) {
        return db.sql("SELECT count(*) FROM fraud_case " + CASE_WHERE).param("status", status).param("rule", rule)
                .query(Long.class).single();
    }

    public List<CaseView> cases(String status, String rule, int limit, int offset) {
        return db.sql("SELECT * FROM fraud_case " + CASE_WHERE + " ORDER BY created_at DESC, id LIMIT :n OFFSET :o")
                .param("status", status).param("rule", rule).param("n", limit).param("o", offset)
                .query((rs, i) -> fraudCase(rs)).list();
    }

    public long openCases() {
        return countCases("OPEN", null);
    }

    public List<SignalView> signals(String ruleKey, String subject) {
        return db.sql("SELECT * FROM risk_signal WHERE rule_key = :k AND subject_id = :s ORDER BY id DESC LIMIT 50")
                .param("k", ruleKey).param("s", subject)
                .query((rs, i) -> new SignalView(rs.getLong("id"), rs.getString("rule_key"), rs.getInt("rule_version"),
                        rs.getInt("observed"), rs.getInt("threshold"), rs.getInt("window_minutes"), rs.getString("explanation"),
                        List.of((String[]) rs.getArray("facts").getArray()), time(rs, "created_at"))).list();
    }

    public List<CaseEvent> caseHistory(UUID id) {
        return db.sql("SELECT * FROM fraud_case_event WHERE case_id = :c ORDER BY id").param("c", id)
                .query((rs, i) -> new CaseEvent(rs.getLong("id"), rs.getString("status"), rs.getString("reason"),
                        rs.getString("actor_subject"), time(rs, "created_at"))).list();
    }

    private static RuleView rule(ResultSet rs) throws SQLException {
        return new RuleView(rs.getString("rule_key"), rs.getInt("version"), rs.getString("mode"), rs.getInt("threshold"),
                rs.getInt("window_minutes"), rs.getString("reason"), rs.getString("changed_by"), time(rs, "created_at"),
                RuleMode.ENFORCEABLE.contains(rs.getString("rule_key")));
    }

    private static CaseView fraudCase(ResultSet rs) throws SQLException {
        return new CaseView(rs.getObject("id", UUID.class), rs.getString("rule_key"), rs.getString("subject_id"),
                rs.getString("status"), time(rs, "created_at"), time(rs, "updated_at"));
    }

    private static String time(ResultSet rs, String column) throws SQLException {
        return WireTime.iso(rs.getObject(column, OffsetDateTime.class));
    }
}
