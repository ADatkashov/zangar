package com.zangar.homeservices.marketing.ai.infrastructure;

import java.time.OffsetDateTime;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import com.zangar.homeservices.marketing.ai.application.AiModels.Settings;
import com.zangar.homeservices.marketing.ai.application.AiModels.SettingsInput;

/** Owner AI settings, runs and token usage (mkt_ai_setting, mkt_ai_run, mkt_ai_usage). */
@Repository
public class AiAssistantRepository {
    private final JdbcClient jdbc;

    AiAssistantRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Settings settings() {
        return jdbc.sql("""
                SELECT autonomy_level, emergency_stop, external_ops_enabled, autopilot_enabled, monthly_limit_micro_usd,
                       max_daily_spend_tenge, max_total_spend_tenge, updated_by, updated_at FROM mkt_ai_setting WHERE id = 1
                """).query((rs, n) -> new Settings(rs.getInt(1), rs.getBoolean(2), rs.getBoolean(3), rs.getBoolean(4), rs.getLong(5),
                rs.getLong(6), rs.getLong(7), rs.getString(8), rs.getObject(9, OffsetDateTime.class).toString())).single();
    }

    public void updateSettings(SettingsInput in, String actor) {
        jdbc.sql("""
                UPDATE mkt_ai_setting SET autonomy_level = :l, emergency_stop = :e, external_ops_enabled = :x, autopilot_enabled = :a,
                    monthly_limit_micro_usd = :m, max_daily_spend_tenge = :d, max_total_spend_tenge = :t, updated_by = :u,
                    updated_at = current_timestamp WHERE id = 1
                """).param("l", in.autonomyLevel()).param("e", in.emergencyStop()).param("x", in.externalOpsEnabled())
                .param("a", in.autopilotEnabled()).param("m", in.monthlyLimitMicroUsd()).param("d", in.maxDailySpendTenge())
                .param("t", in.maxTotalSpendTenge()).param("u", actor).update();
    }

    public long costSince(OffsetDateTime from) {
        return jdbc.sql("SELECT coalesce(sum(cost_micro_usd), 0) FROM mkt_ai_usage WHERE created_at >= :f")
                .param("f", from).query(Long.class).single();
    }

    public long runsSince(OffsetDateTime from) {
        return jdbc.sql("SELECT count(*) FROM mkt_ai_run WHERE created_at >= :f").param("f", from).query(Long.class).single();
    }

    public long mockRunsSince(OffsetDateTime from) {
        return jdbc.sql("SELECT count(*) FROM mkt_ai_run WHERE created_at >= :f AND mock").param("f", from).query(Long.class).single();
    }

    public void insertRun(UUID id, String purpose, String promptId, int promptVersion, String provider, String model, boolean mock, String status,
                          String failure, boolean injection, String brief, UUID campaignId, String actor) {
        jdbc.sql("""
                INSERT INTO mkt_ai_run (id, purpose, prompt_id, prompt_version, provider, model, mock, status, failure_code, injection_flag,
                    brief_redacted, campaign_id, requested_by)
                VALUES (:id, :pu, :pi, :pv, :pr, :m, :mock, :s, :f, :inj, :b, :c, :a)
                """).param("id", id).param("pu", purpose).param("pi", promptId).param("pv", promptVersion).param("pr", provider).param("m", model)
                .param("mock", mock).param("s", status).param("f", failure).param("inj", injection)
                .param("b", brief.length() > 2000 ? brief.substring(0, 2000) : brief).param("c", campaignId).param("a", actor).update();
    }

    public void insertUsage(UUID runId, String provider, String model, int inputTokens, int outputTokens, long costMicroUsd) {
        jdbc.sql("INSERT INTO mkt_ai_usage (run_id, provider, model, input_tokens, output_tokens, cost_micro_usd) VALUES (:r, :p, :m, :i, :o, :c)")
                .param("r", runId).param("p", provider).param("m", model).param("i", inputTokens)
                .param("o", outputTokens).param("c", costMicroUsd).update();
    }
}
