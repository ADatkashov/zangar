package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.marketing.application.ContentModels.ContentEvent;
import com.zangar.homeservices.marketing.application.ContentModels.ContentFilter;
import com.zangar.homeservices.marketing.application.ContentModels.ContentInput;
import com.zangar.homeservices.marketing.application.ContentModels.ContentItem;
import com.zangar.homeservices.marketing.application.ContentModels.ContentVersion;
import com.zangar.homeservices.marketing.application.ContentModels.Variants;
import com.zangar.homeservices.web.ControlPage;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Types;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import tools.jackson.databind.ObjectMapper;

/** Content items, their append-only versions and status history (mkt_content_*). */
@Repository
public class ContentRepository {
    private static final String SELECT_ITEM = """
            SELECT i.id, i.content_type, i.status, i.current_version, v.name, v.variants::text,
                   array_to_string(v.cities, ','), array_to_string(v.services, ','), v.campaign_id, i.scheduled_on, i.source_task_id,
                   i.created_by, i.created_at, i.updated_at, i.submitted_by, i.decided_by, i.decided_at, i.decision_note
            FROM mkt_content_item i JOIN mkt_content_version v ON v.item_id = i.id AND v.version = i.current_version""";

    private static final String FILTER = " " + """
             WHERE (:type::text IS NULL OR i.content_type = :type) AND (:status::text IS NULL OR i.status = :status)
              AND (:city::text IS NULL OR :city = ANY (v.cities)) AND (:service::text IS NULL OR :service = ANY (v.services))
              AND (:campaign::uuid IS NULL OR v.campaign_id = :campaign)
              AND (:from::date IS NULL OR i.scheduled_on >= :from) AND (:to::date IS NULL OR i.scheduled_on <= :to)""";

    private final JdbcClient jdbc;
    private final ObjectMapper mapper;

    ContentRepository(JdbcClient jdbc, ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.mapper = mapper;
    }

    public void insertItem(UUID id, String type, UUID sourceTaskId, String actor) {
        jdbc.sql("INSERT INTO mkt_content_item (id, content_type, source_task_id, created_by) VALUES (:id, :t, :s, :a)")
                .param("id", id).param("t", type).param("s", sourceTaskId, Types.OTHER).param("a", actor).update();
    }

    public void insertVersion(UUID id, int version, ContentInput in, String author) {
        jdbc.sql("""
                INSERT INTO mkt_content_version (item_id, version, name, variants, cities, services, campaign_id, author)
                VALUES (:id, :v, :n, CAST(:variants AS jsonb), string_to_array(:cities, ','), string_to_array(:services, ','), :c, :a)
                """).param("id", id).param("v", version).param("n", in.name()).param("variants", mapper.writeValueAsString(in.variants()))
                .param("cities", String.join(",", in.cities())).param("services", String.join(",", in.services()))
                .param("c", in.campaignId(), Types.OTHER).param("a", author).update();
    }

    /** Locks the item until the caller's transaction ends. */
    public boolean lock(UUID id) {
        return jdbc.sql("SELECT 1 FROM mkt_content_item WHERE id = :id FOR UPDATE").param("id", id)
                .query(Integer.class).optional().isPresent();
    }

    /** A new text is a new draft: earlier submission, decision and date no longer apply. */
    public void newVersion(UUID id, int version) {
        jdbc.sql("""
                UPDATE mkt_content_item SET current_version = :v, status = 'draft', scheduled_on = NULL, submitted_by = NULL,
                    decided_by = NULL, decided_at = NULL, decision_note = NULL, updated_at = current_timestamp WHERE id = :id""")
                .param("v", version).param("id", id).update();
    }

    public void submit(UUID id, String actor) {
        jdbc.sql("UPDATE mkt_content_item SET status = 'review_required', submitted_by = :a, updated_at = current_timestamp WHERE id = :id")
                .param("a", actor).param("id", id).update();
    }

    public void decide(UUID id, String status, String actor, String note) {
        jdbc.sql("""
                UPDATE mkt_content_item SET status = :s, decided_by = :a, decided_at = current_timestamp, decision_note = :n,
                    updated_at = current_timestamp WHERE id = :id""")
                .param("s", status).param("a", actor).param("n", note, Types.VARCHAR).param("id", id).update();
    }

    public void move(UUID id, String status, LocalDate scheduledOn) {
        jdbc.sql("UPDATE mkt_content_item SET status = :s, scheduled_on = :d, updated_at = current_timestamp WHERE id = :id")
                .param("s", status).param("d", scheduledOn, Types.DATE).param("id", id).update();
    }

    public void event(UUID id, String action, String from, String to, int version, String note, String actor) {
        jdbc.sql("""
                INSERT INTO mkt_content_event (item_id, action, from_status, to_status, version, note, actor)
                VALUES (:id, :action, :from, :to, :v, :note, :actor)""")
                .param("id", id).param("action", action).param("from", from, Types.VARCHAR).param("to", to).param("v", version)
                .param("note", note, Types.VARCHAR).param("actor", actor).update();
    }

    /** Whether this person wrote any version, created or submitted the item, or asked for the agent draft behind it. */
    public boolean isAuthor(UUID id, String actor) {
        return jdbc.sql("""
                SELECT EXISTS (SELECT 1 FROM mkt_content_version WHERE item_id = :id AND author = :a)
                    OR EXISTS (SELECT 1 FROM mkt_content_item i LEFT JOIN mkt_ai_agent_task t ON t.id = i.source_task_id
                               WHERE i.id = :id AND :a IN (i.created_by, i.submitted_by, t.requested_by))""")
                .param("id", id).param("a", actor).query(Boolean.class).single();
    }

    public Optional<ContentItem> find(UUID id) {
        return jdbc.sql(SELECT_ITEM + " WHERE i.id = :id").param("id", id).query((rs, n) -> item(rs)).optional();
    }

    public ControlPage<ContentItem> page(ContentFilter f, int limit, int offset) {
        long total = filtered("SELECT count(*) FROM mkt_content_item i JOIN mkt_content_version v ON v.item_id = i.id"
                + " AND v.version = i.current_version" + FILTER, f).query(Long.class).single();
        var items = filtered(SELECT_ITEM + FILTER + " ORDER BY i.updated_at DESC, i.id LIMIT :limit OFFSET :offset", f)
                .param("limit", limit).param("offset", offset).query((rs, n) -> item(rs)).list();
        return new ControlPage<>(total, items);
    }

    private JdbcClient.StatementSpec filtered(String sql, ContentFilter f) {
        return jdbc.sql(sql).param("type", f.type(), Types.VARCHAR).param("status", f.status(), Types.VARCHAR)
                .param("city", f.city(), Types.VARCHAR).param("service", f.service(), Types.VARCHAR)
                .param("campaign", f.campaignId(), Types.OTHER).param("from", f.scheduledFrom(), Types.DATE)
                .param("to", f.scheduledTo(), Types.DATE);
    }

    /** Approved or scheduled items of these types, at most 500, by name. */
    public List<ContentItem> approved(List<String> types) {
        return jdbc.sql(SELECT_ITEM + " WHERE i.status IN ('approved', 'scheduled') "
                        + "AND i.content_type = ANY (string_to_array(:types, ',')) ORDER BY v.name, i.id LIMIT 500")
                .param("types", String.join(",", types)).query((rs, n) -> item(rs)).list();
    }

    public ControlPage<ContentVersion> versions(UUID id, int limit, int offset) {
        long total = jdbc.sql("SELECT count(*) FROM mkt_content_version WHERE item_id = :id").param("id", id).query(Long.class).single();
        List<ContentVersion> items = jdbc.sql("""
                SELECT version, name, variants::text, array_to_string(cities, ','), array_to_string(services, ','), campaign_id,
                       author, created_at FROM mkt_content_version WHERE item_id = :id ORDER BY version DESC LIMIT :l OFFSET :o""")
                .param("id", id).param("l", limit).param("o", offset)
                .query((rs, n) -> new ContentVersion(rs.getInt(1), rs.getString(2), variants(rs.getString(3)), split(rs.getString(4)),
                        split(rs.getString(5)), rs.getObject(6, UUID.class), rs.getString(7), time(rs, 8))).list();
        return new ControlPage<>(total, items);
    }

    public ControlPage<ContentEvent> events(UUID id, int limit, int offset) {
        long total = jdbc.sql("SELECT count(*) FROM mkt_content_event WHERE item_id = :id").param("id", id).query(Long.class).single();
        List<ContentEvent> items = jdbc.sql("""
                SELECT action, from_status, to_status, version, note, actor, occurred_at FROM mkt_content_event
                WHERE item_id = :id ORDER BY id DESC LIMIT :l OFFSET :o""")
                .param("id", id).param("l", limit).param("o", offset)
                .query((rs, n) -> new ContentEvent(rs.getString(1), rs.getString(2), rs.getString(3), rs.getInt(4), rs.getString(5),
                        rs.getString(6), time(rs, 7))).list();
        return new ControlPage<>(total, items);
    }

    private ContentItem item(ResultSet rs) throws SQLException {
        return new ContentItem(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getInt(4), rs.getString(5),
                variants(rs.getString(6)), split(rs.getString(7)), split(rs.getString(8)), rs.getObject(9, UUID.class),
                rs.getObject(10, LocalDate.class), rs.getObject(11, UUID.class), rs.getString(12), time(rs, 13), time(rs, 14),
                rs.getString(15), rs.getString(16), time(rs, 17), rs.getString(18), false);
    }

    private Variants variants(String json) {
        return mapper.readValue(json, Variants.class);
    }

    private static List<String> split(String csv) {
        return csv == null || csv.isBlank() ? List.of() : List.of(csv.split(","));
    }

    private static String time(ResultSet rs, int column) throws SQLException {
        OffsetDateTime t = rs.getObject(column, OffsetDateTime.class);
        return t == null ? null : t.toString();
    }
}
