package com.zangar.beauty.operators.infrastructure;

import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.operators.domain.OperatorView;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Operator assignments (control_operator). */
@Repository
public class OperatorRepository {
    private static final String SELECT = "SELECT subject, display_name, role, active, invited_by, created_at, updated_at, "
            + "deactivated_at FROM control_operator ";

    private final Shards shards;
    private final JdbcClient jdbc;

    OperatorRepository(JdbcClient jdbc, Shards shards) {
        this.shards = shards;
        this.jdbc = jdbc;
    }

    public Optional<String> activeRole(String subject) {
        // Checked while another shard's transaction is open, so never through the caller's connection then.
        return shards.global().sql("SELECT role FROM control_operator WHERE subject = :s AND active").param("s", subject)
                .query(String.class).optional();
    }

    public long count() {
        return jdbc.sql("SELECT count(*) FROM control_operator").query(Long.class).single();
    }

    public List<OperatorView> page(int limit, long offset) {
        return jdbc.sql(SELECT + "ORDER BY created_at, subject LIMIT :n OFFSET :o")
                .param("n", limit).param("o", offset)
                .query((rs, i) -> view(rs)).list();
    }

    public Optional<OperatorView> find(String subject) {
        return jdbc.sql(SELECT + "WHERE subject = :s").param("s", subject).query((rs, i) -> view(rs)).optional();
    }

    public Optional<OperatorView> lock(String subject) {
        return jdbc.sql(SELECT + "WHERE subject = :s FOR UPDATE").param("s", subject).query((rs, i) -> view(rs)).optional();
    }

    /** False when the subject already has an assignment. */
    public boolean insert(String subject, String displayName, String role, String invitedBy) {
        return jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, :n, :r, :by) "
                        + "ON CONFLICT (subject) DO NOTHING")
                .param("s", subject).param("n", displayName).param("r", role).param("by", invitedBy).update() == 1;
    }

    public void updateRole(String subject, String role) {
        jdbc.sql("UPDATE control_operator SET role = :r, updated_at = clock_timestamp() WHERE subject = :s")
                .param("r", role).param("s", subject).update();
    }

    public void setActive(String subject, boolean active) {
        jdbc.sql("UPDATE control_operator SET active = :active, "
                        + "deactivated_at = CASE WHEN :active THEN NULL ELSE clock_timestamp() END, "
                        + "updated_at = clock_timestamp() WHERE subject = :s")
                .param("active", active).param("s", subject).update();
    }

    /** Active holders of a role other than {@code except}, locked in a fixed order. */
    public long lockOthers(String role, String except) {
        return jdbc.sql("SELECT count(*) FROM (SELECT subject FROM control_operator WHERE role = :r AND active "
                        + "AND subject <> :s ORDER BY subject FOR UPDATE) t")
                .param("r", role).param("s", except).query(Long.class).single();
    }

    private static OperatorView view(ResultSet rs) throws SQLException {
        return new OperatorView(rs.getString("subject"), rs.getString("display_name"), rs.getString("role"),
                rs.getBoolean("active"), rs.getString("invited_by"), rs.getObject("created_at", OffsetDateTime.class),
                rs.getObject("updated_at", OffsetDateTime.class), rs.getObject("deactivated_at", OffsetDateTime.class));
    }
}
