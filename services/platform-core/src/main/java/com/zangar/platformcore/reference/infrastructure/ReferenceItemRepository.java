package com.zangar.platformcore.reference.infrastructure;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
public class ReferenceItemRepository {
    private final JdbcTemplate jdbc;

    ReferenceItemRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** A null label marks an erased item. */
    public void save(String itemId, String label) {
        jdbc.update("INSERT INTO reference_item (item_id, label) VALUES (?, ?) ON CONFLICT (item_id) "
                + "DO UPDATE SET label = excluded.label, updated_at = current_timestamp", itemId, label);
    }
}
