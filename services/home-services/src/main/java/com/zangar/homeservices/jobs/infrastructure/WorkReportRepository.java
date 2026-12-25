package com.zangar.homeservices.jobs.infrastructure;

import com.zangar.homeservices.jobs.application.WorkReportDtos.MasterComment;
import com.zangar.homeservices.jobs.application.WorkReportDtos.StageView;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.booking.infrastructure.BookingRepository.iso;

@Repository
public class WorkReportRepository {
    public static final int MAX_STAGES = 12;

    private final JdbcClient jdbc;

    public WorkReportRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static String ts(java.sql.ResultSet rs, int col) throws java.sql.SQLException {
        OffsetDateTime t = rs.getObject(col, OffsetDateTime.class);
        return t == null ? null : iso(t);
    }

    private static final String STAGE_SELECT = "SELECT id, position, title, status, created_at, started_at, done_at FROM order_stage ";

    private static StageView stageRow(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new StageView(rs.getObject(1, UUID.class), rs.getInt(2), rs.getString(3), rs.getString(4), ts(rs, 5), ts(rs, 6), ts(rs, 7));
    }

    public List<StageView> stages(UUID booking) {
        return jdbc.sql(STAGE_SELECT + "WHERE booking_id = :b ORDER BY position").param("b", booking).query(WorkReportRepository::stageRow).list();
    }

    public Optional<StageView> stage(UUID booking, UUID stage) {
        return jdbc.sql(STAGE_SELECT + "WHERE booking_id = :b AND id = :id").param("b", booking).param("id", stage)
                .query(WorkReportRepository::stageRow).optional();
    }

    public Optional<StageView> stageByKey(UUID booking, String key) {
        return jdbc.sql(STAGE_SELECT + "WHERE booking_id = :b AND idempotency_key = :k").param("b", booking).param("k", key)
                .query(WorkReportRepository::stageRow).optional();
    }

    public int stageCount(UUID booking) {
        return jdbc.sql("SELECT count(*) FROM order_stage WHERE booking_id = :b").param("b", booking).query(Integer.class).single();
    }

    public UUID insertStage(UUID booking, String title, String key, String role) {
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                INSERT INTO order_stage(id, booking_id, position, title, idempotency_key, created_by_role)
                VALUES (:id, :b, (SELECT coalesce(max(position), 0) + 1 FROM order_stage WHERE booking_id = :b), :t, :k, :r)""")
                .param("id", id).param("b", booking).param("t", title).param("k", key).param("r", role).update();
        return id;
    }

    public void updateStage(UUID stage, String title, String status) {
        jdbc.sql("""
                UPDATE order_stage SET title = coalesce(CAST(:t AS text), title), status = coalesce(CAST(:s AS text), status),
                  started_at = CASE WHEN CAST(:s AS text) IS NOT NULL AND started_at IS NULL THEN current_timestamp ELSE started_at END,
                  done_at = CASE WHEN CAST(:s AS text) = 'done' THEN current_timestamp ELSE done_at END
                WHERE id = :id""")
                .param("t", title).param("s", status).param("id", stage).update();
    }

    public Optional<MasterComment> masterComment(UUID booking) {
        return jdbc.sql("SELECT comment, updated_role, updated_at FROM order_work_note WHERE booking_id = :b").param("b", booking)
                .query((rs, n) -> new MasterComment(rs.getString(1), rs.getString(2), ts(rs, 3))).optional();
    }

    public void upsertMasterComment(UUID booking, String comment, String role) {
        jdbc.sql("""
                INSERT INTO order_work_note(booking_id, comment, updated_role) VALUES (:b, :c, :r)
                ON CONFLICT (booking_id) DO UPDATE SET comment = :c, updated_role = :r, updated_at = current_timestamp""")
                .param("b", booking).param("c", comment).param("r", role).update();
    }
}
