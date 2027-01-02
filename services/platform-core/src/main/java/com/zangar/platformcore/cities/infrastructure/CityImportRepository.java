package com.zangar.platformcore.cities.infrastructure;

import com.zangar.globaldata.Json;
import com.zangar.platformcore.cities.domain.City;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
@ConditionalOnProperty(name = "zangar.core.cities.enabled", havingValue = "true")
public class CityImportRepository {
    private final JdbcTemplate jdbc;

    CityImportRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** {@code previous} is null for a city the import created. */
    public record Item(UUID cityId, City.Details previous, int versionAfter) { }

    public void start(UUID id, String source, int rows, String checksum, String actor) {
        jdbc.update("INSERT INTO city_import (id, source, row_count, checksum, status, created_by) "
                + "VALUES (?, ?, ?, ?, 'APPLIED', ?)", id, source, rows, checksum, actor);
    }

    public void add(UUID importId, Item item) {
        jdbc.update("INSERT INTO city_import_item (import_id, city_id, previous, version_after) "
                + "VALUES (?, ?, ?::jsonb, ?)", importId, item.cityId(),
                item.previous() == null ? null : Json.MAPPER.writeValueAsString(item.previous()), item.versionAfter());
    }

    public Optional<String> status(UUID importId) {
        return jdbc.queryForList("SELECT status FROM city_import WHERE id = ?", String.class, importId).stream()
                .findFirst();
    }

    public List<Item> items(UUID importId) {
        return jdbc.query("SELECT city_id, previous::text, version_after FROM city_import_item WHERE import_id = ? "
                + "ORDER BY city_id", (rs, i) -> new Item(rs.getObject("city_id", UUID.class),
                        rs.getString("previous") == null ? null
                                : Json.MAPPER.readValue(rs.getString("previous"), City.Details.class),
                        rs.getInt("version_after")), importId);
    }

    public void rolledBack(UUID importId) {
        jdbc.update("UPDATE city_import SET status = 'ROLLED_BACK', rolled_back_at = current_timestamp "
                + "WHERE id = ?", importId);
    }
}
