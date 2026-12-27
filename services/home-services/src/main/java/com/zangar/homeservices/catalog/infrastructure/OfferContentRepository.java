package com.zangar.homeservices.catalog.infrastructure;

import com.zangar.homeservices.catalog.application.PartnerContent.GalleryView;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.function.UnaryOperator;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** What a partner maintains on its service: cover, gallery, texts, included works and linked specialists. */
@Repository
public class OfferContentRepository {
    private final JdbcClient jdbc;

    OfferContentRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<UUID> partnerOf(String subject) {
        return jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", subject).query(UUID.class).optional();
    }

    public boolean ownsOffer(UUID partner, UUID offer) {
        return jdbc.sql("SELECT count(*) FROM service_offer WHERE id = :o AND partner_id = :p").param("o", offer).param("p", partner).query(Long.class).single() > 0;
    }

    public boolean ownsSpecialist(UUID partner, UUID specialist) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM specialist WHERE id = :s AND partner_id = :p)").param("s", specialist).param("p", partner).query(Boolean.class).single();
    }

    public void setCover(UUID id, String key) {
        jdbc.sql("UPDATE service_offer SET image_key = :k WHERE id = :id").param("k", key).param("id", id).update();
    }

    public List<GalleryView> gallery(UUID id, UnaryOperator<String> imageUrl) {
        return jdbc.sql("SELECT id, image_key, revision, sort_order, available FROM service_offer_image WHERE offer_id = :o ORDER BY sort_order, id")
                .param("o", id)
                .query((rs, i) -> new GalleryView(rs.getObject(1, UUID.class), imageUrl.apply(rs.getString(2)), rs.getString(3), rs.getInt(4), rs.getBoolean(5))).list();
    }

    public int hideImage(UUID id, UUID imageId) {
        return jdbc.sql("UPDATE service_offer_image SET available = false WHERE id = :i AND offer_id = :o")
                .param("i", imageId).param("o", id).update();
    }

    public void addImage(UUID id, String key, String revision) {
        jdbc.sql("INSERT INTO service_offer_image (id, offer_id, image_key, revision, sort_order)"
                        + " SELECT :id, :o, :k, :r, coalesce(max(sort_order) + 1, 0) FROM service_offer_image WHERE offer_id = :o"
                        + " ON CONFLICT (offer_id, revision) DO NOTHING")
                .param("id", UUID.randomUUID()).param("o", id).param("k", key).param("r", revision).update();
    }

    public void setContent(UUID id, String titleKk, String titleEn, String summaryKk, String summaryEn, String priceType, Integer warrantyMonths) {
        jdbc.sql("UPDATE service_offer SET title_kk = :tk, title_en = :te, summary_kk = :sk, summary_en = :se, price_type = :pt, warranty_months = :w, content_managed = true WHERE id = :id")
                .param("tk", titleKk).param("te", titleEn)
                .param("sk", summaryKk).param("se", summaryEn)
                .param("pt", priceType).param("w", warrantyMonths).param("id", id).update();
    }

    public List<UUID> activeWorkIds(UUID id) {
        return jdbc.sql("SELECT id FROM offer_work WHERE offer_id = :o AND active ORDER BY sort_order").param("o", id).query(UUID.class).list();
    }

    public void updateWork(UUID workId, String titleRu, String titleKk, String titleEn) {
        jdbc.sql("UPDATE offer_work SET title_ru = :r, title_kk = :k, title_en = :e WHERE id = :id")
                        .param("r", titleRu).param("k", titleKk).param("e", titleEn).param("id", workId).update();
    }

    public void insertWork(UUID id, String titleRu, String titleKk, String titleEn, int order) {
        jdbc.sql("INSERT INTO offer_work (id, offer_id, title_ru, title_kk, title_en, sort_order) VALUES (:id, :o, :r, :k, :e, :n)")
                        .param("id", UUID.randomUUID()).param("o", id).param("r", titleRu)
                        .param("k", titleKk).param("e", titleEn).param("n", order).update();
    }

    public void deactivateWork(UUID workId) {
        jdbc.sql("UPDATE offer_work SET active = false WHERE id = :id").param("id", workId).update();
    }

    public void linkSpecialist(UUID id, UUID specialistId) {
        jdbc.sql("INSERT INTO offer_specialist (offer_id, specialist_id) VALUES (:o, :s) ON CONFLICT (offer_id, specialist_id) DO UPDATE SET active = true")
                .param("o", id).param("s", specialistId).update();
    }

    public void unlinkSpecialist(UUID id, UUID specialistId) {
        jdbc.sql("UPDATE offer_specialist SET active = false WHERE offer_id = :o AND specialist_id = :s").param("o", id).param("s", specialistId).update();
    }

    public void setSpecialistProfile(UUID id, String specialtyRu, String specialtyKk, String specialtyEn, Integer experienceYears) {
        jdbc.sql("UPDATE specialist SET specialty_ru = :r, specialty_kk = :k, specialty_en = :e, experience_years = :y WHERE id = :id")
                .param("r", specialtyRu).param("k", specialtyKk).param("e", specialtyEn)
                .param("y", experienceYears).param("id", id).update();
    }

    public void setSpecialistPhoto(UUID id, String key) {
        jdbc.sql("UPDATE specialist SET photo_key = :k WHERE id = :id").param("k", key).param("id", id).update();
    }
}
