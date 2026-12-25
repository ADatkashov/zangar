package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.domain.PromoRejection;
import com.zangar.homeservices.web.ApiException;
import java.security.SecureRandom;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Referral program. Registration alone never earns anything: both rewards are created only when the referee's first completed order
 * reaches the configured minimum, once per referral, capped per referrer, and delivered as single-use personal promo codes.
 */
@Service
public class ReferralService {
    private static final String ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
    private static final SecureRandom RANDOM = new SecureRandom();
    public static final String FLAG = "marketing.referrals";

    public record Program(long referrerRewardTenge, long refereeRewardTenge, long minOrderTenge, int maxRewardedPerReferrer,
                          int rewardValidDays, String updatedBy, String updatedAt) {}

    public record ProgramInput(long referrerRewardTenge, long refereeRewardTenge, long minOrderTenge, int maxRewardedPerReferrer,
                               int rewardValidDays) {}

    public record MyReferral(String code, long attached, long rewarded, Program terms, boolean attachedToReferrer) {}

    public record ReferralView(UUID id, String status, String referrerHash, String refereeHash, UUID qualifyingOrderId, String revokeReason,
                               String createdAt, String qualifiedAt) {}

    private final JdbcClient jdbc;
    private final PromoService promos;
    private final MarketingFlags flags;
    private final MarketingEventService events;

    ReferralService(JdbcClient jdbc, PromoService promos, MarketingFlags flags, MarketingEventService events) {
        this.jdbc = jdbc;
        this.promos = promos;
        this.flags = flags;
        this.events = events;
    }

    public Program program() {
        return jdbc.sql("SELECT referrer_reward_tenge, referee_reward_tenge, min_order_tenge, max_rewarded_per_referrer, reward_valid_days, "
                + "updated_by, updated_at FROM mkt_referral_program WHERE id = 1").query((rs, n) -> new Program(rs.getLong(1), rs.getLong(2),
                rs.getLong(3), rs.getInt(4), rs.getInt(5), rs.getString(6), rs.getObject(7, OffsetDateTime.class).toString())).single();
    }

    public Program updateProgram(String actor, ProgramInput in) {
        if (in.referrerRewardTenge() < 0 || in.refereeRewardTenge() < 0 || in.minOrderTenge() < 0) throw invalid();
        if (in.maxRewardedPerReferrer() < 1 || in.maxRewardedPerReferrer() > 1000 || in.rewardValidDays() < 1 || in.rewardValidDays() > 365) throw invalid();
        // A reward may not exceed the smallest order that unlocks it, so the program cannot pay out more than it earns on the first order.
        if (in.minOrderTenge() > 0 && Math.max(in.referrerRewardTenge(), in.refereeRewardTenge()) > in.minOrderTenge()) throw invalid();
        jdbc.sql("UPDATE mkt_referral_program SET referrer_reward_tenge = :a, referee_reward_tenge = :b, min_order_tenge = :c, "
                        + "max_rewarded_per_referrer = :d, reward_valid_days = :e, updated_by = :u, updated_at = current_timestamp WHERE id = 1")
                .param("a", in.referrerRewardTenge()).param("b", in.refereeRewardTenge()).param("c", in.minOrderTenge())
                .param("d", in.maxRewardedPerReferrer()).param("e", in.rewardValidDays()).param("u", actor).update();
        return program();
    }

    @Transactional
    public MyReferral mine(String subject) {
        flags.require(FLAG);
        String code = jdbc.sql("SELECT code FROM mkt_referral_code WHERE consumer_subject = :s").param("s", subject).query(String.class).optional()
                .orElseGet(() -> createCode(subject));
        long attached = jdbc.sql("SELECT count(*) FROM mkt_referral WHERE referrer_subject = :s AND status <> 'REVOKED'").param("s", subject).query(Long.class).single();
        long rewarded = jdbc.sql("SELECT count(*) FROM mkt_referral WHERE referrer_subject = :s AND status = 'REWARDED'").param("s", subject).query(Long.class).single();
        boolean has = jdbc.sql("SELECT count(*) FROM mkt_referral WHERE referee_subject = :s").param("s", subject).query(Long.class).single() > 0;
        return new MyReferral(code, attached, rewarded, program(), has);
    }

    private String createCode(String subject) {
        for (int i = 0; i < 10; i++) {
            StringBuilder sb = new StringBuilder();
            for (int j = 0; j < 8; j++) sb.append(ALPHABET.charAt(RANDOM.nextInt(ALPHABET.length())));
            try {
                jdbc.sql("INSERT INTO mkt_referral_code (consumer_subject, code) VALUES (:s, :c)").param("s", subject).param("c", sb.toString()).update();
                return sb.toString();
            } catch (DuplicateKeyException e) {
                // either the code collided (retry) or a concurrent request created this subject's code (return it)
                var existing = jdbc.sql("SELECT code FROM mkt_referral_code WHERE consumer_subject = :s").param("s", subject).query(String.class).optional();
                if (existing.isPresent()) return existing.get();
            }
        }
        throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "referral_code_unavailable", "Try again later");
    }

    /** Attaches the caller as referee of the code's owner. Only before the caller's first completed order, once, never to themselves. */
    @Transactional
    public void attach(String referee, String rawCode) {
        flags.require(FLAG);
        String code = rawCode == null ? "" : rawCode.trim().toUpperCase();
        String referrer = code.matches("[A-Z0-9]{8}")
                ? jdbc.sql("SELECT consumer_subject FROM mkt_referral_code WHERE code = :c").param("c", code).query(String.class).optional().orElse(null) : null;
        if (referrer == null) throw new PromoRejection("referral_not_found", "Referral code not found");
        if (referrer.equals(referee)) throw new PromoRejection("referral_self", "You cannot use your own referral code");
        long done = jdbc.sql("SELECT count(*) FROM booking_request WHERE consumer_subject = :s AND status = 'completed'").param("s", referee).query(Long.class).single();
        if (done > 0) throw new PromoRejection("referral_not_new", "A referral code is for new customers only");
        try {
            jdbc.sql("INSERT INTO mkt_referral (id, referrer_subject, referee_subject) VALUES (:id, :a, :b)")
                    .param("id", UUID.randomUUID()).param("a", referrer).param("b", referee).update();
        } catch (DuplicateKeyException e) {
            throw new PromoRejection("referral_already_attached", "A referral code is already applied");
        }
        events.record("referral_registered", "ref-reg:" + referee, referee, PromoService.SERVICE_ID, null, null, Map.of());
    }

    /** Idempotent: grants the rewards once for the referee's first completed order. Safe to call from a payment/completion hook or Control. */
    @Transactional
    public String qualifyOrder(UUID orderId) {
        PromoService.Order order = promos.loadOrder(orderId, false);
        if (!"completed".equals(order.status())) return "order_not_completed";
        var ref = jdbc.sql("SELECT id, referrer_subject, status FROM mkt_referral WHERE referee_subject = :s FOR UPDATE").param("s", order.consumer())
                .query((rs, n) -> new Object[] {rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3)}).optional();
        if (ref.isEmpty()) return "no_referral";
        UUID refId = (UUID) ref.get()[0];
        String referrer = (String) ref.get()[1];
        if (!"ATTACHED".equals(ref.get()[2])) return "already_" + ((String) ref.get()[2]).toLowerCase();
        Program p = program();
        if (order.amountTenge() < p.minOrderTenge()) return "order_below_minimum";
        long completed = jdbc.sql("SELECT count(*) FROM booking_request WHERE consumer_subject = :s AND status = 'completed'").param("s", order.consumer()).query(Long.class).single();
        if (completed != 1) return "not_first_completed_order";
        long rewardedForReferrer = jdbc.sql("SELECT count(*) FROM mkt_referral WHERE referrer_subject = :s AND status = 'REWARDED'").param("s", referrer).query(Long.class).single();
        if (rewardedForReferrer >= p.maxRewardedPerReferrer()) return "referrer_cap_reached";
        events.record("referral_qualified", "ref-q:" + refId, order.consumer(), PromoService.SERVICE_ID, null, null, Map.of());
        long total = 0;
        total += grant(refId, "referrer", referrer, p.referrerRewardTenge(), p);
        total += grant(refId, "referee", order.consumer(), p.refereeRewardTenge(), p);
        jdbc.sql("UPDATE mkt_referral SET status = 'REWARDED', qualifying_order_id = :o, qualified_at = current_timestamp WHERE id = :id")
                .param("o", orderId).param("id", refId).update();
        if (total > 0) events.record("referral_rewarded", "ref-r:" + refId, referrer, PromoService.SERVICE_ID, null, null, Map.of("reward_tenge", total));
        return "rewarded";
    }

    private long grant(UUID referralId, String role, String beneficiary, long amount, Program p) {
        if (amount <= 0) return 0;
        OffsetDateTime now = OffsetDateTime.now();
        PromoService.PromoView promo = promos.create("system:referral", new PromoService.PromoInput("RF" + randomSuffix(), "fixed", amount, "any", null, null,
                beneficiary, 0L, null, now.minusMinutes(1), now.plusDays(p.rewardValidDays()), 1, 1, amount, "platform", null, false, null));
        jdbc.sql("INSERT INTO mkt_referral_reward (id, referral_id, role, beneficiary, promo_id, amount_tenge) VALUES (:id, :r, :role, :b, :p, :a)")
                .param("id", UUID.randomUUID()).param("r", referralId).param("role", role).param("b", beneficiary).param("p", promo.id()).param("a", amount).update();
        return amount;
    }

    private static String randomSuffix() {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < 10; i++) sb.append(ALPHABET.charAt(RANDOM.nextInt(ALPHABET.length())));
        return sb.toString();
    }

    /** Fraud handling: revokes a referral and deactivates reward codes that were not used yet. Used codes are kept as history. */
    @Transactional
    public ReferralView revoke(UUID id, String reason) {
        int n = jdbc.sql("UPDATE mkt_referral SET status = 'REVOKED', revoke_reason = :r WHERE id = :id AND status <> 'REVOKED'")
                .param("r", reason).param("id", id).update();
        if (n != 1) throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The referral is unknown or already revoked");
        for (UUID promo : jdbc.sql("SELECT promo_id FROM mkt_referral_reward WHERE referral_id = :id").param("id", id).query(UUID.class).list()) {
            promos.deactivate(promo, null);
        }
        return list(null).stream().filter(v -> v.id().equals(id)).findFirst().orElseThrow();
    }

    public List<ReferralView> list(String status) {
        return jdbc.sql("SELECT id, status, referrer_subject, referee_subject, qualifying_order_id, revoke_reason, created_at, qualified_at FROM mkt_referral "
                        + "WHERE (CAST(:s AS text) IS NULL OR status = :s) ORDER BY created_at DESC LIMIT 200").param("s", status)
                .query((rs, n) -> new ReferralView(rs.getObject(1, UUID.class), rs.getString(2), events.hash(rs.getString(3)).substring(0, 12),
                        events.hash(rs.getString(4)).substring(0, 12), rs.getObject(5, UUID.class), rs.getString(6),
                        rs.getObject(7, OffsetDateTime.class).toString(), rs.getObject(8, OffsetDateTime.class) == null ? null
                        : rs.getObject(8, OffsetDateTime.class).toString())).list();
    }

    private static ApiException invalid() {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_referral_program", "Invalid referral program settings");
    }
}
