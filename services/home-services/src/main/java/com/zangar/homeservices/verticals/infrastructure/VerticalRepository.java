package com.zangar.homeservices.verticals.infrastructure;

import com.zangar.homeservices.verticals.application.VerticalViews.*;
import com.zangar.homeservices.shared.WireTime;
import java.sql.Array;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class VerticalRepository {
    private final JdbcClient jdbc;

    VerticalRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** @param language one of the validated fixed set ru, kk, en */
    public List<Vertical> offered(String city, String language) {
        return jdbc.sql("SELECT v.code, v.title_" + language + ", v.subtitle_" + language + ", v.icon FROM vertical v WHERE v.enabled"
                        + " AND (NOT EXISTS (SELECT 1 FROM vertical_city c WHERE c.code = v.code)"
                        + " OR EXISTS (SELECT 1 FROM vertical_city c WHERE c.code = v.code AND c.city = :city))"
                        + " ORDER BY v.sort_order, v.code")
                .param("city", city)
                .query((rs, n) -> new Vertical(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4))).list();
    }

    /** Every vertical, or only the one with this code. */
    public List<VerticalSettings> settings(String code) {
        return jdbc.sql("""
                SELECT v.code, v.enabled, v.sort_order,
                       ARRAY(SELECT c.city FROM vertical_city c WHERE c.code = v.code ORDER BY c.city) AS cities,
                       v.title_ru, v.title_kk, v.title_en, v.subtitle_ru, v.subtitle_kk, v.subtitle_en, v.icon, v.updated_at
                FROM vertical v WHERE CAST(:code AS text) IS NULL OR v.code = :code ORDER BY v.sort_order, v.code""")
                .param("code", code)
                .query((rs, n) -> {
                    Array cities = rs.getArray("cities");
                    return new VerticalSettings(rs.getString("code"), rs.getBoolean("enabled"), rs.getInt("sort_order"),
                            List.of((String[]) cities.getArray()), rs.getString("title_ru"), rs.getString("title_kk"),
                            rs.getString("title_en"), rs.getString("subtitle_ru"), rs.getString("subtitle_kk"),
                            rs.getString("subtitle_en"), rs.getString("icon"),
                            WireTime.iso(rs.getObject("updated_at", OffsetDateTime.class)));
                }).list();
    }

    /** Locks the row so concurrent saves cannot mix their city lists; false when the code is unknown. */
    public boolean lock(String code) {
        return jdbc.sql("SELECT code FROM vertical WHERE code = :code FOR UPDATE").param("code", code)
                .query(String.class).optional().isPresent();
    }

    public void update(String code, VerticalInput in, String actor) {
        jdbc.sql("""
                UPDATE vertical SET enabled = :enabled, sort_order = :sort, title_ru = :tru, title_kk = :tkk, title_en = :ten,
                       subtitle_ru = :sru, subtitle_kk = :skk, subtitle_en = :sen, icon = :icon,
                       updated_at = current_timestamp, updated_by = :actor
                WHERE code = :code""")
                .param("code", code).param("enabled", in.enabled()).param("sort", in.sortOrder())
                .param("tru", in.titleRu().strip()).param("tkk", in.titleKk().strip()).param("ten", in.titleEn().strip())
                .param("sru", in.subtitleRu().strip()).param("skk", in.subtitleKk().strip()).param("sen", in.subtitleEn().strip())
                .param("icon", in.icon()).param("actor", actor).update();
    }

    public void replaceCities(String code, List<String> cities) {
        jdbc.sql("DELETE FROM vertical_city WHERE code = :code").param("code", code).update();
        for (String city : cities) {
            jdbc.sql("INSERT INTO vertical_city(code, city) VALUES (:code, :city)").param("code", code).param("city", city).update();
        }
    }

    public boolean activeCity(String slug) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :c AND active)").param("c", slug).query(Boolean.class).single();
    }

    public boolean cityExists(String slug) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :c)").param("c", slug).query(Boolean.class).single();
    }
}
