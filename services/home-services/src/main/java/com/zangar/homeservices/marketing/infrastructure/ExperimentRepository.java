package com.zangar.homeservices.marketing.infrastructure;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import tools.jackson.databind.ObjectMapper;
import com.zangar.homeservices.marketing.application.ExperimentModels.ExperimentView;
import com.zangar.homeservices.marketing.domain.ExperimentRules;

/** Experiments, assignments and their conversion counts (mkt_experiment*). */
@Repository
public class ExperimentRepository {
    /** What assignment needs of an experiment. */
    public record Running(UUID id, String status, String variants) {}

    private final JdbcClient jdbc;
    private final ObjectMapper json;

    ExperimentRepository(JdbcClient jdbc, ObjectMapper json) {
        this.jdbc = jdbc;
        this.json = json;
    }

    public boolean keyExists(String key) {
        return jdbc.sql("SELECT 1 FROM mkt_experiment WHERE key = :k").param("k", key).query(Integer.class).optional().isPresent();
    }

    public void insert(UUID id, String key, String name, UUID campaignId, String variantsJson, int minSample, String actor) {
        jdbc.sql("INSERT INTO mkt_experiment (id, key, name, campaign_id, variants, min_sample, created_by) VALUES (:id, :k, :n, :c, CAST(:v AS jsonb), :m, :a)")
                .param("id", id).param("k", key).param("n", name).param("c", campaignId).param("v", variantsJson).param("m", minSample).param("a", actor).update();
    }

    public List<UUID> ids() {
        return jdbc.sql("SELECT id FROM mkt_experiment ORDER BY created_at DESC, id").query(UUID.class).list();
    }

    public Optional<ExperimentView> find(UUID id) {
        return jdbc.sql("SELECT id, key, name, campaign_id, variants::text, min_sample, status, created_at, started_at, stopped_at FROM mkt_experiment WHERE id = :id")
                .param("id", id).query((rs, n) -> new ExperimentView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getObject(4, UUID.class),
                        parseVariants(rs.getString(5)), rs.getInt(6), rs.getString(7), rs.getObject(8, OffsetDateTime.class).toString(),
                        ts(rs.getObject(9, OffsetDateTime.class)), ts(rs.getObject(10, OffsetDateTime.class))))
                .optional();
    }

    public int start(UUID id) {
        return jdbc.sql("UPDATE mkt_experiment SET status = 'running', started_at = current_timestamp WHERE id = :id AND status = 'draft'").param("id", id).update();
    }

    public int stop(UUID id) {
        return jdbc.sql("UPDATE mkt_experiment SET status = 'stopped', stopped_at = current_timestamp WHERE id = :id AND status = 'running'").param("id", id).update();
    }

    public Optional<Running> findByKey(String key) {
        return jdbc.sql("SELECT id, status, variants::text FROM mkt_experiment WHERE key = :k").param("k", key)
                .query((rs, n) -> new Running(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3))).optional();
    }

    public Optional<String> assignedVariant(UUID experimentId, String subject) {
        return jdbc.sql("SELECT variant FROM mkt_experiment_assignment WHERE experiment_id = :e AND subject = :s")
                .param("e", experimentId).param("s", subject).query(String.class).optional();
    }

    public void insertAssignment(UUID experimentId, String subject, String variant) {
        jdbc.sql("INSERT INTO mkt_experiment_assignment (experiment_id, subject, variant) VALUES (:e, :s, :v) ON CONFLICT DO NOTHING")
                .param("e", experimentId).param("s", subject).param("v", variant).update();
    }

    /** Conversion is a succeeded payment after the assignment (and before the stop, when stopped). */
    public List<ExperimentRules.Count> conversionCounts(UUID id, OffsetDateTime stoppedAt) {
        return jdbc.sql("""
                SELECT a.variant, count(*), count(*) FILTER (WHERE EXISTS (
                    SELECT 1 FROM payment_intent p WHERE p.consumer_subject = a.subject AND p.status IN ('succeeded', 'partially_refunded')
                      AND p.created_at >= a.assigned_at AND p.created_at <= coalesce(CAST(:stop AS timestamptz), now())))
                FROM mkt_experiment_assignment a WHERE a.experiment_id = :id GROUP BY a.variant""")
                .param("id", id).param("stop", stoppedAt)
                .query((rs, n) -> new ExperimentRules.Count(rs.getString(1), rs.getLong(2), rs.getLong(3))).list();
    }

    public List<ExperimentRules.Variant> parseVariants(String s) {
        try {
            return json.readValue(s, new tools.jackson.core.type.TypeReference<List<ExperimentRules.Variant>>() {});
        } catch (RuntimeException e) {
            throw new IllegalStateException("corrupt variants", e);
        }
    }

    private static String ts(OffsetDateTime t) { return t == null ? null : t.toString(); }
}
