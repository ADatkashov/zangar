package com.zangar.homeservices.catalog.infrastructure;

import com.zangar.homeservices.catalog.application.BannerViews.*;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.function.UnaryOperator;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The {@code home_banner} table as Control edits it. */
@Repository
public class BannerRepository {
    private static final String COLUMNS = """
            id, title_ru, title_kk, title_en, subtitle_ru, subtitle_kk, subtitle_en,
            cta_ru, cta_kk, cta_en, action_type, action_target, image_key IS NOT NULL,
            sort_order, active, array_to_string(cities, ','), created_at, starts_at, ends_at, campaign_id, image_key""";

    private final JdbcClient jdbc;

    BannerRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<String> campaignChannel(UUID campaignId) {
        return jdbc.sql("SELECT channel FROM mkt_campaign WHERE id = :id").param("id", campaignId).query(String.class).optional();
    }

    private static String iso(OffsetDateTime t) {
        return t == null ? null : t.toString();
    }

    private BannerView row(java.sql.ResultSet rs, UnaryOperator<String> imageUrl) throws java.sql.SQLException {
        OffsetDateTime created = rs.getObject("created_at", OffsetDateTime.class);
        return new BannerView(rs.getObject("id", UUID.class), rs.getString("title_ru"), rs.getString("title_kk"),
                rs.getString("title_en"), rs.getString("subtitle_ru"), rs.getString("subtitle_kk"),
                rs.getString("subtitle_en"), rs.getString("cta_ru"), rs.getString("cta_kk"), rs.getString("cta_en"),
                rs.getString("action_type"), rs.getObject("action_target", UUID.class), rs.getBoolean(13),
                rs.getInt("sort_order"), rs.getBoolean("active"), rs.getString(16),
                created == null ? null : created.toString(), iso(rs.getObject("starts_at", OffsetDateTime.class)),
                iso(rs.getObject("ends_at", OffsetDateTime.class)), rs.getObject("campaign_id", UUID.class),
                imageUrl.apply(rs.getString("image_key")));
    }

    public List<BannerView> list(UnaryOperator<String> imageUrl) {
        return jdbc.sql("SELECT " + COLUMNS + " FROM home_banner ORDER BY sort_order, created_at, id LIMIT 500")
                .query((rs, n) -> row(rs, imageUrl)).list();
    }

    public void insert(UUID id, BannerInput in) {
        jdbc.sql("""
                        INSERT INTO home_banner (id, title_ru, title_kk, title_en, subtitle_ru, subtitle_kk, subtitle_en,
                                                 cta_ru, cta_kk, cta_en, action_type, action_target, sort_order, active, cities,
                                                 starts_at, ends_at, campaign_id)
                        VALUES (:id, :tru, :tkk, :ten, :sru, :skk, :sen, :cru, :ckk, :cen, :at, :target, :sort, :active,
                                string_to_array(:cities, ','), :starts, :ends, :campaign)
                        """)
                .param("id", id)
                .param("tru", in.titleRu().strip()).param("tkk", in.titleKk().strip()).param("ten", in.titleEn().strip())
                .param("sru", in.subtitleRu()).param("skk", in.subtitleKk()).param("sen", in.subtitleEn())
                .param("cru", in.ctaRu().strip()).param("ckk", in.ctaKk().strip()).param("cen", in.ctaEn().strip())
                .param("at", in.actionType()).param("target", in.actionTarget())
                .param("sort", in.sortOrder()).param("active", in.active())
                .param("cities", in.cities() == null || in.cities().isEmpty() ? null : String.join(",", in.cities()))
                .param("starts", in.startsAt()).param("ends", in.endsAt()).param("campaign", in.campaignId())
                .update();
    }

    public int update(UUID id, BannerInput in) {
        return jdbc.sql("""
                        UPDATE home_banner SET title_ru = :tru, title_kk = :tkk, title_en = :ten,
                                               subtitle_ru = :sru, subtitle_kk = :skk, subtitle_en = :sen,
                                               cta_ru = :cru, cta_kk = :ckk, cta_en = :cen,
                                               action_type = :at, action_target = :target,
                                               sort_order = :sort, active = :active, cities = string_to_array(:cities, ','),
                                               starts_at = :starts, ends_at = :ends, campaign_id = :campaign
                        WHERE id = :id
                        """)
                .param("id", id)
                .param("tru", in.titleRu().strip()).param("tkk", in.titleKk().strip()).param("ten", in.titleEn().strip())
                .param("sru", in.subtitleRu()).param("skk", in.subtitleKk()).param("sen", in.subtitleEn())
                .param("cru", in.ctaRu().strip()).param("ckk", in.ctaKk().strip()).param("cen", in.ctaEn().strip())
                .param("at", in.actionType()).param("target", in.actionTarget())
                .param("sort", in.sortOrder()).param("active", in.active())
                .param("cities", in.cities() == null || in.cities().isEmpty() ? null : String.join(",", in.cities()))
                .param("starts", in.startsAt()).param("ends", in.endsAt()).param("campaign", in.campaignId())
                .update();
    }

    public BannerView one(UUID id, UnaryOperator<String> imageUrl) {
        return jdbc.sql("SELECT " + COLUMNS + " FROM home_banner WHERE id = :id")
                .param("id", id)
                .query((rs, n) -> row(rs, imageUrl)).single();
    }
}
