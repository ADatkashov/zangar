package com.zangar.homeservices.home.infrastructure;

import com.zangar.homeservices.home.application.HomeRows.*;
import com.zangar.homeservices.home.domain.HomeRules;
import java.time.OffsetDateTime;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The reads and writes that belong to one customer. */
@Repository
public class HomeViewerRepository {
    private final JdbcClient jdbc;

    HomeViewerRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public long unread(String me) {
        return jdbc.sql("""
                SELECT count(*) FROM booking_event e JOIN booking_request b ON b.id = e.booking_id
                WHERE b.consumer_subject = :s AND e.actor_role <> 'consumer'
                  AND NOT EXISTS(SELECT 1 FROM notification_seen WHERE subject=:s AND app='client' AND event_id=e.id)
                  AND e.id > coalesce((SELECT last_read_event_id FROM notification_cursor WHERE subject = :s AND app='client'), 0)""")
                .param("s", me).query(Long.class).single();
    }

    public Set<UUID> favorites(String me) {
        return new HashSet<>(jdbc.sql("SELECT offer_id FROM user_favorite WHERE subject = :s").param("s", me).query(UUID.class).list());
    }

    public Set<UUID> favoriteMasters(String me) {
        return new HashSet<>(jdbc.sql("SELECT specialist_id FROM user_favorite_master WHERE subject = :s").param("s", me).query(UUID.class).list());
    }

    /** The marked masters, newest mark first. */
    public java.util.List<UUID> markedMastersNewestFirst(String me) {
        return jdbc.sql("SELECT specialist_id FROM user_favorite_master WHERE subject = :s ORDER BY created_at DESC, specialist_id")
                .param("s", me).query(UUID.class).list();
    }

    public void favoriteMaster(String me, UUID id, boolean favorite) {
        jdbc.sql(favorite ? "INSERT INTO user_favorite_master (subject, specialist_id) VALUES (:s, :id) ON CONFLICT DO NOTHING"
                : "DELETE FROM user_favorite_master WHERE subject = :s AND specialist_id = :id").param("s", me).param("id", id).update();
    }

    public boolean masterExists(UUID id) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM specialist WHERE id = :id AND active AND NOT restricted)")
                .param("id", id).query(Boolean.class).single();
    }

    public List<CardRow> recent(String me, String city, String l, int limit, long offset) {
        return jdbc.sql("SELECT " + HomeSql.columns(l) + HomeSql.FROM + " JOIN user_service_view v ON v.offer_id = o.id AND v.subject = :s"
                + " WHERE " + HomeSql.VISIBLE + " ORDER BY v.viewed_at DESC, o.id LIMIT :n OFFSET :off")
                .param("s", me).param("c", city).param("n", limit).param("off", offset).query(HomeSql::card).list();
    }

    /** The given services that are still bookable in the city, in no particular order. */
    public List<CardRow> byIds(List<UUID> ids, String city, String l) {
        if (ids.isEmpty()) return List.of();
        return jdbc.sql("SELECT " + HomeSql.columns(l) + HomeSql.FROM + " WHERE " + HomeSql.VISIBLE + " AND o.id IN (:ids)")
                .param("c", city).param("ids", ids).query(HomeSql::card).list();
    }

    /** The latest completed order of each service the customer can order again in this city. */
    public List<RepeatRow> repeat(String me, String city, String l, int limit) {
        return jdbc.sql("SELECT * FROM (SELECT DISTINCT ON (o.id) b.id AS order_id, o.id AS service_id, " + HomeSql.title(l) + " AS title,"
                + " coalesce(b.slot_start, b.created_at) AS ordered_at, c.icon_key"
                + " FROM booking_request b JOIN service_offer o ON o.id = b.offer_id LEFT JOIN service_category c ON c.id = o.category_id"
                + " WHERE b.consumer_subject = :s AND b.status = 'completed' AND " + HomeSql.VISIBLE
                + " ORDER BY o.id, coalesce(b.slot_start, b.created_at) DESC) t ORDER BY ordered_at DESC, order_id LIMIT :n")
                .param("s", me).param("c", city).param("n", limit)
                .query((rs, i) -> new RepeatRow(rs.getObject("order_id", UUID.class), rs.getObject("service_id", UUID.class), rs.getString("title"),
                        rs.getObject("ordered_at", OffsetDateTime.class), rs.getString("icon_key"))).list();
    }

    public boolean serviceVisible(UUID id) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM service_offer WHERE id = :id AND active AND moderation_state = 'approved')")
                .param("id", id).query(Boolean.class).single();
    }

    public void recordView(String me, UUID offer) {
        jdbc.sql("INSERT INTO user_service_view (subject, offer_id) VALUES (:s, :o)"
                + " ON CONFLICT (subject, offer_id) DO UPDATE SET viewed_at = current_timestamp").param("s", me).param("o", offer).update();
        jdbc.sql("DELETE FROM user_service_view WHERE subject = :s AND offer_id IN (SELECT offer_id FROM user_service_view"
                + " WHERE subject = :s AND city_open(city_id) ORDER BY viewed_at DESC, offer_id OFFSET :keep)").param("s", me).param("keep", HomeRules.VIEW_HISTORY).update();
    }
}
