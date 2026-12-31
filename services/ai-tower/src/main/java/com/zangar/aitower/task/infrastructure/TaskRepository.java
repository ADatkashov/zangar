package com.zangar.aitower.task.infrastructure;

import static com.zangar.aitower.shared.Db.array;
import static com.zangar.aitower.shared.Db.instant;
import static com.zangar.aitower.shared.Db.list;
import static com.zangar.aitower.shared.Db.ts;

import com.zangar.aitower.governance.domain.Risk;
import com.zangar.aitower.task.domain.Review;
import com.zangar.aitower.task.domain.Task;
import com.zangar.aitower.task.domain.TaskStatus;
import com.zangar.aitower.task.domain.TaskType;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class TaskRepository {
    private final JdbcClient jdbc;

    TaskRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public void add(Task t) {
        jdbc.sql("""
                INSERT INTO task (id, type, title, description, initiator, assignee_id, parent_id, depth, priority,
                                  acceptance, resources, risk, status, created_at, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """).params(t.id(), t.type().name(), t.title(), t.description(), t.initiator(), t.assigneeId(), t.parentId(),
                t.depth(), t.priority(), t.acceptance(), array(t.resources()), t.risk().name(), t.status().name(),
                ts(t.createdAt()), ts(t.updatedAt())).update();
    }

    public Optional<Task> get(UUID id) {
        return jdbc.sql("SELECT * FROM task WHERE id = ?").param(id).query((rs, i) -> task(rs)).optional();
    }

    /** Row lock for a state change. */
    public Optional<Task> lock(UUID id) {
        return jdbc.sql("SELECT * FROM task WHERE id = ? FOR UPDATE").param(id).query((rs, i) -> task(rs)).optional();
    }

    public List<Task> all() {
        return jdbc.sql("SELECT * FROM task ORDER BY seq DESC LIMIT 500").query((rs, i) -> task(rs)).list();
    }

    public long children(UUID parentId) {
        return jdbc.sql("SELECT count(*) FROM task WHERE parent_id = ?").param(parentId).query(Long.class).single();
    }

    public void depend(UUID taskId, UUID dependsOn) {
        jdbc.sql("INSERT INTO task_dependency (task_id, depends_on_id) VALUES (?, ?) ON CONFLICT DO NOTHING")
                .params(taskId, dependsOn).update();
    }

    /** True when {@code from} already depends, directly or not, on {@code target}. */
    public boolean dependsOn(UUID from, UUID target) {
        return jdbc.sql("""
                WITH RECURSIVE upstream (id) AS (
                    SELECT depends_on_id FROM task_dependency WHERE task_id = ?
                    UNION SELECT d.depends_on_id FROM task_dependency d JOIN upstream u ON d.task_id = u.id)
                SELECT count(*) FROM upstream WHERE id = ?
                """).params(from, target).query(Long.class).single() > 0;
    }

    public List<UUID> dependencies(UUID taskId) {
        return jdbc.sql("SELECT depends_on_id FROM task_dependency WHERE task_id = ?").param(taskId).query(UUID.class).list();
    }

    public boolean dependenciesMet(UUID taskId) {
        return jdbc.sql("""
                SELECT count(*) FROM task_dependency d JOIN task t ON t.id = d.depends_on_id
                WHERE d.task_id = ? AND t.status NOT IN ('ACCEPTED', 'DONE')
                """).param(taskId).query(Long.class).single() == 0;
    }

    public void update(UUID id, TaskStatus status, String blocker, Instant now) {
        jdbc.sql("UPDATE task SET status = ?, blocker = ?, updated_at = ? WHERE id = ?")
                .params(status.name(), blocker, ts(now), id).update();
    }

    public void assign(UUID id, String agentId, Instant now) {
        jdbc.sql("UPDATE task SET assignee_id = ?, status = 'ASSIGNED', blocker = NULL, updated_at = ? WHERE id = ?")
                .params(agentId, ts(now), id).update();
    }

    public void prioritise(UUID id, int priority, Instant now) {
        jdbc.sql("UPDATE task SET priority = ?, updated_at = ? WHERE id = ?").params(priority, ts(now), id).update();
    }

    public void attempted(UUID id, Instant now) {
        jdbc.sql("UPDATE task SET attempts = attempts + 1, status = 'IN_PROGRESS', blocker = NULL, updated_at = ? WHERE id = ?")
                .params(ts(now), id).update();
    }

    public void delayUntil(UUID id, Instant notBefore) {
        jdbc.sql("UPDATE task SET not_before = ? WHERE id = ?").params(ts(notBefore), id).update();
    }

    /** Assigned tasks of one agent that are due and whose dependencies are met, most urgent first. */
    public List<Task> runnable(String agentId, Instant now) {
        return jdbc.sql("""
                SELECT * FROM task t WHERE t.assignee_id = ? AND t.status = 'ASSIGNED'
                    AND (t.not_before IS NULL OR t.not_before <= ?)
                    AND NOT EXISTS (SELECT 1 FROM task_dependency d JOIN task u ON u.id = d.depends_on_id
                                    WHERE d.task_id = t.id AND u.status NOT IN ('ACCEPTED', 'DONE'))
                ORDER BY t.priority, t.seq LIMIT 200 FOR UPDATE SKIP LOCKED
                """).params(agentId, ts(now)).query((rs, i) -> task(rs)).list();
    }

    public Map<String, Long> countByStatus() {
        return jdbc.sql("SELECT status, count(*) AS n FROM task GROUP BY status")
                .query((rs, i) -> Map.entry(rs.getString("status"), rs.getLong("n"))).list().stream()
                .collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
    }

    public void addReview(Review r) {
        jdbc.sql("INSERT INTO review (id, task_id, run_id, reviewer, verdict, note, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)")
                .params(r.id(), r.taskId(), r.runId(), r.reviewer(), r.verdict(), r.note(), ts(r.createdAt())).update();
    }

    public List<Review> reviews(UUID taskId) {
        return jdbc.sql("SELECT * FROM review WHERE task_id = ? ORDER BY created_at").param(taskId).query(Review.class).list();
    }

    private static Task task(ResultSet rs) throws SQLException {
        return new Task(rs.getObject("id", UUID.class), rs.getLong("seq"), TaskType.valueOf(rs.getString("type")),
                rs.getString("title"), rs.getString("description"), rs.getString("initiator"), rs.getString("assignee_id"),
                rs.getObject("parent_id", UUID.class), rs.getInt("depth"), rs.getInt("priority"), rs.getString("acceptance"),
                list(rs, "resources"), Risk.valueOf(rs.getString("risk")), TaskStatus.valueOf(rs.getString("status")),
                rs.getString("blocker"), rs.getInt("attempts"), instant(rs, "not_before"), instant(rs, "created_at"),
                instant(rs, "updated_at"));
    }
}
