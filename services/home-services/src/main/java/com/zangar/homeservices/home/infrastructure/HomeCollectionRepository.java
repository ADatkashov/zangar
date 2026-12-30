package com.zangar.homeservices.home.infrastructure;

import com.zangar.homeservices.home.application.HomeAdminViews.*;
import com.zangar.homeservices.shared.WireTime;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Curated collections as Control edits them. */
@Repository
public class HomeCollectionRepository {
    private final JdbcClient jdbc;

    HomeCollectionRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** All collections, or the one with {@code id}. */
    public List<CollectionView> list(UUID id) {
        return jdbc.sql("SELECT id, section, city, title_ru, title_kk, title_en, active, starts_at, ends_at, sort_order FROM home_collection"
                        + " WHERE CAST(:id AS uuid) IS NULL OR id = :id ORDER BY section, sort_order, created_at, id LIMIT 200")
                .param("id", id)
                .query((rs, i) -> new CollectionView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getString(6), rs.getBoolean(7), WireTime.isoOrNull(rs.getObject(8, OffsetDateTime.class)),
                        WireTime.isoOrNull(rs.getObject(9, OffsetDateTime.class)), rs.getInt(10), services(rs.getObject(1, UUID.class))))
                .list();
    }

    private List<ServiceRef> services(UUID collection) {
        return jdbc.sql("SELECT o.id, o.title, o.city, o.active FROM home_collection_item i JOIN service_offer o ON o.id = i.offer_id"
                        + " WHERE i.collection_id = :id ORDER BY i.position")
                .param("id", collection)
                .query((rs, i) -> new ServiceRef(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getBoolean(4))).list();
    }

    public List<String> serviceCities(List<UUID> ids) {
        if (ids.isEmpty()) return List.of();
        return jdbc.sql("SELECT city FROM service_offer WHERE id IN (:ids)").param("ids", ids).query(String.class).list();
    }

    public void insert(UUID id, CollectionInput in) {
        bind(jdbc.sql("INSERT INTO home_collection (id, section, city, title_ru, title_kk, title_en, active, starts_at, ends_at, sort_order)"
                + " VALUES (:id, :section, :city, :tru, :tkk, :ten, :active, :from, :to, :sort)"), id, in).update();
    }

    public boolean update(UUID id, CollectionInput in) {
        return bind(jdbc.sql("UPDATE home_collection SET section = :section, city = :city, title_ru = :tru, title_kk = :tkk, title_en = :ten,"
                + " active = :active, starts_at = :from, ends_at = :to, sort_order = :sort WHERE id = :id"), id, in).update() > 0;
    }

    private static JdbcClient.StatementSpec bind(JdbcClient.StatementSpec spec, UUID id, CollectionInput in) {
        return spec.param("id", id).param("section", in.section()).param("city", in.city()).param("tru", in.titleRu())
                .param("tkk", in.titleKk()).param("ten", in.titleEn()).param("active", in.active()).param("from", in.startsAt())
                .param("to", in.endsAt()).param("sort", in.sortOrder());
    }

    public void replaceServices(UUID id, List<UUID> services) {
        jdbc.sql("DELETE FROM home_collection_item WHERE collection_id = :id AND city_open(city_id)").param("id", id).update();
        for (int i = 0; i < services.size(); i++) {
            jdbc.sql("INSERT INTO home_collection_item (collection_id, offer_id, position) VALUES (:id, :o, :p)")
                    .param("id", id).param("o", services.get(i)).param("p", i + 1).update();
        }
    }
}
