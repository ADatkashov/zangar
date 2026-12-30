package com.zangar.beauty.global.infrastructure;

import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.consumer.ProjectionHandler;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;

/** The city registry, reduced to what a salon is validated against. */
public class CityProjection implements ProjectionHandler {
    public static final String STREAM = "cities";

    @Override
    public String stream() {
        return STREAM;
    }

    @Override
    public void upsert(Envelope state, JdbcTemplate jdbc) {
        var city = state.payload();
        String slug = city.required("slug").asString();
        jdbc.update("DELETE FROM global_city WHERE slug = ? AND id <> ?", slug, UUID.fromString(state.aggregateId()));
        jdbc.update("""
                INSERT INTO global_city (id, slug, time_zone, active) VALUES (?, ?, ?, ?)
                ON CONFLICT (id) DO UPDATE SET slug = excluded.slug, time_zone = excluded.time_zone,
                    active = excluded.active""", UUID.fromString(state.aggregateId()), slug,
                city.required("timeZone").asString(), city.required("active").asBoolean());
    }

    @Override
    public void remove(String aggregateType, String aggregateId, JdbcTemplate jdbc) {
        jdbc.update("DELETE FROM global_city WHERE id = ?", UUID.fromString(aggregateId));
    }
}
