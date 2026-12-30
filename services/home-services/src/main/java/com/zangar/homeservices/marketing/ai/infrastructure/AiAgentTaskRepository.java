package com.zangar.homeservices.marketing.ai.infrastructure;

import com.zangar.homeservices.marketing.ai.application.AiModels.AgentTask;
import com.zangar.homeservices.marketing.ai.application.AiModels.TaskFilter;
import com.zangar.homeservices.web.ControlPage;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Types;
import java.time.OffsetDateTime;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Agent tasks and their results (mkt_ai_agent_task). Texts arrive here already redacted. */
@Repository
public class AiAgentTaskRepository {
    private static final String SELECT = """
            SELECT t.id, t.agent, t.action, t.status, t.output, t.mock, t.requires_approval, t.injection_suspected, t.failure_code,
                   t.requested_by, t.created_at, t.review_status, t.reviewed_by, t.reviewed_at, t.review_note, i.id
            FROM mkt_ai_agent_task t LEFT JOIN mkt_content_item i ON i.source_task_id = t.id""";

    private static final String FILTER = " " + """
             WHERE (:agent::text IS NULL OR t.agent = :agent) AND (:status::text IS NULL OR t.status = :status)
              -- Only a successful draft can be reviewed: a failed or unfinished one is not in the review queue.
              AND (:review::text IS NULL OR (t.review_status = :review AND (:review <> 'PENDING' OR t.status = 'SUCCEEDED')))""";

    private final JdbcClient jdbc;

    AiAgentTaskRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public void insertPending(UUID id, String agent, String action, String brief, boolean requiresApproval, boolean suspicious,
                              String actor) {
        jdbc.sql("""
                INSERT INTO mkt_ai_agent_task (id, agent, action, status, brief_redacted, requires_approval, injection_suspected,
                    requested_by, review_status)
                VALUES (:id, :agent, :action, 'PENDING', :brief, :req, :inj, :by, :review)""")
                .param("id", id).param("agent", agent).param("action", action)
                .param("brief", brief.length() > 2000 ? brief.substring(0, 2000) : brief).param("req", requiresApproval)
                .param("inj", suspicious).param("by", actor).param("review", requiresApproval ? "PENDING" : "NOT_REQUIRED").update();
    }

    public void complete(UUID id, String status, String output, boolean mock, String failureCode) {
        jdbc.sql("""
                UPDATE mkt_ai_agent_task SET status = :s, output = :o, mock = :m, failure_code = :f, completed_at = current_timestamp
                WHERE id = :id""").param("s", status).param("o", output, Types.VARCHAR).param("m", mock)
                .param("f", failureCode, Types.VARCHAR).param("id", id).update();
    }

    /** Locks the task until the caller's transaction ends. */
    public void lock(UUID id) {
        jdbc.sql("SELECT 1 FROM mkt_ai_agent_task WHERE id = :id FOR UPDATE").param("id", id).query(Integer.class).optional();
    }

    public void review(UUID id, String decision, String actor, String note) {
        jdbc.sql("""
                UPDATE mkt_ai_agent_task SET review_status = :d, reviewed_by = :a, reviewed_at = current_timestamp, review_note = :n
                WHERE id = :id""").param("d", decision).param("a", actor).param("n", note, Types.VARCHAR).param("id", id).update();
    }

    public Optional<AgentTask> find(UUID id) {
        return jdbc.sql(SELECT + " WHERE t.id = :id").param("id", id).query((rs, n) -> map(rs)).optional();
    }

    public ControlPage<AgentTask> page(TaskFilter f, int limit, int offset) {
        long total = filtered("SELECT count(*) FROM mkt_ai_agent_task t" + FILTER, f).query(Long.class).single();
        var items = filtered(SELECT + FILTER + " ORDER BY t.created_at DESC, t.id LIMIT :limit OFFSET :offset", f)
                .param("limit", limit).param("offset", offset).query((rs, n) -> map(rs)).list();
        return new ControlPage<>(total, items);
    }

    private JdbcClient.StatementSpec filtered(String sql, TaskFilter f) {
        return jdbc.sql(sql).param("agent", f.agent(), Types.VARCHAR).param("status", f.status(), Types.VARCHAR)
                .param("review", f.reviewStatus(), Types.VARCHAR);
    }

    private static AgentTask map(ResultSet rs) throws SQLException {
        OffsetDateTime reviewed = rs.getObject(14, OffsetDateTime.class);
        return new AgentTask(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5),
                rs.getBoolean(6), true, rs.getBoolean(7), rs.getBoolean(8), rs.getString(9), rs.getString(10),
                rs.getObject(11, OffsetDateTime.class).toString(), rs.getString(12), rs.getString(13),
                reviewed == null ? null : reviewed.toString(), rs.getString(15), rs.getObject(16, UUID.class));
    }
}
