package com.zangar.platformcore.companies.infrastructure;

import com.zangar.globaldata.Json;
import com.zangar.platformcore.companies.domain.ProfileData;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
@ConditionalOnProperty(name = "zangar.core.companies.enabled", havingValue = "true")
public class CompanyImportRepository {
    private final JdbcTemplate jdbc;

    CompanyImportRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public record Item(UUID profileId, boolean created, ProfileData previous, int versionAfter) { }

    public record Batch(String source, String status) { }

    public void start(UUID id, String source, int rows, String checksum, String actor) {
        jdbc.update("INSERT INTO company_import (id, source, row_count, checksum, status, created_by) "
                + "VALUES (?, ?, ?, ?, 'APPLIED', ?)", id, source, rows, checksum, actor);
    }

    public void add(UUID importId, String domain, Item item) {
        jdbc.update("INSERT INTO company_import_item (import_id, domain, profile_id, created, previous, "
                + "version_after) VALUES (?, ?, ?, ?, ?::jsonb, ?)", importId, domain, item.profileId(),
                item.created(), item.previous() == null ? null : Json.MAPPER.writeValueAsString(item.previous()),
                item.versionAfter());
    }

    public Optional<Batch> find(UUID importId) {
        return jdbc.query("SELECT source, status FROM company_import WHERE id = ?",
                (rs, i) -> new Batch(rs.getString("source"), rs.getString("status")), importId).stream().findFirst();
    }

    public List<Item> items(UUID importId) {
        return jdbc.query("SELECT profile_id, created, previous::text, version_after FROM company_import_item "
                + "WHERE import_id = ? ORDER BY profile_id", (rs, i) -> new Item(
                        rs.getObject("profile_id", UUID.class), rs.getBoolean("created"),
                        rs.getString("previous") == null ? null
                                : Json.MAPPER.readValue(rs.getString("previous"), ProfileData.class),
                        rs.getInt("version_after")), importId);
    }

    public void rolledBack(UUID importId) {
        jdbc.update("UPDATE company_import SET status = 'ROLLED_BACK', rolled_back_at = current_timestamp "
                + "WHERE id = ?", importId);
    }

    /** Erasure reaches the values kept for rollback too. */
    public void forget(String domain, UUID profileId) {
        jdbc.update("UPDATE company_import_item SET previous = NULL WHERE domain = ? AND profile_id = ?", domain,
                profileId);
    }

    /** Removes one person from the values kept for rollback. */
    public void forgetSubject(String subject) {
        jdbc.update("""
                UPDATE company_import_item SET previous = jsonb_set(previous, '{members}', (previous -> 'members') - ?)
                WHERE previous -> 'members' @> to_jsonb(?::text)""", subject, subject);
    }
}
