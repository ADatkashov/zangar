package com.zangar.homeservices.operators.application;

import com.zangar.homeservices.operators.application.AdminDtos.*;
import com.zangar.homeservices.operators.domain.OperatorRole;
import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Administrators section (ADR-016): list, invite by subject, role change, deactivate, activate. Every write is audited. */
@Service
public class AdminService {
    private static final String COLUMNS = "subject, display_name, role, active, invited_by, created_at, updated_at, deactivated_at";

    private final JdbcClient db;
    private final OperatorDirectory directory;
    private final ControlAuditLog audit;

    public AdminService(JdbcClient db, OperatorDirectory directory, ControlAuditLog audit) {
        this.db = db;
        this.directory = directory;
        this.audit = audit;
    }

    private static final String FILTER = """
            WHERE (CAST(:role AS text) IS NULL OR role = :role) AND (CAST(:active AS boolean) IS NULL OR active = :active)
              AND (:q = '' OR strpos(lower(subject), lower(:q)) > 0 OR strpos(lower(display_name), lower(:q)) > 0)""";

    static final int EXPORT_MAX = 5_000;

    public record Export(List<String> header, List<List<Object>> rows, boolean truncated) {}

    /** The operator list under the same filters as CSV (ref 129). Audited; only what the list itself shows. */
    @Transactional
    public Export export(Jwt actor, String role, Boolean active, String q) {
        List<List<Object>> rows = db.sql("SELECT " + COLUMNS + " FROM control_operator " + FILTER + " ORDER BY created_at, subject LIMIT " + (EXPORT_MAX + 1))
                .param("role", role).param("active", active).param("q", q)
                .query((rs, i) -> {
                    OperatorView o = view(rs);
                    return Arrays.<Object>asList(o.subject(), o.displayName(), o.role(), o.active(), o.invitedBy(), o.createdAt(), o.deactivatedAt());
                }).list();
        boolean truncated = rows.size() > EXPORT_MAX;
        audit.record(actor, callerRole(actor), "operator.exported", "operator", "all", null,
                Map.of("rows", Math.min(rows.size(), EXPORT_MAX)), null);
        return new Export(List.of("subject", "display_name", "role", "active", "invited_by", "created_at", "deactivated_at"),
                truncated ? rows.subList(0, EXPORT_MAX) : rows, truncated);
    }

    public OperatorPage list(String role, Boolean active, String q, int limit, int offset) {
        long total = db.sql("SELECT count(*) FROM control_operator " + FILTER).param("role", role).param("active", active)
                .param("q", q).query(Long.class).single();
        var items = db.sql("SELECT " + COLUMNS + " FROM control_operator " + FILTER + " ORDER BY created_at, subject LIMIT :n OFFSET :o")
                .param("role", role).param("active", active).param("q", q).param("n", limit).param("o", offset)
                .query((rs, i) -> view(rs)).list();
        return new OperatorPage(total, items, directory.bootstrapSubjects().stream().sorted().toList());
    }

    @Transactional
    public OperatorView invite(Jwt actor, InviteOperator req) {
        OperatorRole role = parse(req.role());
        String subject = req.subject().strip();
        if (directory.isBootstrap(subject)) {
            throw new ApiException(HttpStatus.CONFLICT, "bootstrap_subject", "A bootstrap super admin is managed by deployment configuration");
        }
        try {
            db.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, :n, :r, :by)")
                    .param("s", subject).param("n", req.displayName().strip()).param("r", role.code()).param("by", actor.getSubject()).update();
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "operator_exists", "This subject is already an operator; change its role or activate it");
        }
        audit.record(actor, callerRole(actor), "operator.invited", "operator", subject, null, state(role.code(), true), null);
        return load(subject);
    }

    @Transactional
    public OperatorView changeRole(Jwt actor, String subject, ChangeRole req) {
        OperatorRole role = parse(req.role());
        var current = lock(actor, subject);
        if (current.role().equals(role.code())) return current;
        if (current.active() && "super_admin".equals(current.role())) requireAnotherSuperAdmin(subject);
        db.sql("UPDATE control_operator SET role = :r, updated_at = clock_timestamp() WHERE subject = :s")
                .param("r", role.code()).param("s", subject).update();
        audit.record(actor, callerRole(actor), "operator.role_changed", "operator", subject,
                state(current.role(), current.active()), state(role.code(), current.active()), req.reason());
        return load(subject);
    }

    @Transactional
    public OperatorView deactivate(Jwt actor, String subject, Reason req) {
        var current = lock(actor, subject);
        if (!current.active()) return current;
        if ("super_admin".equals(current.role())) requireAnotherSuperAdmin(subject);
        db.sql("UPDATE control_operator SET active = false, deactivated_at = clock_timestamp(), updated_at = clock_timestamp() WHERE subject = :s")
                .param("s", subject).update();
        audit.record(actor, callerRole(actor), "operator.deactivated", "operator", subject,
                state(current.role(), true), state(current.role(), false), reason(req));
        return load(subject);
    }

    @Transactional
    public OperatorView activate(Jwt actor, String subject, Reason req) {
        var current = lock(actor, subject);
        if (current.active()) return current;
        db.sql("UPDATE control_operator SET active = true, deactivated_at = NULL, updated_at = clock_timestamp() WHERE subject = :s")
                .param("s", subject).update();
        audit.record(actor, callerRole(actor), "operator.activated", "operator", subject,
                state(current.role(), false), state(current.role(), true), reason(req));
        return load(subject);
    }

    /** Locks the target row; refuses self-service changes and the immutable bootstrap subjects. */
    private OperatorView lock(Jwt actor, String subject) {
        if (subject.equals(actor.getSubject())) {
            throw new ApiException(HttpStatus.CONFLICT, "self_change_forbidden", "You cannot change your own access");
        }
        if (directory.isBootstrap(subject)) {
            throw new ApiException(HttpStatus.CONFLICT, "bootstrap_subject", "A bootstrap super admin is managed by deployment configuration");
        }
        return db.sql("SELECT " + COLUMNS + " FROM control_operator WHERE subject = :s FOR UPDATE").param("s", subject)
                .query((rs, i) -> view(rs)).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "operator_not_found", "No such operator"));
    }

    /** Super admins are locked in a fixed order so two concurrent demotions cannot both pass the check. */
    private void requireAnotherSuperAdmin(String except) {
        long others = db.sql("SELECT count(*) FROM (SELECT subject FROM control_operator WHERE role = 'super_admin' AND active AND subject <> :s ORDER BY subject FOR UPDATE) t")
                .param("s", except).query(Long.class).single();
        if (others == 0 && directory.bootstrapSubjects().isEmpty()) {
            throw new ApiException(HttpStatus.CONFLICT, "last_super_admin", "At least one active super admin must remain");
        }
    }

    private OperatorView load(String subject) {
        return db.sql("SELECT " + COLUMNS + " FROM control_operator WHERE subject = :s").param("s", subject).query((rs, i) -> view(rs)).single();
    }

    private OperatorRole callerRole(Jwt actor) {
        return directory.roleOf(actor.getSubject()).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied"));
    }

    private static OperatorRole parse(String code) {
        return OperatorRole.fromCode(code).orElseThrow(() -> new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "unknown_role",
                "Role must be one of super_admin, support, finance, catalog, analyst"));
    }

    private static String reason(Reason r) { return r == null ? null : r.reason(); }

    private static Map<String, Object> state(String role, boolean active) { return Map.of("role", role, "active", active); }

    private static OperatorView view(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new OperatorView(rs.getString("subject"), rs.getString("display_name"), rs.getString("role"), rs.getBoolean("active"),
                rs.getString("invited_by"), iso(rs, "created_at"), iso(rs, "updated_at"), iso(rs, "deactivated_at"));
    }

    public static String iso(java.sql.ResultSet rs, String column) throws java.sql.SQLException {
        OffsetDateTime t = rs.getObject(column, OffsetDateTime.class);
        return t == null ? null : t.toInstant().toString();
    }

}
