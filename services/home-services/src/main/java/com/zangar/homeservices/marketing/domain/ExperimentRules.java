package com.zangar.homeservices.marketing.domain;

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

/**
 * A/B experiment rules: variant definition, deterministic assignment (SHA-256 of experiment id and subject) and the advisory
 * analysis. No verdict is given while the experiment runs (no peeking) or while any variant is below the minimum sample.
 */
public final class ExperimentRules {
    private static final Pattern KEY = Pattern.compile("^[a-z0-9][a-z0-9_-]{2,39}$");
    private static final Pattern VARIANT = Pattern.compile("^[a-z0-9][a-z0-9_-]{0,29}$");
    /** Two-sided 95% critical z with a Bonferroni correction for 1..4 comparisons against control. */
    private static final double[] CRITICAL = {1.96, 2.24, 2.39, 2.50};

    private ExperimentRules() {}

    public record Variant(String key, int weightPercent) {}

    public record VariantResult(String variant, int weightPercent, long assigned, long converted, long conversionBasisPoints,
                                Double zScore, String verdict) {}

    public record Results(String experimentId, String key, String status, int minSample, boolean sufficientSample, String decision,
                          List<VariantResult> variants, String note) {}

    /** Assigned and converted subjects of one variant. */
    public record Count(String variant, long assigned, long converted) {}

    public static void validateDefinition(String key, String name) {
        if (key == null || !KEY.matcher(key).matches()) throw invalid("key is 3..40 lowercase letters, digits, - or _");
        if (name == null || name.isBlank() || name.length() > 120) throw invalid("name is 1..120 characters");
    }

    public static void validateVariants(List<Variant> variants) {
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

    public static int minSample(Integer requested) {
        int min = requested == null ? 100 : requested;
        if (min < 10 || min > 1_000_000) throw invalid("minSample must be 10..1000000");
        return min;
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

    public static Results analyze(UUID id, String key, String status, int minSample, List<Variant> variants, List<Count> counts) {
        Count control = counts.stream().filter(c -> c.variant().equals("control")).findFirst().orElse(new Count("control", 0, 0));
        boolean sufficient = variants.stream().allMatch(v -> counts.stream().filter(c -> c.variant().equals(v.key())).mapToLong(Count::assigned).sum() >= minSample);
        double critical = CRITICAL[Math.min(variants.size() - 1, CRITICAL.length) - 1];
        boolean decidable = sufficient && "stopped".equals(status);
        List<VariantResult> out = new ArrayList<>();
        double bestZ = 0;
        String bestVariant = null;
        for (Variant v : variants) {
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
        return new Results(id.toString(), key, status, minSample, sufficient, decision, out,
                "Advisory only; nothing is applied automatically. No verdict while running or below the minimum sample per variant; 95% two-sided z-test vs control"
                        + (variants.size() > 2 ? " with Bonferroni correction." : "."));
    }

    static Double zScore(long c1, long n1, long c2, long n2) {
        if (n1 == 0 || n2 == 0) return null;
        double p1 = (double) c1 / n1, p2 = (double) c2 / n2, p = (double) (c1 + c2) / (n1 + n2);
        double se = Math.sqrt(p * (1 - p) * (1.0 / n1 + 1.0 / n2));
        if (se == 0) return null;
        return Math.round((p2 - p1) / se * 100.0) / 100.0;
    }

    public static ApiException invalid(String m) { return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_experiment", m); }
}
