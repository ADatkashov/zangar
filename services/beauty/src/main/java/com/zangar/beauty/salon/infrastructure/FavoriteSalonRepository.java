package com.zangar.beauty.salon.infrastructure;

import java.time.OffsetDateTime;
import com.zangar.beauty.shared.Shards;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Favorites of one consumer; every statement is scoped by the consumer subject. */
@Repository
public class FavoriteSalonRepository {
    public static final int MAX_FAVORITES = 200;

    private final Shards shards;
    private final JdbcClient jdbc;

    FavoriteSalonRepository(JdbcClient jdbc, Shards shards) {
        this.shards = shards;
        this.jdbc = jdbc;
    }

    public void add(String consumer, UUID partnerId) {
        jdbc.sql("INSERT INTO consumer_favorite_salon (consumer_subject, partner_id) VALUES (:consumer, :partner) "
                        + "ON CONFLICT DO NOTHING")
                .param("consumer", consumer).param("partner", partnerId).update();
    }

    public void remove(String consumer, UUID partnerId) {
        jdbc.sql("DELETE FROM consumer_favorite_salon WHERE consumer_subject = :consumer AND partner_id = :partner")
                .param("consumer", consumer).param("partner", partnerId).update();
    }

    public record Added(UUID partnerId, OffsetDateTime at) {}

    public List<Added> list(String consumer) {
        return jdbc.sql("SELECT partner_id, created_at FROM consumer_favorite_salon WHERE consumer_subject = :consumer "
                        + "AND NOT coalesce(city_id = ANY(CAST(:elsewhere AS uuid[])), false) "
                        + "ORDER BY created_at DESC, partner_id LIMIT :limit")
                .param("consumer", consumer)
                .param("elsewhere", shards.elsewhere())
                .param("limit", MAX_FAVORITES)
                .query((rs, i) -> new Added(rs.getObject(1, UUID.class), rs.getObject(2, OffsetDateTime.class)))
                .list();
    }
}
