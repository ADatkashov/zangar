package com.zangar.homeservices.globalsync.infrastructure;

import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.consumer.ProjectionHandler;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import tools.jackson.databind.JsonNode;

/** The platform's cities. The local {@code city} table stays in use until a cutover; the two are compared. */
public final class CityProjection implements ProjectionHandler {
    @Override
    public String stream() {
        return "cities";
    }

    @Override
    public void upsert(Envelope state, JdbcTemplate jdbc) {
        JsonNode p = state.payload();
        jdbc.update("""
                INSERT INTO global_city (id, slug, name_ru, name_kk, name_en, time_zone, active)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT (id) DO UPDATE SET slug = excluded.slug, name_ru = excluded.name_ru,
                    name_kk = excluded.name_kk, name_en = excluded.name_en, time_zone = excluded.time_zone,
                    active = excluded.active""",
                UUID.fromString(state.aggregateId()), p.path("slug").asString(), p.path("nameRu").asString(),
                p.path("nameKk").asString(), p.path("nameEn").asString(), p.path("timeZone").asString(),
                p.path("active").asBoolean());
    }

    @Override
    public void remove(String aggregateType, String aggregateId, JdbcTemplate jdbc) {
        jdbc.update("DELETE FROM global_city WHERE id = ?", UUID.fromString(aggregateId));
    }
}
