package com.zangar.beauty.salon.infrastructure;

import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Favorites of one consumer; every statement is scoped by the consumer subject. */
@Repository
public class FavoriteSalonRepository {
    private static final int MAX_FAVORITES = 200;

    private final JdbcClient jdbc;

    FavoriteSalonRepository(JdbcClient jdbc) {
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

    public List<UUID> list(String consumer) {
        return jdbc.sql("SELECT partner_id FROM consumer_favorite_salon WHERE consumer_subject = :consumer "
                        + "ORDER BY created_at DESC, partner_id LIMIT :limit")
                .param("consumer", consumer)
                .param("limit", MAX_FAVORITES)
                .query(UUID.class)
                .list();
    }
}
