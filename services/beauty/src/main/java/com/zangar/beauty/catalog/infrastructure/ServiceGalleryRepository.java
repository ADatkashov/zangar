package com.zangar.beauty.catalog.infrastructure;

import com.zangar.beauty.catalog.domain.GalleryView;
import com.zangar.beauty.media.domain.PhotoStorage;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class ServiceGalleryRepository {
    private final JdbcClient jdbc;
    private final PhotoStorage storage;

    ServiceGalleryRepository(JdbcClient jdbc, PhotoStorage storage) {
        this.jdbc = jdbc;
        this.storage = storage;
    }

    public List<GalleryView> list(UUID offerId) {
        return jdbc.sql("SELECT id, image_key, revision, sort_order, available FROM service_offer_image WHERE offer_id = :id ORDER BY sort_order, id")
                .param("id", offerId)
                .query((rs, i) -> new GalleryView(
                        rs.getObject("id", UUID.class), storage.viewUrlOrNull(rs.getString("image_key")),
                        rs.getString("revision"), rs.getInt("sort_order"), rs.getBoolean("available")))
                .list();
    }

    public void append(UUID offerId, String key, String revision) {
        jdbc.sql("""
                        INSERT INTO service_offer_image (id, offer_id, image_key, revision, sort_order)
                        SELECT :newId, :offer, :key, :revision, coalesce(max(sort_order) + 1, 0)
                        FROM service_offer_image WHERE offer_id = :offer
                        ON CONFLICT (offer_id, revision) DO NOTHING
                        """)
                .param("newId", UUID.randomUUID())
                .param("offer", offerId)
                .param("key", key)
                .param("revision", revision)
                .update();
    }

    /** Hides the image; returns the number of rows changed. */
    public int hide(UUID offerId, UUID imageId) {
        return jdbc.sql("UPDATE service_offer_image SET available = false WHERE id = :image AND offer_id = :offer")
                .param("image", imageId).param("offer", offerId).update();
    }
}
