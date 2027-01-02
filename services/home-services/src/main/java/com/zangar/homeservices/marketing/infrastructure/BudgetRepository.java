package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.marketing.application.BudgetModels.JournalEntry;
import com.zangar.homeservices.marketing.application.BudgetModels.StopState;
import com.zangar.homeservices.marketing.domain.PaidChannels;
import java.sql.Date;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Monthly budget limits, their append-only journal and the emergency stop row. */
@Repository
public class BudgetRepository {
    public record Key(String scope, String key) {}

    private final JdbcClient jdbc;

    BudgetRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Map<Key, Long> limits(LocalDate month) {
        Map<Key, Long> out = new HashMap<>();
        jdbc.sql("SELECT scope, scope_key, amount_tenge FROM mkt_budget_limit WHERE month = :m").param("m", month)
                .query(rs -> {
                    out.put(new Key(rs.getString(1), rs.getString(2)), rs.getLong(3));
                });
        return out;
    }

    public Optional<Long> limit(Key key, LocalDate month) {
        return jdbc.sql("SELECT amount_tenge FROM mkt_budget_limit WHERE scope = :s AND scope_key = :k AND month = :m")
                .param("s", key.scope()).param("k", key.key()).param("m", month).query(Long.class).optional();
    }

    public void setLimit(Key key, LocalDate month, long amount, String actor) {
        jdbc.sql("""
                INSERT INTO mkt_budget_limit (scope, scope_key, month, amount_tenge, updated_by) VALUES (:s, :k, :m, :a, :by)
                ON CONFLICT (scope, scope_key, month) DO UPDATE SET amount_tenge = :a, updated_by = :by, updated_at = current_timestamp""")
                .param("s", key.scope()).param("k", key.key()).param("m", month).param("a", amount).param("by", actor).update();
    }

    public void journal(String action, Key key, LocalDate month, UUID campaignId, Long oldAmount, Long newAmount, String note,
                        String actor) {
        jdbc.sql("""
                INSERT INTO mkt_budget_journal (action, scope, scope_key, month, campaign_id, old_amount_tenge, new_amount_tenge, note, actor_subject)
                VALUES (:ac, :s, :k, :m, :c, :o, :n, :note, :by)""")
                .param("ac", action).param("s", key == null ? null : key.scope()).param("k", key == null ? null : key.key())
                .param("m", month).param("c", campaignId).param("o", oldAmount).param("n", newAmount).param("note", note)
                .param("by", actor).update();
    }

    public List<JournalEntry> journal() {
        return jdbc.sql("""
                SELECT id, action, scope, scope_key, month, campaign_id, old_amount_tenge, new_amount_tenge, note, actor_subject, created_at
                FROM mkt_budget_journal ORDER BY id DESC LIMIT 300""")
                .query((rs, n) -> {
                    Date month = rs.getDate(5);
                    return new JournalEntry(rs.getLong(1), rs.getString(2), rs.getString(3), rs.getString(4),
                            month == null ? null : month.toLocalDate().toString().substring(0, 7), rs.getObject(6, UUID.class),
                            rs.getObject(7, Long.class), rs.getObject(8, Long.class), rs.getString(9), rs.getString(10),
                            rs.getObject(11, OffsetDateTime.class).toString());
                }).list();
    }

    public StopState stop() {
        return jdbc.sql("SELECT engaged, reason, changed_by, changed_at FROM mkt_emergency_stop WHERE id = 1")
                .query((rs, n) -> new StopState(rs.getBoolean(1), rs.getString(2), rs.getString(3),
                        rs.getObject(4, OffsetDateTime.class).toString(), List.of())).single();
    }

    /** Shared by concurrent launches; excludes budget changes and emergency stop switches until the transaction ends. */
    public void lockStopShared() {
        jdbc.sql("SELECT id FROM mkt_emergency_stop WHERE id = 1 FOR SHARE").query(Integer.class).single();
    }

    /** One writer of budgets, spend, confirmations or the stop switch at a time, and no launch in flight. */
    public void lockStopExclusive() {
        jdbc.sql("SELECT id FROM mkt_emergency_stop WHERE id = 1 FOR UPDATE").query(Integer.class).single();
    }

    public void setStop(boolean engaged, String reason, String actor) {
        jdbc.sql("UPDATE mkt_emergency_stop SET engaged = :e, reason = :r, changed_by = :a, changed_at = current_timestamp WHERE id = 1")
                .param("e", engaged).param("r", reason).param("a", actor).update();
    }

    public List<UUID> activePaidCampaigns() {
        return jdbc.sql("SELECT id FROM mkt_campaign WHERE status = 'ACTIVE' AND channel IN (:channels) ORDER BY id")
                .param("channels", PaidChannels.all()).query(UUID.class).list();
    }
}
