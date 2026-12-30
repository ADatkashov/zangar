package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.shared.WireTime;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import com.zangar.homeservices.marketing.application.AutomationModels.DeadLetter;
import com.zangar.homeservices.marketing.application.AutomationModels.FollowupTask;
import com.zangar.homeservices.marketing.application.AutomationModels.RunResult;
import com.zangar.homeservices.marketing.application.AutomationModels.RunView;

/** The execution queue, its dead letters, the run history and the follow-up tasks. */
@Repository
public class AutomationJobRepository {
    public record Job(UUID id, UUID automationId, int version, String subjectType, String subjectRef, String occurrenceKey, int attempts,
                      OffsetDateTime dueAt) {}

    private final JdbcClient jdbc;

    AutomationJobRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /**
     * Takes one due job (or one whose worker died) and counts the attempt. Concurrent workers skip each other's rows; a disabled
     * scenario or the emergency stop yields nothing, so it takes effect before the next job.
     */
    public Optional<Job> claim(UUID automationId, OffsetDateTime now) {
        return jdbc.sql("""
                UPDATE mkt_automation_job SET status = 'running', attempts = attempts + 1, locked_until = :lock, updated_at = current_timestamp
                WHERE id = (
                    SELECT j.id FROM mkt_automation_job j WHERE j.automation_id = :a
                      AND ((j.status = 'pending' AND j.next_attempt_at <= :now) OR (j.status = 'running' AND j.locked_until < :now))
                      AND EXISTS (SELECT 1 FROM mkt_automation a WHERE a.id = j.automation_id AND a.enabled)
                      AND NOT (SELECT emergency_stop FROM mkt_automation_control WHERE id = 1)
                    ORDER BY j.next_attempt_at FOR UPDATE SKIP LOCKED LIMIT 1)
                RETURNING id, automation_id, version, subject_type, subject_ref, occurrence_key, attempts, due_at""")
                .param("a", automationId).param("now", now).param("lock", now.plusMinutes(10))
                .query((rs, n) -> new Job(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getInt(3), rs.getString(4),
                        rs.getString(5), rs.getString(6), rs.getInt(7), rs.getObject(8, OffsetDateTime.class)))
                .optional();
    }

    public void finish(UUID id, String status, String outcome) {
        jdbc.sql("UPDATE mkt_automation_job SET status = :s, outcome = :o, locked_until = NULL, updated_at = current_timestamp WHERE id = :id")
                .param("s", status).param("o", outcome).param("id", id).update();
    }

    /** Back to the queue; a postponement (quiet hours, cap, delivery not available) gives the attempt back. */
    public void reschedule(UUID id, OffsetDateTime at, String outcome, boolean attemptSpent) {
        jdbc.sql("""
                UPDATE mkt_automation_job SET status = 'pending', next_attempt_at = :at, outcome = :o, locked_until = NULL,
                       attempts = attempts - :refund, updated_at = current_timestamp WHERE id = :id""")
                .param("at", at).param("o", outcome).param("refund", attemptSpent ? 0 : 1).param("id", id).update();
    }

    public List<DeadLetter> deadLetters() {
        return jdbc.sql("""
                SELECT id, automation_id, version, subject_type, attempts, outcome, updated_at FROM mkt_automation_job
                WHERE status = 'dead' ORDER BY updated_at DESC LIMIT 200""")
                .query((rs, n) -> new DeadLetter(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getInt(3), rs.getString(4),
                        rs.getInt(5), rs.getString(6), WireTime.iso(rs.getObject(7, OffsetDateTime.class))))
                .list();
    }

    public int requeue(UUID id, OffsetDateTime now) {
        return jdbc.sql("""
                UPDATE mkt_automation_job SET status = 'pending', attempts = 0, next_attempt_at = :now, due_at = :now, outcome = 'requeued',
                       updated_at = current_timestamp WHERE id = :id AND status = 'dead'""").param("now", now).param("id", id).update();
    }

    public void addRun(UUID automationId, int version, String actor, RunResult r) {
        jdbc.sql("""
                INSERT INTO mkt_automation_run (id, automation_id, version, actor_subject, enrolled, sent, tasks_created, skipped, deferred, failed, dead)
                VALUES (gen_random_uuid(), :a, :v, :by, :e, :s, :t, :sk, :d, :f, :x)""")
                .param("a", automationId).param("v", version).param("by", actor).param("e", r.enrolled()).param("s", r.sent())
                .param("t", r.tasksCreated()).param("sk", r.skipped()).param("d", r.deferred()).param("f", r.failed()).param("x", r.dead()).update();
    }

    public List<RunView> runs(UUID automationId) {
        return jdbc.sql("""
                SELECT id, version, actor_subject, enrolled, sent, tasks_created, skipped, deferred, failed, dead, created_at
                FROM mkt_automation_run WHERE automation_id = :a ORDER BY created_at DESC LIMIT 100""")
                .param("a", automationId)
                .query((rs, n) -> new RunView(rs.getObject(1, UUID.class), rs.getInt(2), rs.getString(3),
                        new RunResult(rs.getInt(4), rs.getInt(5), rs.getInt(6), rs.getInt(7), rs.getInt(8), rs.getInt(9), rs.getInt(10)),
                        WireTime.iso(rs.getObject(11, OffsetDateTime.class))))
                .list();
    }

    public void createTask(Job job, String title) {
        jdbc.sql("""
                INSERT INTO mkt_followup_task (id, automation_id, job_id, subject_type, subject_ref, title)
                VALUES (gen_random_uuid(), :a, :j, :t, :r, :title) ON CONFLICT (job_id) DO NOTHING""")
                .param("a", job.automationId()).param("j", job.id()).param("t", job.subjectType()).param("r", job.subjectRef())
                .param("title", title).update();
    }

    public List<FollowupTask> tasks(String status) {
        return jdbc.sql("""
                SELECT id, automation_id, subject_type, subject_ref, title, status, created_at, closed_at FROM mkt_followup_task
                WHERE status = :s ORDER BY created_at DESC LIMIT 200""").param("s", status).query((rs, n) -> task(rs)).list();
    }

    public Optional<FollowupTask> task(UUID id) {
        return jdbc.sql("SELECT id, automation_id, subject_type, subject_ref, title, status, created_at, closed_at FROM mkt_followup_task WHERE id = :id")
                .param("id", id).query((rs, n) -> task(rs)).optional();
    }

    public int closeTask(UUID id, String status, String actor) {
        return jdbc.sql("UPDATE mkt_followup_task SET status = :s, closed_by = :a, closed_at = current_timestamp WHERE id = :id AND status = 'open'")
                .param("s", status).param("a", actor).param("id", id).update();
    }

    private static FollowupTask task(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new FollowupTask(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4), rs.getString(5),
                rs.getString(6), WireTime.iso(rs.getObject(7, OffsetDateTime.class)), WireTime.isoOrNull(rs.getObject(8, OffsetDateTime.class)));
    }
}
