package com.zangar.homeservices.analytics.infrastructure;

import com.zangar.homeservices.analytics.application.TemplateModels.Params;
import com.zangar.homeservices.analytics.application.TemplateModels.Template;
import com.zangar.homeservices.web.ControlAudit;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Repository;
import tools.jackson.databind.ObjectMapper;

/** Saved report templates; parameters are stored as JSON. */
@Repository
public class ReportTemplateRepository {
    private final JdbcClient jdbc;
    private final ObjectMapper mapper;

    ReportTemplateRepository(JdbcClient jdbc, ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.mapper = mapper;
    }

    public List<Template> list() {
        return jdbc.sql("SELECT id, name, report_type, params::text, created_at FROM analytics_report_template ORDER BY lower(name), id LIMIT 100")
                .query((rs, n) -> new Template(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        mapper.readValue(rs.getString(4), Params.class), rs.getObject(5, OffsetDateTime.class).toString())).list();
    }

    public long count() {
        return jdbc.sql("SELECT count(*) FROM analytics_report_template").query(Long.class).single();
    }

    /** Throws {@code DuplicateKeyException} when the name is taken. */
    public void insert(UUID id, String name, String type, Params params, String actor) {
        jdbc.sql("INSERT INTO analytics_report_template (id, name, report_type, params, created_by) VALUES (:id, :n, :t, CAST(:p AS jsonb), :a)")
                .param("id", id).param("n", name).param("t", type).param("p", mapper.writeValueAsString(params)).param("a", actor).update();
    }

    public int delete(UUID id) {
        return jdbc.sql("DELETE FROM analytics_report_template WHERE id = :id").param("id", id).update();
    }

    public void audit(Jwt actor, String action, UUID id) {
        ControlAudit.record(jdbc, actor, action, id);
    }
}
