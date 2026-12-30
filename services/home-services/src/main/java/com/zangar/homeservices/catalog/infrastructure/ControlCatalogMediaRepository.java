package com.zangar.homeservices.catalog.infrastructure;

import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Control-owned catalog flags and images. */
@Repository
public class ControlCatalogMediaRepository {
    private final JdbcClient jdbc;

    ControlCatalogMediaRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public boolean bannerExists(UUID id) {
        return jdbc.sql("SELECT count(*) FROM home_banner WHERE id = :id").param("id", id).query(Long.class).single() != 0;
    }

    public void setBannerImage(UUID id, String key) {
        jdbc.sql("UPDATE home_banner SET image_key = :k WHERE id = :id").param("k", key).param("id", id).update();
    }

    public boolean categoryExists(UUID id) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM service_category WHERE id = :id)")
                .param("id", id).query(Boolean.class).single();
    }

    public void setCategoryImage(UUID id, String key) {
        jdbc.sql("UPDATE service_category SET image_key = :key WHERE id = :id")
                .param("key", key).param("id", id).update();
    }

    public int setFeatured(UUID id, Boolean featured) {
        return jdbc.sql("UPDATE service_offer SET featured = :f WHERE id = :id").param("f", featured).param("id", id).update();
    }

    public int setVerified(UUID id, Boolean verified) {
        return jdbc.sql("UPDATE specialist SET verified = :v WHERE id = :id").param("v", verified).param("id", id).update();
    }

    /** The current flag, with the row locked until the change is committed; empty when there is no such specialist. */
    public java.util.Optional<Boolean> restricted(UUID id) {
        return jdbc.sql("SELECT restricted FROM specialist WHERE id = :id FOR UPDATE").param("id", id).query(Boolean.class).optional();
    }

    public java.util.Optional<UUID> specialistOf(String account) {
        return jdbc.sql("SELECT id FROM specialist WHERE subject = :s").param("s", account).query(UUID.class).optional();
    }

    /** 0 when the specialist is not here or the city was moved away. */
    public int release(UUID id) {
        return jdbc.sql("UPDATE specialist SET restricted = false WHERE id = :id AND city_open(city_id)").param("id", id).update();
    }

    public int setRestricted(UUID id, Boolean restricted) {
        return jdbc.sql("UPDATE specialist SET restricted = :r WHERE id = :id").param("r", restricted).param("id", id).update();
    }
}
