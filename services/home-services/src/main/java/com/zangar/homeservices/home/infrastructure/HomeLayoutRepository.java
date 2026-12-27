package com.zangar.homeservices.home.infrastructure;

import com.zangar.homeservices.home.application.HomeAdminViews.*;
import com.zangar.homeservices.shared.WireTime;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The block layout as Control edits it. */
@Repository
public class HomeLayoutRepository {
    private final JdbcClient jdbc;

    HomeLayoutRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public boolean cityExists(String slug) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :c)").param("c", slug).query(Boolean.class).single();
    }

    public boolean overridden(String city) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM home_section WHERE city = :c)").param("c", city).query(Boolean.class).single();
    }

    /** {@code scope} is a city, or empty for the common layout. */
    public List<SectionView> sections(String scope) {
        return jdbc.sql("SELECT section_key, enabled, item_limit, starts_at, ends_at FROM home_section WHERE coalesce(city, '') = :s"
                        + " ORDER BY position, section_key")
                .param("s", scope)
                .query((rs, i) -> new SectionView(rs.getString(1), rs.getBoolean(2), rs.getInt(3),
                        WireTime.isoOrNull(rs.getObject(4, OffsetDateTime.class)), WireTime.isoOrNull(rs.getObject(5, OffsetDateTime.class))))
                .list();
    }

    /** Serializes concurrent saves of the layouts, so that one scope never ends with rows of two saves. */
    public void lock() {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtext('home_section'))").query((rs, i) -> 0).list();
    }

    public void delete(String scope) {
        jdbc.sql("DELETE FROM home_section WHERE coalesce(city, '') = :s").param("s", scope).update();
    }

    public void insert(String city, int position, SectionSetting s, String actor) {
        jdbc.sql("INSERT INTO home_section (city, section_key, enabled, position, item_limit, starts_at, ends_at, updated_by)"
                        + " VALUES (:city, :key, :enabled, :position, :limit, :from, :to, :by)")
                .param("city", city).param("key", s.key()).param("enabled", s.enabled()).param("position", position)
                .param("limit", s.limit()).param("from", s.startsAt()).param("to", s.endsAt()).param("by", actor).update();
    }
}
