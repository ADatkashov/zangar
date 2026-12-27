package com.zangar.homeservices.geo.infrastructure;

import com.zangar.homeservices.geo.application.control.ControlGeoDtos.District;
import com.zangar.homeservices.geo.application.control.ControlGeoDtos.DistrictInput;
import com.zangar.homeservices.web.ControlAudit;
import com.zangar.homeservices.web.ControlQuery;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Repository;

/** Cities' existence and the districts of a city. */
@Repository
public class GeoDistrictRepository {
    private final JdbcClient jdbc;

    GeoDistrictRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public boolean cityExists(String city) {
        return jdbc.sql("SELECT count(*) FROM city WHERE slug = :c").param("c", city).query(Long.class).single() != 0;
    }

    public List<District> list(String city) {
        return jdbc.sql("SELECT id, city_slug, name_ru, name_kk, name_en, active FROM geo_district WHERE (CAST(:c AS text) IS NULL OR city_slug = :c) "
                        + "ORDER BY city_slug, lower(name_ru), id LIMIT 500").param("c", ControlQuery.blankToNull(city))
                .query((rs, n) -> new District(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getBoolean(6))).list();
    }

    public void insert(UUID id, DistrictInput in) {
        jdbc.sql("INSERT INTO geo_district(id, city_slug, name_ru, name_kk, name_en, active) VALUES (:id, :c, :ru, :kk, :en, :a)")
                .param("id", id).param("c", in.city()).param("ru", in.nameRu().strip()).param("kk", in.nameKk().strip())
                .param("en", in.nameEn().strip()).param("a", in.active() == null || in.active()).update();
    }

    public int update(UUID id, DistrictInput in) {
        return jdbc.sql("UPDATE geo_district SET name_ru = :ru, name_kk = :kk, name_en = :en, active = coalesce(:a, active) WHERE id = :id AND city_slug = :c")
                .param("id", id).param("c", in.city()).param("ru", in.nameRu().strip()).param("kk", in.nameKk().strip())
                .param("en", in.nameEn().strip()).param("a", in.active()).update();
    }

    public District get(UUID id) {
        return jdbc.sql("SELECT id, city_slug, name_ru, name_kk, name_en, active FROM geo_district WHERE id = :id").param("id", id)
                .query((rs, n) -> new District(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getBoolean(6))).single();
    }

    public void audit(Jwt actor, String action, Object resource) {
        ControlAudit.record(jdbc, actor, action, resource);
    }
}
