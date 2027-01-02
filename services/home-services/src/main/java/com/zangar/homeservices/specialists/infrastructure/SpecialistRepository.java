package com.zangar.homeservices.specialists.infrastructure;

import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.specialists.application.SpecialistDtos.*;
import java.math.BigDecimal;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class SpecialistRepository {
    private final JdbcClient jdbc;

    public SpecialistRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public boolean specialistExists(UUID id) {
        return jdbc.sql("SELECT count(*) FROM specialist WHERE id = :id").param("id", id).query(Long.class).single() > 0;
    }

    /** Control's global specialists list: every partner's staff, newest first. The Keycloak subject never leaves the service. */
    public List<ControlSpecialistView> controlSpecialists() {
        return jdbc.sql("""
                SELECT s.id, s.name, s.partner_id, p.name, s.subject IS NOT NULL, s.active, s.verified, s.restricted,
                       s.created_at, s.phone, s.specialty_ru, s.specialty_kk, s.specialty_en, s.available,
                       (SELECT min(o.city) FROM service_offer o WHERE o.partner_id = s.partner_id), rt.rating, coalesce(rt.n, 0)
                FROM specialist s JOIN partner p ON p.id = s.partner_id
                LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request b
                                   JOIN review r ON r.booking_id = b.id AND r.published WHERE b.specialist_id = s.id) rt ON true
                ORDER BY s.created_at DESC, s.id DESC LIMIT 500""")
                .query((rs, n) -> new ControlSpecialistView(rs.getObject(1, UUID.class), rs.getString(2),
                        rs.getObject(3, UUID.class), rs.getString(4), rs.getBoolean(5), rs.getBoolean(6),
                        rs.getBoolean(7), rs.getBoolean(8), WireTime.iso(rs.getObject(9, OffsetDateTime.class)),
                        rs.getString(10), rs.getString(11), rs.getString(12), rs.getString(13),
                        rs.getBoolean(14), rs.getString(15), rs.getObject(16) == null ? null : rs.getDouble(16),
                        rs.getLong(17))).list();
    }

    public Optional<String> specialistName(UUID specialist) {
        return jdbc.sql("SELECT name FROM specialist WHERE id = :id").param("id", specialist).query(String.class).optional();
    }

    public Optional<SpecialistView> linkSpecialist(UUID partnerId, UUID id, String subject) {
        return jdbc.sql("""
                UPDATE specialist SET subject = :s
                WHERE id = :id AND partner_id = :p AND subject IS NULL
                RETURNING id, name, subject, active, available, phone, specialty_ru, specialty_kk, specialty_en, experience_years, invite_expires_at, verified, restricted
                """).param("id", id).param("p", partnerId).param("s", subject)
                .query(SpecialistRepository::specialistRow).optional();
    }

    public Optional<SpecialistView> specialistLinkedTo(UUID partnerId, UUID id, String subject) {
        return jdbc.sql("SELECT " + SPECIALIST_COLUMNS + " FROM specialist WHERE id = :id AND partner_id = :p AND subject = :s")
                .param("id", id).param("p", partnerId).param("s", subject)
                .query(SpecialistRepository::specialistRow).optional();
    }

    public UUID createSpecialist(UUID partnerId, String name, String subject) {
        return createSpecialist(partnerId, name, subject, null, null, null, null, null);
    }

    public UUID createSpecialist(UUID partnerId, String name, String subject, String phone,
                          String specialtyRu, String specialtyKk, String specialtyEn, Integer experienceYears) {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO specialist(id, partner_id, subject, name, phone, specialty_ru, specialty_kk, specialty_en, experience_years)"
                        + " VALUES (:id, :p, :s, :n, :ph, :sr, :sk, :se, :ex)")
                .param("id", id).param("p", partnerId).param("s", subject).param("n", name)
                .param("ph", phone).param("sr", specialtyRu).param("sk", specialtyKk).param("se", specialtyEn).param("ex", experienceYears).update();
        return id;
    }

    private static final String SPECIALIST_COLUMNS =
            "id, name, subject, active, available, phone, specialty_ru, specialty_kk, specialty_en, experience_years, invite_expires_at, verified, restricted";

    private static SpecialistView specialistRow(ResultSet rs, int n) throws SQLException {
        var expires = rs.getObject("invite_expires_at", java.time.OffsetDateTime.class);
        boolean linked = rs.getString("subject") != null;
        String inviteStatus = linked || expires == null ? null : (expires.toInstant().isAfter(Instant.now()) ? "pending" : "expired");
        return new SpecialistView(rs.getObject("id", UUID.class), rs.getString("name"), linked,
                rs.getBoolean("active"), rs.getBoolean("available"), rs.getString("phone"),
                rs.getString("specialty_ru"), rs.getString("specialty_kk"), rs.getString("specialty_en"),
                (Integer) rs.getObject("experience_years"), inviteStatus, rs.getBoolean("verified"), rs.getBoolean("restricted"));
    }

    /** Creates an invited specialist: unlinked, off shift until the invite is accepted (B13). */
    public UUID createInvitedSpecialist(UUID partnerId, String name, String phone,
                                 String specialtyRu, String specialtyKk, String specialtyEn, Integer experienceYears,
                                 Instant inviteExpiresAt, Instant inviteDeliveredAt, String inviteProvider) {
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                        INSERT INTO specialist(id, partner_id, subject, name, phone, specialty_ru, specialty_kk, specialty_en,
                                               experience_years, available, invite_expires_at, invite_delivered_at, invite_provider)
                        VALUES (:id, :p, NULL, :n, :ph, :sr, :sk, :se, :ex, false, :exp, :del, :pr)""")
                .param("id", id).param("p", partnerId).param("n", name).param("ph", phone)
                .param("sr", specialtyRu).param("sk", specialtyKk).param("se", specialtyEn).param("ex", experienceYears)
                .param("exp", inviteExpiresAt.atOffset(java.time.ZoneOffset.UTC))
                .param("del", inviteDeliveredAt.atOffset(java.time.ZoneOffset.UTC)).param("pr", inviteProvider).update();
        return id;
    }

    public Optional<SpecialistView> specialistWithPhone(UUID partnerId, String phone) {
        return jdbc.sql("SELECT " + SPECIALIST_COLUMNS + " FROM specialist WHERE partner_id = :p AND phone = :ph")
                .param("p", partnerId).param("ph", phone).query(SpecialistRepository::specialistRow).optional();
    }

    /** Outstanding invites for a verified phone (B13 accept path), oldest first. */
    public List<SpecialistView> pendingInvitesForPhone(String phone, Instant now) {
        return jdbc.sql("SELECT " + SPECIALIST_COLUMNS + " FROM specialist WHERE phone = :ph AND subject IS NULL AND active "
                        + "AND invite_expires_at IS NOT NULL AND invite_expires_at > :now ORDER BY invite_expires_at, id")
                .param("ph", phone).param("now", now.atOffset(java.time.ZoneOffset.UTC))
                .query(SpecialistRepository::specialistRow).list();
    }

    /** CAS link on invite acceptance: fills the subject, puts the master on shift, clears the invite. */
    public Optional<SpecialistView> linkInvitedSpecialist(UUID id, String subject) {
        return jdbc.sql("""
                        UPDATE specialist SET subject = :s, available = true,
                          invite_expires_at = NULL, invite_delivered_at = NULL, invite_provider = NULL
                        WHERE id = :id AND subject IS NULL
                        RETURNING id, name, subject, active, available, phone, specialty_ru, specialty_kk, specialty_en,
                                  experience_years, invite_expires_at, verified, restricted""")
                .param("id", id).param("s", subject).query(SpecialistRepository::specialistRow).optional();
    }

    /** Refreshes an outstanding invite (resend): new expiry + delivery stamp, still unlinked only. */
    public boolean refreshInvite(UUID id, Instant expiresAt, Instant deliveredAt, String provider) {
        return jdbc.sql("""
                        UPDATE specialist SET invite_expires_at = :exp, invite_delivered_at = :del, invite_provider = :pr
                        WHERE id = :id AND subject IS NULL""")
                .param("id", id).param("exp", expiresAt.atOffset(java.time.ZoneOffset.UTC))
                .param("del", deliveredAt.atOffset(java.time.ZoneOffset.UTC)).param("pr", provider).update() == 1;
    }

    public List<SpecialistView> specialistsOf(UUID partnerId) {
        return jdbc.sql("SELECT " + SPECIALIST_COLUMNS + " FROM specialist WHERE partner_id = :p ORDER BY created_at, id")
                .param("p", partnerId).query(SpecialistRepository::specialistRow).list();
    }

    public boolean activeSpecialistOf(UUID partnerId, UUID id) {
        return jdbc.sql("SELECT count(*) FROM specialist WHERE id = :id AND partner_id = :p AND active AND available AND NOT restricted")
                .param("id", id).param("p", partnerId).query(Integer.class).single() > 0;
    }

    /** Active and not restricted by Control; "on shift" is about today and does not matter here. */
    public boolean mayKeepJobs(UUID id) {
        return jdbc.sql("SELECT count(*) FROM specialist WHERE id = :id AND active AND NOT restricted")
                .param("id", id).query(Integer.class).single() > 0;
    }

    /** Updates a specialist of this partner; a null optional field leaves the stored value unchanged. False when not theirs. */
    public boolean updateSpecialist(UUID partnerId, UUID id, String name, boolean active, boolean available,
                             String phone, String specialtyRu, String specialtyKk, String specialtyEn, Integer experienceYears) {
        return jdbc.sql("""
                        UPDATE specialist SET name = :n, active = :a, available = :v,
                          phone = coalesce(:ph, phone), specialty_ru = coalesce(:sr, specialty_ru),
                          specialty_kk = coalesce(:sk, specialty_kk), specialty_en = coalesce(:se, specialty_en),
                          experience_years = coalesce(:ex, experience_years)
                        WHERE id = :id AND partner_id = :p""")
                .param("n", name).param("a", active).param("v", available)
                .param("ph", phone).param("sr", specialtyRu).param("sk", specialtyKk).param("se", specialtyEn).param("ex", experienceYears)
                .param("id", id).param("p", partnerId).update() == 1;
    }

    public Optional<SpecialistView> specialistOf(UUID partnerId, UUID id) {
        return jdbc.sql("SELECT " + SPECIALIST_COLUMNS + " FROM specialist WHERE id = :id AND partner_id = :p")
                .param("id", id).param("p", partnerId).query(SpecialistRepository::specialistRow).optional();
    }

    /** Jobs of the specialist that are still on the books (assigned .. in progress). */
    public int liveJobsOf(UUID specialistId) {
        return jdbc.sql("SELECT count(*) FROM booking_request WHERE specialist_id = :s AND status IN ('assigned','accepted','en_route','arrived','in_progress')")
                .param("s", specialistId).query(Integer.class).single();
    }

    public Optional<UUID> specialistOfSubject(String subject) {
        return jdbc.sql("SELECT id FROM specialist WHERE subject = :s AND active").param("s", subject).query(UUID.class).optional();
    }

    /** The specialist row linked to a subject, active or not: the service distinguishes unlinked from deactivated. */
    public Optional<SpecialistView> specialistViewOfSubject(String subject) {
        return jdbc.sql("SELECT " + SPECIALIST_COLUMNS + " FROM specialist WHERE subject = :s")
                .param("s", subject).query((rs, n) -> new SpecialistView(rs.getObject("id", UUID.class), rs.getString("name"), true,
                        rs.getBoolean("active"), rs.getBoolean("available"), rs.getString("phone"),
                        rs.getString("specialty_ru"), rs.getString("specialty_kk"), rs.getString("specialty_en"),
                        (Integer) rs.getObject("experience_years"), null, rs.getBoolean("verified"), rs.getBoolean("restricted"))).optional();
    }

    public String partnerNameOfSpecialist(UUID specialistId) {
        return jdbc.sql("SELECT p.name FROM specialist s JOIN partner p ON p.id = s.partner_id WHERE s.id = :s")
                .param("s", specialistId).query(String.class).single();
    }

    public void setSpecialistAvailable(UUID specialistId, boolean available) {
        jdbc.sql("UPDATE specialist SET available = :a WHERE id = :s AND active").param("a", available).param("s", specialistId).update();
    }

    /** (published average rating or null, published count, total review count) over the specialist's jobs. */
    public record RatingStats(BigDecimal publishedAvg, int publishedReviews, int totalReviews) {}

    public RatingStats ratingStatsOf(UUID specialistId) {
        return jdbc.sql("""
                SELECT avg(r.rating) FILTER (WHERE r.published), count(*) FILTER (WHERE r.published), count(*)
                FROM review r JOIN booking_request b ON b.id = r.booking_id WHERE b.specialist_id = :s""")
                .param("s", specialistId)
                .query((rs, n) -> new RatingStats(rs.getObject(1, BigDecimal.class), rs.getInt(2), rs.getInt(3))).single();
    }

    public int completedJobsOf(UUID specialistId) {
        return jdbc.sql("SELECT count(*) FROM booking_request WHERE specialist_id = :s AND status = 'completed'")
                .param("s", specialistId).query(Integer.class).single();
    }

    /** The partner that employs the specialist (for read-only schedule lookups). */
    public UUID partnerOfSpecialist(UUID specialistId) {
        return jdbc.sql("SELECT partner_id FROM specialist WHERE id = :s").param("s", specialistId).query(UUID.class).single();
    }
}
