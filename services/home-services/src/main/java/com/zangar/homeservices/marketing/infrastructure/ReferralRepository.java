package com.zangar.homeservices.marketing.infrastructure;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.function.UnaryOperator;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import com.zangar.homeservices.marketing.application.ReferralModels.Program;
import com.zangar.homeservices.marketing.application.ReferralModels.ProgramInput;
import com.zangar.homeservices.marketing.application.ReferralModels.ReferralView;

/** Referral program, codes, referrals and rewards (mkt_referral*). */
@Repository
public class ReferralRepository {
    public record Attached(UUID id, String referrer, String status) {}

    private final JdbcClient jdbc;

    ReferralRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Program program() {
        return jdbc.sql("SELECT referrer_reward_tenge, referee_reward_tenge, min_order_tenge, max_rewarded_per_referrer, reward_valid_days, "
                + "updated_by, updated_at FROM mkt_referral_program WHERE id = 1").query((rs, n) -> new Program(rs.getLong(1), rs.getLong(2),
                rs.getLong(3), rs.getInt(4), rs.getInt(5), rs.getString(6), rs.getObject(7, OffsetDateTime.class).toString())).single();
    }

    public void updateProgram(ProgramInput in, String actor) {
        jdbc.sql("UPDATE mkt_referral_program SET referrer_reward_tenge = :a, referee_reward_tenge = :b, min_order_tenge = :c, "
                        + "max_rewarded_per_referrer = :d, reward_valid_days = :e, updated_by = :u, updated_at = current_timestamp WHERE id = 1")
                .param("a", in.referrerRewardTenge()).param("b", in.refereeRewardTenge()).param("c", in.minOrderTenge())
                .param("d", in.maxRewardedPerReferrer()).param("e", in.rewardValidDays()).param("u", actor).update();
    }

    public Optional<String> codeOf(String subject) {
        return jdbc.sql("SELECT code FROM mkt_referral_code WHERE consumer_subject = :s").param("s", subject).query(String.class).optional();
    }

    public void insertCode(String subject, String code) {
        jdbc.sql("INSERT INTO mkt_referral_code (consumer_subject, code) VALUES (:s, :c)").param("s", subject).param("c", code).update();
    }

    public Optional<String> ownerOf(String code) {
        return jdbc.sql("SELECT consumer_subject FROM mkt_referral_code WHERE code = :c").param("c", code).query(String.class).optional();
    }

    public long attachedCount(String referrer) {
        return jdbc.sql("SELECT count(*) FROM mkt_referral WHERE referrer_subject = :s AND status <> 'REVOKED'").param("s", referrer).query(Long.class).single();
    }

    public long rewardedCount(String referrer) {
        return jdbc.sql("SELECT count(*) FROM mkt_referral WHERE referrer_subject = :s AND status = 'REWARDED'").param("s", referrer).query(Long.class).single();
    }

    public boolean isReferee(String subject) {
        return jdbc.sql("SELECT count(*) FROM mkt_referral WHERE referee_subject = :s").param("s", subject).query(Long.class).single() > 0;
    }

    public long completedOrders(String consumer) {
        return jdbc.sql("SELECT count(*) FROM booking_request WHERE consumer_subject = :s AND status = 'completed'").param("s", consumer).query(Long.class).single();
    }

    public void insertReferral(String referrer, String referee) {
        jdbc.sql("INSERT INTO mkt_referral (id, referrer_subject, referee_subject) VALUES (:id, :a, :b)")
                .param("id", UUID.randomUUID()).param("a", referrer).param("b", referee).update();
    }

    public Optional<Attached> lockByReferee(String referee) {
        return jdbc.sql("SELECT id, referrer_subject, status FROM mkt_referral WHERE referee_subject = :s FOR UPDATE").param("s", referee)
                .query((rs, n) -> new Attached(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3))).optional();
    }

    public void markRewarded(UUID referralId, UUID qualifyingOrderId) {
        jdbc.sql("UPDATE mkt_referral SET status = 'REWARDED', qualifying_order_id = :o, qualified_at = current_timestamp WHERE id = :id")
                .param("o", qualifyingOrderId).param("id", referralId).update();
    }

    public void insertReward(UUID referralId, String role, String beneficiary, UUID promoId, long amount) {
        jdbc.sql("INSERT INTO mkt_referral_reward (id, referral_id, role, beneficiary, promo_id, amount_tenge) VALUES (:id, :r, :role, :b, :p, :a)")
                .param("id", UUID.randomUUID()).param("r", referralId).param("role", role).param("b", beneficiary).param("p", promoId).param("a", amount).update();
    }

    public int revoke(UUID id, String reason) {
        return jdbc.sql("UPDATE mkt_referral SET status = 'REVOKED', revoke_reason = :r WHERE id = :id AND status <> 'REVOKED'")
                .param("r", reason).param("id", id).update();
    }

    public List<UUID> rewardPromos(UUID referralId) {
        return jdbc.sql("SELECT promo_id FROM mkt_referral_reward WHERE referral_id = :id").param("id", referralId).query(UUID.class).list();
    }

    /** {@code pseudonym} replaces both subjects so that raw identities never leave the repository. */
    public List<ReferralView> list(String status, UnaryOperator<String> pseudonym) {
        return jdbc.sql("SELECT id, status, referrer_subject, referee_subject, qualifying_order_id, revoke_reason, created_at, qualified_at FROM mkt_referral "
                        + "WHERE (CAST(:s AS text) IS NULL OR status = :s) ORDER BY created_at DESC LIMIT 200").param("s", status)
                .query((rs, n) -> new ReferralView(rs.getObject(1, UUID.class), rs.getString(2), pseudonym.apply(rs.getString(3)),
                        pseudonym.apply(rs.getString(4)), rs.getObject(5, UUID.class), rs.getString(6),
                        rs.getObject(7, OffsetDateTime.class).toString(), rs.getObject(8, OffsetDateTime.class) == null ? null
                        : rs.getObject(8, OffsetDateTime.class).toString())).list();
    }
}
