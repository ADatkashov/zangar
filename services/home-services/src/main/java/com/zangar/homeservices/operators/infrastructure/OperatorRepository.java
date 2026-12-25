package com.zangar.homeservices.operators.infrastructure;

import com.zangar.homeservices.operators.application.AdminDtos.OperatorView;
import java.time.OffsetDateTime;
import java.util.Arrays;
import java.util.List;
import java.util.Optional;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Operator assignments (control_operator). */
@Repository
public class OperatorRepository {
    private static final String COLUMNS = "subject, display_name, role, active, invited_by, created_at, updated_at, deactivated_at";

    private static final String FILTER = """
            WHERE (CAST(:role AS text) IS NULL OR role = :role) AND (CAST(:active AS boolean) IS NULL OR active = :active)
              AND (:q = '' OR strpos(lower(subject), lower(:q)) > 0 OR strpos(lower(display_name), lower(:q)) > 0)""";

    private final JdbcClient db;

    OperatorRepository(JdbcClient db) {
        this.db = db;
    }

    public Optional<String> activeRole(String subject) {
        return db.sql("SELECT role FROM control_operator WHERE subject = :s AND active").param("s", subject)
                .query(String.class).optional();
    }

    public List<List<Object>> exportRows(String role, Boolean active, String q, int limit) {
        return db.sql("SELECT " + COLUMNS + " FROM control_operator " + FILTER + " ORDER BY created_at, subject LIMIT " + limit)
                .param("role", role).param("active", active).param("q", q)
                .query((rs, i) -> {
                    OperatorView o = view(rs);
                    return Arrays.<Object>asList(o.subject(), o.displayName(), o.role(), o.active(), o.invitedBy(), o.createdAt(), o.deactivatedAt());
                }).list();
    }

    public long count(String role, Boolean active, String q) {
        return db.sql("SELECT count(*) FROM control_operator " + FILTER).param("role", role).param("active", active)
                .param("q", q).query(Long.class).single();
    }

    public List<OperatorView> page(String role, Boolean active, String q, int limit, int offset) {
        return db.sql("SELECT " + COLUMNS + " FROM control_operator " + FILTER + " ORDER BY created_at, subject LIMIT :n OFFSET :o")
                .param("role", role).param("active", active).param("q", q).param("n", limit).param("o", offset)
                .query((rs, i) -> view(rs)).list();
    }

    public void insert(String subject, String displayName, String role, String invitedBy) {
        db.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, :n, :r, :by)")
                .param("s", subject).param("n", displayName).param("r", role).param("by", invitedBy).update();
    }

    public void updateRole(String subject, String role) {
        db.sql("UPDATE control_operator SET role = :r, updated_at = clock_timestamp() WHERE subject = :s")
                .param("r", role).param("s", subject).update();
    }

    public void deactivate(String subject) {
        db.sql("UPDATE control_operator SET active = false, deactivated_at = clock_timestamp(), updated_at = clock_timestamp() WHERE subject = :s")
                .param("s", subject).update();
    }

    public void activate(String subject) {
        db.sql("UPDATE control_operator SET active = true, deactivated_at = NULL, updated_at = clock_timestamp() WHERE subject = :s")
                .param("s", subject).update();
    }

    public Optional<OperatorView> lock(String subject) {
        return db.sql("SELECT " + COLUMNS + " FROM control_operator WHERE subject = :s FOR UPDATE").param("s", subject)
                .query((rs, i) -> view(rs)).optional();
    }

    /** Active super admins other than {@code except}, locked in a fixed order. */
    public long lockOtherSuperAdmins(String except) {
        return db.sql("SELECT count(*) FROM (SELECT subject FROM control_operator WHERE role = 'super_admin' AND active AND subject <> :s ORDER BY subject FOR UPDATE) t")
                .param("s", except).query(Long.class).single();
    }

    public OperatorView load(String subject) {
        return db.sql("SELECT " + COLUMNS + " FROM control_operator WHERE subject = :s").param("s", subject).query((rs, i) -> view(rs)).single();
    }

    private static OperatorView view(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new OperatorView(rs.getString("subject"), rs.getString("display_name"), rs.getString("role"), rs.getBoolean("active"),
                rs.getString("invited_by"), iso(rs, "created_at"), iso(rs, "updated_at"), iso(rs, "deactivated_at"));
    }

    static String iso(java.sql.ResultSet rs, String column) throws java.sql.SQLException {
        OffsetDateTime t = rs.getObject(column, OffsetDateTime.class);
        return t == null ? null : t.toInstant().toString();
    }
}
