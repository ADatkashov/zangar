package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Pattern;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.ObjectMapper;

/**
 * A/B experiments. A subject is assigned once, deterministically (SHA-256 of experiment id and subject), so the same customer always
 * sees the same variant. Conversion is a succeeded payment after the assignment. Results are advisory: no verdict is given while the
 * experiment runs (no peeking) or while any variant is below the minimum sample; nothing is ever applied automatically.
 */
@Service
public class ExperimentService {
    private static final Pattern KEY = Pattern.compile("^[a-z0-9][a-z0-9_-]{2,39}$");
    private static final Pattern VARIANT = Pattern.compile("^[a-z0-9][a-z0-9_-]{0,29}$");
    /** Two-sided 95% critical z with a Bonferroni correction for 1..4 comparisons against control. */
    private static final double[] CRITICAL = {1.96, 2.24, 2.39, 2.50};

    public record Variant(String key, int weightPercent) {}

    public record ExperimentView(UUID id, String key, String name, UUID campaignId, List<Variant> variants, int minSample, String status,
                                 String createdAt, String startedAt, String stoppedAt) {}

    public record VariantResult(String variant, int weightPercent, long assigned, long converted, long conversionBasisPoints,
                                Double zScore, String verdict) {}

    public record Results(String experimentId, String key, String status, int minSample, boolean sufficientSample, String decision,
                          List<VariantResult> variants, String note) {}

    private final JdbcClient jdbc;
    private final ObjectMapper json;

    ExperimentService(JdbcClient jdbc, ObjectMapper json) {
        this.jdbc = jdbc;
        this.json = json;
    }

    @Transactional
    public ExperimentView create(String actor, String key, String name, UUID campaignId, List<Variant> variants, Integer minSample) {
        if (key == null || !KEY.matcher(key).matches()) throw invalid("key is 3..40 lowercase letters, digits, - or _");
        if (name == null || name.isBlank() || name.length() > 120) throw invalid("name is 1..120 characters");
        validateVariants(variants);
        int min = minSample == null ? 100 : minSample;
        if (min < 10 || min > 1_000_000) throw invalid("minSample must be 10..1000000");
        if (campaignId != null && jdbc.sql("SELECT 1 FROM mkt_campaign WHERE id = :id").param("id", campaignId).query(Integer.class).optional().isEmpty()) {
            throw invalid("Unknown campaign");
        }
        if (jdbc.sql("SELECT 1 FROM mkt_experiment WHERE key = :k").param("k", key).query(Integer.class).optional().isPresent()) {
            throw new ApiException(HttpStatus.CONFLICT, "experiment_exists", "An experiment with this key exists");
        }
        UUID id = UUID.randomUUID();
        String variantsJson;
        try {
            variantsJson = json.writeValueAsString(variants);
        } catch (RuntimeException e) {
            throw invalid("variants are not serializable");
        }
        jdbc.sql("INSERT INTO mkt_experiment (id, key, name, campaign_id, variants, min_sample, created_by) VALUES (:id, :k, :n, :c, CAST(:v AS jsonb), :m, :a)")
                .param("id", id).param("k", key).param("n", name.strip()).param("c", campaignId).param("v", variantsJson).param("m", min).param("a", actor).update();
        return get(id);
    }

    static void validateVariants(List<Variant> variants) {
        if (variants == null || variants.size() < 2 || variants.size() > 5) throw invalid("2..5 variants are required");
        if (!"control".equals(variants.get(0).key())) throw invalid("the first variant must be 'control'");
        Set<String> seen = new HashSet<>();
        int sum = 0;
        for (Variant v : variants) {
            if (v.key() == null || !VARIANT.matcher(v.key()).matches() || !seen.add(v.key())) throw invalid("variant keys are unique lowercase tokens");
            if (v.weightPercent() < 1 || v.weightPercent() > 99) throw invalid("weightPercent is 1..99");
            sum += v.weightPercent();
        }
        if (sum != 100) throw invalid("weights must sum to 100");
    }

    @Transactional(readOnly = true)
    public List<ExperimentView> list() {
        return jdbc.sql("SELECT id FROM mkt_experiment ORDER BY created_at DESC, id").query(UUID.class).list().stream().map(this::get).toList();
    }

    @Transactional(readOnly = true)
    public ExperimentView get(UUID id) {
        return jdbc.sql("SELECT id, key, name, campaign_id, variants::text, min_sample, status, created_at, started_at, stopped_at FROM mkt_experiment WHERE id = :id")
                .param("id", id).query((rs, n) -> new ExperimentView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getObject(4, UUID.class),
                        parse(rs.getString(5)), rs.getInt(6), rs.getString(7), rs.getObject(8, java.time.OffsetDateTime.class).toString(),
                        ts(rs.getObject(9, java.time.OffsetDateTime.class)), ts(rs.getObject(10, java.time.OffsetDateTime.class))))
                .optional().orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "experiment_not_found", "Experiment not found"));
    }

    @Transactional
    public ExperimentView start(UUID id) {
        int n = jdbc.sql("UPDATE mkt_experiment SET status = 'running', started_at = current_timestamp WHERE id = :id AND status = 'draft'").param("id", id).update();
        if (n == 0) { get(id); throw new ApiException(HttpStatus.CONFLICT, "invalid_transition", "Only a draft experiment can be started"); }
        return get(id);
    }

    @Transactional
    public ExperimentView stop(UUID id) {
        int n = jdbc.sql("UPDATE mkt_experiment SET status = 'stopped', stopped_at = current_timestamp WHERE id = :id AND status = 'running'").param("id", id).update();
        if (n == 0) { get(id); throw new ApiException(HttpStatus.CONFLICT, "invalid_transition", "Only a running experiment can be stopped"); }
        return get(id);
    }

    /** The stored variant for this subject, assigning on first call. A stopped or draft experiment still returns an existing assignment but never creates one. */
    @Transactional
    public String assign(String subject, String key) {
        var row = jdbc.sql("SELECT id, status, variants::text FROM mkt_experiment WHERE key = :k").param("k", key)
                .query((rs, n) -> new Object[] {rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3)}).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "experiment_not_found", "Experiment not found"));
        UUID id = (UUID) row[0];
        var existing = jdbc.sql("SELECT variant FROM mkt_experiment_assignment WHERE experiment_id = :e AND subject = :s")
                .param("e", id).param("s", subject).query(String.class).optional();
        if (existing.isPresent()) return existing.get();
        if (!"running".equals(row[1])) throw new ApiException(HttpStatus.NOT_FOUND, "experiment_not_found", "Experiment not found");
        String variant = pick(parse((String) row[2]), id, subject);
        jdbc.sql("INSERT INTO mkt_experiment_assignment (experiment_id, subject, variant) VALUES (:e, :s, :v) ON CONFLICT DO NOTHING")
                .param("e", id).param("s", subject).param("v", variant).update();
        return jdbc.sql("SELECT variant FROM mkt_experiment_assignment WHERE experiment_id = :e AND subject = :s")
                .param("e", id).param("s", subject).query(String.class).single();
    }

    public static String pick(List<Variant> variants, UUID experimentId, String subject) {
        int bucket = bucket(experimentId, subject);
        int acc = 0;
        for (Variant v : variants) {
            acc += v.weightPercent();
            if (bucket < acc) return v.key();
        }
        return variants.get(variants.size() - 1).key();
    }

    static int bucket(UUID experimentId, String subject) {
        try {
            byte[] h = MessageDigest.getInstance("SHA-256").digest((experimentId + ":" + subject).getBytes(StandardCharsets.UTF_8));
            long v = ((h[0] & 0xFFL) << 24) | ((h[1] & 0xFFL) << 16) | ((h[2] & 0xFFL) << 8) | (h[3] & 0xFFL);
            return (int) (v % 100);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    @Transactional(readOnly = true)
    public Results results(UUID id) {
        ExperimentView e = get(id);
        record Count(String variant, long assigned, long converted) {}
        List<Count> counts = jdbc.sql("""
                SELECT a.variant, count(*), count(*) FILTER (WHERE EXISTS (
                    SELECT 1 FROM payment_intent p WHERE p.consumer_subject = a.subject AND p.status IN ('succeeded', 'partially_refunded')
                      AND p.created_at >= a.assigned_at AND p.created_at <= coalesce(CAST(:stop AS timestamptz), now())))
                FROM mkt_experiment_assignment a WHERE a.experiment_id = :id GROUP BY a.variant""")
                .param("id", id).param("stop", e.stoppedAt() == null ? null : java.time.OffsetDateTime.parse(e.stoppedAt()))
                .query((rs, n) -> new Count(rs.getString(1), rs.getLong(2), rs.getLong(3))).list();
        Count control = counts.stream().filter(c -> c.variant().equals("control")).findFirst().orElse(new Count("control", 0, 0));
        boolean sufficient = e.variants().stream().allMatch(v -> counts.stream().filter(c -> c.variant().equals(v.key())).mapToLong(Count::assigned).sum() >= e.minSample());
        double critical = CRITICAL[Math.min(e.variants().size() - 1, CRITICAL.length) - 1];
        boolean decidable = sufficient && "stopped".equals(e.status());
        List<VariantResult> out = new ArrayList<>();
        double bestZ = 0;
        String bestVariant = null;
        for (Variant v : e.variants()) {
            Count c = counts.stream().filter(x -> x.variant().equals(v.key())).findFirst().orElse(new Count(v.key(), 0, 0));
            long bp = c.assigned() == 0 ? 0 : c.converted() * 10_000 / c.assigned();
            Double z = null;
            String verdict = decidable ? "no_difference" : (sufficient ? "keep_running" : "insufficient_data");
            if (v.key().equals("control")) {
                verdict = decidable ? "baseline" : verdict;
            } else if (decidable) {
                z = zScore(control.converted(), control.assigned(), c.converted(), c.assigned());
                if (z != null && z >= critical) { verdict = "better_than_control"; if (bestVariant == null || z > bestZ) { bestZ = z; bestVariant = v.key(); } }
                else if (z != null && z <= -critical) verdict = "worse_than_control";
            }
            out.add(new VariantResult(v.key(), v.weightPercent(), c.assigned(), c.converted(), bp, z, verdict));
        }
        String decision = !sufficient ? "insufficient_data" : !decidable ? "keep_running" : bestVariant != null ? "winner:" + bestVariant : "no_significant_difference";
        return new Results(id.toString(), e.key(), e.status(), e.minSample(), sufficient, decision, out,
                "Advisory only; nothing is applied automatically. No verdict while running or below the minimum sample per variant; 95% two-sided z-test vs control"
                        + (e.variants().size() > 2 ? " with Bonferroni correction." : "."));
    }

    static Double zScore(long c1, long n1, long c2, long n2) {
        if (n1 == 0 || n2 == 0) return null;
        double p1 = (double) c1 / n1, p2 = (double) c2 / n2, p = (double) (c1 + c2) / (n1 + n2);
        double se = Math.sqrt(p * (1 - p) * (1.0 / n1 + 1.0 / n2));
        if (se == 0) return null;
        return Math.round((p2 - p1) / se * 100.0) / 100.0;
    }

    private List<Variant> parse(String s) {
        try {
            return json.readValue(s, new tools.jackson.core.type.TypeReference<List<Variant>>() {});
        } catch (RuntimeException e) {
            throw new IllegalStateException("corrupt variants", e);
        }
    }

    private static String ts(java.time.OffsetDateTime t) { return t == null ? null : t.toString(); }

    private static ApiException invalid(String m) { return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_experiment", m); }
}
