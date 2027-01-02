package com.zangar.homeservices.globalsync.infrastructure;

import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.consumer.ProjectionHandler;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import tools.jackson.databind.JsonNode;

/** The platform's companies and which domain profiles belong to each. Home's partners stay the source of truth. */
public final class CompanyProjection implements ProjectionHandler {
    @Override
    public String stream() {
        return "companies";
    }

    @Override
    public void upsert(Envelope state, JdbcTemplate jdbc) {
        JsonNode p = state.payload();
        jdbc.update("""
                INSERT INTO global_company (id, status, name, merged_into, profiles) VALUES (?, ?, ?, ?, ?::jsonb)
                ON CONFLICT (id) DO UPDATE SET status = excluded.status, name = excluded.name,
                    merged_into = excluded.merged_into, profiles = excluded.profiles""",
                UUID.fromString(state.aggregateId()), p.path("status").asString(),
                p.hasNonNull("name") ? p.get("name").asString() : null,
                p.hasNonNull("mergedInto") ? UUID.fromString(p.get("mergedInto").asString()) : null,
                p.has("profiles") ? p.get("profiles").toString() : "[]");
    }

    @Override
    public void remove(String aggregateType, String aggregateId, JdbcTemplate jdbc) {
        jdbc.update("DELETE FROM global_company WHERE id = ?", UUID.fromString(aggregateId));
    }
}
