package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.marketing.application.BudgetModels.Confirmation;
import com.zangar.homeservices.marketing.application.BudgetModels.SpendEntry;
import com.zangar.homeservices.marketing.application.BudgetModels.SpendInput;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The append-only registers of real advertising spend and of owner spend confirmations. */
@Repository
public class SpendRepository {
    private static final String COLUMNS = """
            SELECT id, spent_on, amount_tenge, channel, campaign_id, city, service, source, source_note, corrects_id, created_by, created_at
            FROM mkt_ad_spend""";

    private final JdbcClient jdbc;

    SpendRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static SpendEntry entry(ResultSet rs) throws SQLException {
        return new SpendEntry(rs.getLong(1), rs.getDate(2).toLocalDate().toString(), rs.getLong(3), rs.getString(4),
                rs.getObject(5, UUID.class), rs.getString(6), rs.getString(7), rs.getString(8), rs.getString(9),
                rs.getObject(10, Long.class), rs.getString(11), rs.getObject(12, OffsetDateTime.class).toString());
    }

    public Optional<SpendEntry> find(long id) {
        return jdbc.sql(COLUMNS + " WHERE id = :id").param("id", id).query((rs, n) -> entry(rs)).optional();
    }

    public Optional<SpendEntry> byIdempotencyKey(String key) {
        return jdbc.sql(COLUMNS + " WHERE idempotency_key = :k").param("k", key).query((rs, n) -> entry(rs)).optional();
    }

    public List<SpendEntry> month(LocalDate month) {
        return jdbc.sql(COLUMNS + " WHERE spent_on >= :from AND spent_on < :to ORDER BY id DESC LIMIT 500")
                .param("from", month).param("to", month.plusMonths(1)).query((rs, n) -> entry(rs)).list();
    }

    public long insertManual(SpendInput in, String actor) {
        return jdbc.sql("""
                INSERT INTO mkt_ad_spend (spent_on, amount_tenge, channel, campaign_id, city, service, source, source_note, corrects_id, idempotency_key, created_by)
                VALUES (:on, :a, :ch, :c, :city, :svc, 'manual', :note, :corrects, :key, :by) RETURNING id""")
                .param("on", in.spentOn()).param("a", in.amountTenge()).param("ch", in.channel()).param("c", in.campaignId())
                .param("city", in.city()).param("svc", in.service()).param("note", in.sourceNote().strip())
                .param("corrects", in.correctsId()).param("key", in.idempotencyKey()).param("by", actor)
                .query(Long.class).single();
    }

    /** An entry's amount after all of its corrections. */
    public long net(long id) {
        return jdbc.sql("SELECT coalesce(sum(amount_tenge), 0) FROM mkt_ad_spend WHERE id = :id OR corrects_id = :id")
                .param("id", id).query(Long.class).single();
    }

    public long campaignTotal(UUID campaignId) {
        return jdbc.sql("SELECT coalesce(sum(amount_tenge), 0) FROM mkt_ad_spend WHERE campaign_id = :c")
                .param("c", campaignId).query(Long.class).single();
    }

    /** Spend of one month per budget scope. */
    public Map<BudgetRepository.Key, Long> actuals(LocalDate month) {
        Map<BudgetRepository.Key, Long> out = new HashMap<>();
        jdbc.sql("""
                WITH m AS (SELECT * FROM mkt_ad_spend WHERE spent_on >= :from AND spent_on < :to)
                SELECT 'global', '', sum(amount_tenge) FROM m HAVING count(*) > 0
                UNION ALL SELECT 'channel', channel, sum(amount_tenge) FROM m GROUP BY channel
                UNION ALL SELECT 'city', city, sum(amount_tenge) FROM m WHERE city IS NOT NULL GROUP BY city
                UNION ALL SELECT 'service', service, sum(amount_tenge) FROM m WHERE service IS NOT NULL GROUP BY service
                UNION ALL SELECT 'campaign', campaign_id::text, sum(amount_tenge) FROM m WHERE campaign_id IS NOT NULL GROUP BY campaign_id""")
                .param("from", month).param("to", month.plusMonths(1))
                .query(rs -> {
                    out.put(new BudgetRepository.Key(rs.getString(1), rs.getString(2)), rs.getLong(3));
                });
        return out;
    }

    /** The campaign history id of the last content edit, 0 when it was never edited. */
    public long lastEdit(UUID campaignId) {
        return jdbc.sql("SELECT coalesce(max(id), 0) FROM mkt_campaign_event WHERE campaign_id = :c AND action = 'update'")
                .param("c", campaignId).query(Long.class).single();
    }

    public Optional<Confirmation> confirmation(UUID campaignId, String contentHash) {
        return jdbc.sql("""
                SELECT id, campaign_id, amount_tenge, note, confirmed_by, confirmed_at FROM mkt_spend_confirmation
                WHERE campaign_id = :c AND content_hash = :h""").param("c", campaignId).param("h", contentHash)
                .query((rs, n) -> new Confirmation(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getLong(3),
                        rs.getString(4), rs.getString(5), rs.getObject(6, OffsetDateTime.class).toString())).optional();
    }

    public void insertConfirmation(UUID campaignId, String contentHash, long amount, String note, String actor) {
        jdbc.sql("""
                INSERT INTO mkt_spend_confirmation (id, campaign_id, content_hash, amount_tenge, note, confirmed_by)
                VALUES (:id, :c, :h, :a, :n, :by)""")
                .param("id", UUID.randomUUID()).param("c", campaignId).param("h", contentHash).param("a", amount)
                .param("n", note).param("by", actor).update();
    }
}
