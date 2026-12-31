package com.zangar.homeservices.trust.infrastructure;

import com.zangar.homeservices.trust.application.PolicyDtos.PolicyVersion;
import com.zangar.homeservices.shared.WireTime;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Policy versions and the decisions on them; rows are only ever added. */
@Repository
public class SecurityPolicyRepository {
    private static final String SELECT = """
            SELECT v.*, d.decision, d.decided_by, d.decided_at, d.reason AS decision_reason,
                   d.decision = 'APPROVED' AND v.version = (SELECT max(a.version) FROM security_policy_decision a
                       WHERE a.policy_key = v.policy_key AND a.decision = 'APPROVED') AS in_force
            FROM security_policy_version v
            LEFT JOIN security_policy_decision d ON d.policy_key = v.policy_key AND d.version = v.version
            """;

    private final JdbcClient db;

    SecurityPolicyRepository(JdbcClient db) {
        this.db = db;
    }

    /** Newest first. */
    public List<PolicyVersion> versions(String key) {
        return db.sql(SELECT + " WHERE v.policy_key = :k ORDER BY v.version DESC").param("k", key)
                .query((rs, i) -> version(rs)).list();
    }

    public void insertVersion(PolicyVersion v) {
        db.sql("""
                INSERT INTO security_policy_version (policy_key, version, title, body, reason, restored_from, authored_by)
                VALUES (:k, :v, :t, :b, :r, :f, :a)""")
                .param("k", v.key()).param("v", v.version()).param("t", v.title()).param("b", v.body())
                .param("r", v.reason()).param("f", v.restoredFrom()).param("a", v.author()).update();
    }

    public void insertDecision(String key, int version, String decision, String reason, String decidedBy) {
        db.sql("""
                INSERT INTO security_policy_decision (policy_key, version, decision, reason, decided_by)
                VALUES (:k, :v, :d, :r, :by)""")
                .param("k", key).param("v", version).param("d", decision).param("r", reason).param("by", decidedBy).update();
    }

    private static PolicyVersion version(ResultSet rs) throws SQLException {
        String decision = rs.getString("decision");
        return new PolicyVersion(rs.getString("policy_key"), rs.getInt("version"), rs.getString("title"),
                rs.getString("body"), rs.getString("reason"), rs.getObject("restored_from", Integer.class),
                rs.getString("authored_by"), time(rs, "created_at"), decision == null ? "PENDING" : decision,
                rs.getString("decided_by"), time(rs, "decided_at"), rs.getString("decision_reason"),
                rs.getBoolean("in_force"));
    }

    private static String time(ResultSet rs, String column) throws SQLException {
        var value = rs.getObject(column, OffsetDateTime.class);
        return value == null ? null : WireTime.iso(value);
    }
}
