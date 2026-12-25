package com.zangar.homeservices.analytics.application;

import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import tools.jackson.databind.ObjectMapper;

/** Saved report parameters (slot 096 "Шаблоны"). Only filters are stored; the period is chosen when the template is used. */
@Service
public class ReportTemplateService {
    static final int MAX_TEMPLATES = 50;

    public record Params(String group, String city, UUID categoryId, UUID partnerId, List<String> statuses, Boolean paidOnly) {}

    public record Template(UUID id, String name, String type, Params params, String createdAt) {}

    private final JdbcClient jdbc;
    private final ObjectMapper mapper;

    ReportTemplateService(JdbcClient jdbc, ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.mapper = mapper;
    }

    public List<Template> list() {
        return jdbc.sql("SELECT id, name, report_type, params::text, created_at FROM analytics_report_template ORDER BY lower(name), id LIMIT 100")
                .query((rs, n) -> new Template(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        mapper.readValue(rs.getString(4), Params.class), rs.getObject(5, OffsetDateTime.class).toString())).list();
    }

    public Template create(String actor, String name, String type, Params params) {
        String n = name == null ? "" : name.strip();
        if (n.isEmpty() || n.length() > 80) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_name", "Template name must be 1 to 80 characters");
        // The same validation as a real report run; a dummy period satisfies the period rule.
        OffsetDateTime now = OffsetDateTime.now();
        ReportFilter checked = ReportFilter.of(type, now.minusDays(1), now, params.group(), params.city(), params.categoryId(), params.partnerId(),
                params.statuses(), Boolean.TRUE.equals(params.paidOnly()));
        Params clean = new Params(checked.group(), checked.city(), checked.categoryId(), checked.partnerId(), checked.statuses(), checked.paidOnly());
        long count = jdbc.sql("SELECT count(*) FROM analytics_report_template").query(Long.class).single();
        if (count >= MAX_TEMPLATES) throw new ApiException(HttpStatus.CONFLICT, "template_limit", "Too many report templates");
        UUID id = UUID.randomUUID();
        try {
            jdbc.sql("INSERT INTO analytics_report_template (id, name, report_type, params, created_by) VALUES (:id, :n, :t, CAST(:p AS jsonb), :a)")
                    .param("id", id).param("n", n).param("t", checked.type()).param("p", mapper.writeValueAsString(clean)).param("a", actor).update();
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "template_exists", "A template with this name already exists");
        }
        return new Template(id, n, checked.type(), clean, OffsetDateTime.now().toString());
    }

    public void delete(UUID id) {
        if (jdbc.sql("DELETE FROM analytics_report_template WHERE id = :id").param("id", id).update() == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "template_not_found", "Report template not found");
        }
    }
}
