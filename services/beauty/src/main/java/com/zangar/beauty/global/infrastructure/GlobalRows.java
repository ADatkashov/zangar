package com.zangar.beauty.global.infrastructure;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/**
 * Reads the rows this service reports and keeps the job state of the channel, on the shard bound to the caller. Rows are
 * read FOR SHARE, so that a concurrent change is reported after, never before, the state read here.
 */
@Repository
@ConditionalOnProperty(name = "zangar.global.enabled", havingValue = "true")
@Profile("!migrate")
public class GlobalRows {
    public record Operator(String subject, String displayName, String role, boolean active, Instant changedAt) { }

    public record Device(UUID id, String subject, String app, UUID installationId, String platform, String token,
                         String locale, Instant changedAt) { }

    public record Preference(String subject, String app, boolean pushEnabled, Instant changedAt) { }

    public record Partner(UUID id, String name, String city, boolean active, List<String> members) { }

    public record Erasure(String subject, String state, String answer) { }

    public record Backfill(int generation, String cursor, boolean done) { }

    private final JdbcClient jdbc;

    GlobalRows(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<Operator> operator(String subject) {
        return operators("WHERE subject = ? FOR SHARE", subject).stream().findFirst();
    }

    public List<Operator> operatorsAfter(String key, int limit) {
        return operators("WHERE subject COLLATE \"C\" > ? ORDER BY subject COLLATE \"C\" LIMIT ? FOR SHARE", key, limit);
    }

    private List<Operator> operators(String where, Object... params) {
        return jdbc.sql("SELECT subject, display_name, role, active, updated_at FROM control_operator " + where)
                .params(params).query((rs, i) -> new Operator(rs.getString(1), rs.getString(2), rs.getString(3),
                        rs.getBoolean(4), rs.getObject(5, OffsetDateTime.class).toInstant())).list();
    }

    public Optional<Device> device(String app, UUID installationId) {
        return devices("WHERE app = ? AND installation_id = ? FOR SHARE", app, installationId).stream().findFirst();
    }

    /** Keys are {@code app:installationId}, the platform's aggregate id. */
    public List<Device> devicesAfter(String key, int limit) {
        return devices("WHERE (app || ':' || installation_id::text) COLLATE \"C\" > ? "
                + "ORDER BY (app || ':' || installation_id::text) COLLATE \"C\" LIMIT ? FOR SHARE", key, limit);
    }

    public List<Device> devicesOf(String subject) {
        return devices("WHERE subject = ?", subject);
    }

    private List<Device> devices(String where, Object... params) {
        return jdbc.sql("SELECT id, subject, app, installation_id, platform, token, locale, updated_at "
                + "FROM notification_device " + where).params(params)
                .query((rs, i) -> new Device(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        rs.getObject(4, UUID.class), rs.getString(5), rs.getString(6), rs.getString(7),
                        rs.getObject(8, OffsetDateTime.class).toInstant())).list();
    }

    public Optional<Preference> preference(String subject, String app) {
        return preferences("WHERE subject = ? AND app = ? FOR SHARE", subject, app).stream().findFirst();
    }

    /** Keys are {@code subject:app}. */
    public List<Preference> preferencesAfter(String key, int limit) {
        return preferences("WHERE (subject || ':' || app) COLLATE \"C\" > ? "
                + "ORDER BY (subject || ':' || app) COLLATE \"C\" LIMIT ? FOR SHARE", key, limit);
    }

    private List<Preference> preferences(String where, Object... params) {
        return jdbc.sql("SELECT subject, app, push_enabled, updated_at FROM notification_preference " + where)
                .params(params).query((rs, i) -> new Preference(rs.getString(1), rs.getString(2), rs.getBoolean(3),
                        rs.getObject(4, OffsetDateTime.class).toInstant())).list();
    }

    public Optional<Partner> partner(UUID id) {
        return partners("WHERE p.id = ? FOR SHARE", id).stream().findFirst();
    }

    /** {@code elsewhere}: cities this shard has given away, whose retained copies another shard reports. */
    public List<Partner> partnersAfter(String key, int limit, String elsewhere) {
        return partners("WHERE p.id::text COLLATE \"C\" > ? AND NOT coalesce(p.city_id = ANY(CAST(? AS uuid[])), false) "
                + "ORDER BY p.id::text COLLATE \"C\" LIMIT ? FOR SHARE", key, elsewhere, limit);
    }

    private List<Partner> partners(String where, Object... params) {
        List<Partner> rows = jdbc.sql("SELECT p.id, p.name, p.city, p.active FROM partner p " + where).params(params)
                .query((rs, i) -> new Partner(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        rs.getBoolean(4), new ArrayList<>())).list();
        for (Partner partner : rows) {
            partner.members().addAll(jdbc.sql("SELECT subject FROM partner_member WHERE partner_id = ? "
                    + "ORDER BY subject COLLATE \"C\"").param(partner.id()).query(String.class).list());
        }
        return rows;
    }

    public List<String> partnerIds(String elsewhere) {
        return jdbc.sql("SELECT id::text FROM partner WHERE NOT coalesce(city_id = ANY(CAST(? AS uuid[])), false)")
                .param(elsewhere).query(String.class).list();
    }

    public List<UUID> partnersOfMember(String subject) {
        return jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = ?").param(subject)
                .query(UUID.class).list();
    }

    /** Why this shard cannot let the person be deleted now, as reason codes of the platform contract. */
    public List<String> deletionBlockers(String subject, String elsewhere) {
        return jdbc.sql("""
                        SELECT reason FROM (VALUES
                            ('active_booking', EXISTS (SELECT 1 FROM appointment_request WHERE consumer_subject = :s
                                AND status IN ('pending', 'confirmed', 'assigned', 'accepted', 'in_progress')
                                AND NOT coalesce(city_id = ANY(CAST(:e AS uuid[])), false))),
                            ('business_member', EXISTS (SELECT 1 FROM partner_member WHERE subject = :s
                                AND NOT coalesce(city_id = ANY(CAST(:e AS uuid[])), false))),
                            ('operator_role', EXISTS (SELECT 1 FROM control_operator WHERE subject = :s AND active)),
                            ('specialist_account', EXISTS (SELECT 1 FROM specialist WHERE subject = :s AND active
                                AND NOT coalesce(city_id = ANY(CAST(:e AS uuid[])), false)))) AS t(reason, found)
                        WHERE found""")
                .param("s", subject).param("e", elsewhere).query(String.class).list();
    }

    /** Rows of a city that is being moved right now cannot be purged yet. */
    public boolean purgeBlockedByMove(String subject) {
        return jdbc.sql("""
                        SELECT EXISTS (SELECT 1 FROM partner_member WHERE subject = :s AND NOT city_erasable(city_id))
                            OR EXISTS (SELECT 1 FROM specialist WHERE subject = :s AND NOT city_erasable(city_id))
                            OR EXISTS (SELECT 1 FROM consumer_favorite_salon WHERE consumer_subject = :s
                                AND NOT city_erasable(city_id))
                            OR EXISTS (SELECT 1 FROM pro_role_grant WHERE subject = :s AND NOT city_erasable(city_id))
                            OR EXISTS (SELECT 1 FROM appointment_request WHERE consumer_subject = :s
                                AND client_contact_source IS NOT NULL AND NOT city_erasable(city_id))""")
                .param("s", subject).query(Boolean.class).single();
    }

    public void erase(String subject) {
        jdbc.sql("SELECT beauty_erase_subject(?)").param(subject).query((rs, i) -> 0).list();
    }

    public List<Erasure> erasures() {
        return jdbc.sql("SELECT subject, state, answer FROM global_erasure ORDER BY state, updated_at, subject")
                .query((rs, i) -> new Erasure(rs.getString(1), rs.getString(2), rs.getString(3))).list();
    }

    public void answered(String subject, String answer) {
        jdbc.sql("UPDATE global_erasure SET answer = ? WHERE subject = ?").params(answer, subject).update();
    }

    public void mustErase(String subject) {
        jdbc.sql("INSERT INTO global_erasure (subject, state) VALUES (?, 'ERASED') ON CONFLICT (subject) "
                + "DO UPDATE SET state = 'ERASED', updated_at = current_timestamp").param(subject).update();
    }

    /** Keeps the pseudonymous account id of an erasure, so that it can be sent again after a platform restore. */
    public void logErasure(String subject) {
        jdbc.sql("INSERT INTO global_erasure_log (subject) VALUES (?) ON CONFLICT DO NOTHING").param(subject).update();
    }

    /** The erasures marked for replay, unmarked in the caller's transaction, which also queues them. */
    public List<String> claimReplays(int limit) {
        return jdbc.sql("""
                        UPDATE global_erasure_log SET replay = false WHERE subject IN (SELECT subject
                            FROM global_erasure_log WHERE replay ORDER BY subject LIMIT ? FOR UPDATE SKIP LOCKED)
                        RETURNING subject""")
                .param(limit).query(String.class).list();
    }

    public void erasureDone(String subject) {
        jdbc.sql("DELETE FROM global_erasure WHERE subject = ? AND state = 'ERASED'").param(subject).update();
    }

    /** The backfill position of one kind, locked, restarted when a higher generation is asked for. */
    public Backfill backfill(String kind, int generation) {
        jdbc.sql("""
                INSERT INTO global_backfill AS b (kind, generation) VALUES (?, ?)
                ON CONFLICT (kind) DO UPDATE SET generation = excluded.generation, cursor_key = '', processed = 0,
                    done = false WHERE b.generation < excluded.generation""").params(kind, generation).update();
        return jdbc.sql("SELECT generation, cursor_key, done FROM global_backfill WHERE kind = ? FOR UPDATE")
                .param(kind).query((rs, i) -> new Backfill(rs.getInt(1), rs.getString(2), rs.getBoolean(3))).single();
    }

    public void backfilled(String kind, String cursor, int processed, boolean done) {
        jdbc.sql("UPDATE global_backfill SET cursor_key = ?, processed = processed + ?, done = ? WHERE kind = ?")
                .params(cursor, processed, done, kind).update();
    }

    public boolean backfillDone(int generation, List<String> kinds) {
        return kinds.stream().allMatch(kind -> jdbc.sql("SELECT EXISTS (SELECT 1 FROM global_backfill "
                        + "WHERE kind = ? AND generation >= ? AND done)").params(kind, generation)
                .query(Boolean.class).single());
    }
}
