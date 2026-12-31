package com.zangar.homeservices.globalsync.infrastructure;

import com.zangar.homeservices.shared.GlobalSync.Record;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.Arrays;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import tools.jackson.databind.node.ArrayNode;
import tools.jackson.databind.node.JsonNodeFactory;
import tools.jackson.databind.node.ObjectNode;

/**
 * This service's rows in the shape platform-core expects them. The same reading serves live changes, the backfill and
 * the reconciliation, so the three cannot disagree. Ids are ordered in byte order, as the platform orders them.
 */
@Repository
public class LocalRecords {
    /** One consent or preference of a person; {@code actAt} null when the time of the act is not known. */
    public record Choice(String subject, String scope, String name, boolean allowed, OffsetDateTime actAt) { }

    private final JdbcClient db;

    LocalRecords(JdbcClient db) {
        this.db = db;
    }

    /** Serialises the reports of one record until the transaction ends, so that a later read is never sent older. */
    public void lock(Record record, String id) {
        db.sql("SELECT pg_advisory_xact_lock(hashtextextended(?, 0))").param("global:" + record + ":" + id)
                .query(rs -> { });
    }

    public List<String> ids(Record record, String after, int limit) {
        String ids = switch (record) {
            case PROFILE -> "SELECT subject AS id FROM user_profile UNION "
                    + "SELECT subject FROM user_avatar WHERE status = 'uploaded'";
            case ADDRESS -> "SELECT id::text AS id FROM user_address";
            case OPERATOR -> "SELECT subject AS id FROM control_operator";
            case DEVICE -> "SELECT app || ':' || installation_id AS id FROM notification_device";
            case DELIVERY_PREF -> "SELECT subject || ':CLIENT' AS id FROM mkt_delivery_pref UNION ALL "
                    + "SELECT subject || ':' || audience FROM mkt_audience_delivery_pref";
            case COMPANY -> "SELECT id::text AS id FROM partner";
        };
        return page(ids, after, limit);
    }

    /** People with a stored marketing consent, in any audience. */
    public List<String> consentSubjects(String after, int limit) {
        return page("SELECT subject AS id FROM mkt_consent UNION SELECT subject FROM mkt_audience_consent", after, limit);
    }

    /** People with stored notification settings. */
    public List<String> preferenceSubjects(String after, int limit) {
        return page("SELECT DISTINCT subject AS id FROM notification_preference", after, limit);
    }

    private List<String> page(String ids, String after, int limit) {
        return db.sql("SELECT id FROM (" + ids + ") t WHERE id COLLATE \"C\" > ? ORDER BY id COLLATE \"C\" LIMIT ?")
                .param(after).param(limit).query(String.class).list();
    }

    /** The record as the platform keeps it; empty when there is nothing left to report. */
    public Optional<ObjectNode> read(Record record, String id) {
        return switch (record) {
            case PROFILE -> profile(id);
            case ADDRESS -> one("SELECT * FROM user_address WHERE id = ?", (rs, i) -> {
                ObjectNode out = state(rs.getString("owner_subject"), rs, "updated_at");
                text(out, "street", rs.getString("street"));
                text(out, "label", rs.getString("label"));
                text(out, "apartment", rs.getString("apartment"));
                text(out, "entrance", rs.getString("entrance"));
                text(out, "floor", rs.getString("floor"));
                text(out, "comment", rs.getString("comment"));
                if (rs.getObject("latitude") != null && rs.getObject("longitude") != null) {
                    out.put("latitude", rs.getDouble("latitude")).put("longitude", rs.getDouble("longitude"));
                }
                return out;
            }, uuid(id));
            case OPERATOR -> one("SELECT * FROM control_operator WHERE subject = ?",
                    (rs, i) -> state(rs.getString("subject"), rs, "updated_at")
                            .put("displayName", rs.getString("display_name")).put("role", rs.getString("role"))
                            .put("active", rs.getBoolean("active")), id);
            case DEVICE -> {
                int colon = id.indexOf(':');
                yield one("SELECT * FROM notification_device WHERE app = ? AND installation_id = ?",
                        (rs, i) -> state(rs.getString("subject"), rs, "updated_at").put("app", rs.getString("app"))
                                .put("installationId", rs.getString("installation_id"))
                                .put("token", rs.getString("token")).put("platform", rs.getString("platform"))
                                .put("locale", rs.getString("locale")),
                        id.substring(0, colon), uuid(id.substring(colon + 1)));
            }
            case DELIVERY_PREF -> deliveryPref(id.substring(0, id.lastIndexOf(':')), id.substring(id.lastIndexOf(':') + 1));
            case COMPANY -> company(uuid(id));
        };
    }

    /** Customers keep their own table; specialists and business users share one, keyed by audience. */
    private Optional<ObjectNode> deliveryPref(String subject, String audience) {
        boolean client = "CLIENT".equals(audience);
        String sql = client ? "SELECT * FROM mkt_delivery_pref WHERE subject = ?"
                : "SELECT * FROM mkt_audience_delivery_pref WHERE subject = ? AND audience = ?";
        return one(sql, (rs, i) -> state(rs.getString("subject"), rs, "updated_at").put("audience", audience)
                .put("quietStartMinute", rs.getInt("quiet_start_minute"))
                .put("quietEndMinute", rs.getInt("quiet_end_minute"))
                .put("maxPerWeek", rs.getInt("max_per_week")),
                client ? new Object[] {subject} : new Object[] {subject, audience});
    }

    private Optional<ObjectNode> profile(String subject) {
        Optional<ObjectNode> avatar = one("SELECT storage_key, created_at FROM user_avatar WHERE subject = ? "
                + "AND status = 'uploaded'", (rs, i) -> state(subject, rs, "created_at")
                .put("avatarKey", rs.getString("storage_key")), subject);
        Optional<ObjectNode> profile = one("SELECT * FROM user_profile WHERE subject = ?", (rs, i) -> {
            ObjectNode out = state(subject, rs, "updated_at");
            text(out, "displayName", rs.getString("display_name"));
            text(out, "surname", rs.getString("surname"));
            text(out, "city", rs.getString("city"));
            return out;
        }, subject);
        if (profile.isEmpty()) {
            return avatar;
        }
        avatar.ifPresent(a -> profile.get().set("avatarKey", a.get("avatarKey")));
        return profile;
    }

    private Optional<ObjectNode> company(UUID id) {
        return one("""
                SELECT coalesce(nullif(btrim(p.trade_name), ''), p.name) AS name, p.city,
                       coalesce((SELECT array_agg(m.subject ORDER BY m.subject COLLATE "C") FROM partner_member m
                                 WHERE m.partner_id = p.id), '{}') AS members
                FROM partner p WHERE p.id = ?""", (rs, i) -> {
            ObjectNode out = JsonNodeFactory.instance.objectNode().put("name", rs.getString("name")).put("active", true);
            text(out, "citySlug", rs.getString("city"));
            ArrayNode members = out.putArray("members");
            Arrays.stream((String[]) rs.getArray("members").getArray()).forEach(members::add);
            return out;
        }, id);
    }

    /**
     * The person's consents in every audience. The time of the act is the latest change in the history of that
     * audience; a permission without one is sent without a time, so that it never overrides a restriction.
     */
    public List<Choice> consents(String subject, String subjectHash) {
        return db.sql("""
                SELECT c.audience, c.channel, c.granted, c.updated_at, (SELECT max(e.created_at) FROM mkt_consent_event e
                    WHERE e.subject_hash = ? AND e.audience = c.audience AND e.channel = c.channel
                      AND e.granted = c.granted) AS act_at
                FROM (SELECT subject, 'CLIENT' AS audience, channel, granted, updated_at FROM mkt_consent
                      UNION ALL SELECT subject, audience, channel, granted, updated_at FROM mkt_audience_consent) c
                WHERE c.subject = ? ORDER BY c.audience, c.channel""").param(subjectHash).param(subject)
                .query((rs, i) -> {
                    boolean allowed = rs.getBoolean("granted");
                    OffsetDateTime at = rs.getObject("act_at", OffsetDateTime.class);
                    if (at == null && !allowed) {
                        at = rs.getObject("updated_at", OffsetDateTime.class);
                    }
                    return new Choice(subject, rs.getString("audience"), rs.getString("channel"), allowed, at);
                }).list();
    }

    /** The row does not say which setting was switched when: only restrictions carry its time. */
    public List<Choice> preferences(String subject) {
        return db.sql("""
                SELECT p.app, s.setting, s.allowed, p.updated_at FROM notification_preference p,
                    LATERAL (VALUES ('push', p.push_enabled), ('orders', p.orders_enabled),
                        ('reminders', p.reminders_enabled), ('support', p.support_enabled),
                        ('details', NOT p.hide_details)) s(setting, allowed)
                WHERE p.subject = ? ORDER BY p.app, s.setting""").param(subject)
                .query((rs, i) -> new Choice(subject, rs.getString("app"), rs.getString("setting"),
                        rs.getBoolean("allowed"), rs.getBoolean("allowed") ? null
                                : rs.getObject("updated_at", OffsetDateTime.class))).list();
    }

    private interface Mapper {
        ObjectNode map(ResultSet rs, int row) throws SQLException;
    }

    private Optional<ObjectNode> one(String sql, Mapper mapper, Object... params) {
        return db.sql(sql).params(params).query(mapper::map).list().stream().findFirst();
    }

    private static ObjectNode state(String subject, ResultSet rs, String column) throws SQLException {
        return JsonNodeFactory.instance.objectNode().put("subject", subject)
                .put("changedAt", rs.getObject(column, OffsetDateTime.class).toInstant().toString());
    }

    private static void text(ObjectNode out, String field, String value) {
        if (value != null) {
            out.put(field, value);
        }
    }

    private static UUID uuid(String value) {
        return UUID.fromString(value);
    }
}
