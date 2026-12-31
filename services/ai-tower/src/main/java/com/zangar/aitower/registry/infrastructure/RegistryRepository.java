package com.zangar.aitower.registry.infrastructure;

import static com.zangar.aitower.shared.Db.array;
import static com.zangar.aitower.shared.Db.instant;
import static com.zangar.aitower.shared.Db.list;
import static com.zangar.aitower.shared.Db.ts;

import com.zangar.aitower.registry.domain.Agent;
import com.zangar.aitower.registry.domain.AgentState;
import com.zangar.aitower.security.Caller;
import com.zangar.aitower.security.RunnerTokens;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class RegistryRepository implements RunnerTokens {
    private final JdbcClient jdbc;

    RegistryRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Inserts a new agent; an existing one keeps its runtime, pause state and identity. */
    public void seed(Agent a) {
        jdbc.sql("""
                INSERT INTO agent (id, display_name, role, department, floor, manager_id, description, competencies, paths,
                                   tools, runtime)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT (id) DO UPDATE SET display_name = excluded.display_name, role = excluded.role,
                    department = excluded.department, floor = excluded.floor, manager_id = excluded.manager_id,
                    description = excluded.description, competencies = excluded.competencies, paths = excluded.paths
                """).params(a.id(), a.displayName(), a.role(), a.department(), a.floor(), a.managerId(), a.description(),
                array(a.competencies()), array(a.paths()), array(a.tools()), a.runtime()).update();
    }

    public List<Agent> agents() {
        return jdbc.sql("SELECT * FROM agent ORDER BY floor DESC, id").query((rs, i) -> agent(rs)).list();
    }

    public Optional<Agent> agent(String id) {
        return jdbc.sql("SELECT * FROM agent WHERE id = ?").param(id).query((rs, i) -> agent(rs)).optional();
    }

    public void setPaused(String id, boolean paused) {
        jdbc.sql("UPDATE agent SET paused = ? WHERE id = ?").params(paused, id).update();
    }

    public void setRuntime(String id, String runtime) {
        jdbc.sql("UPDATE agent SET runtime = ? WHERE id = ?").params(runtime, id).update();
    }

    public AgentState.Facts facts(String agentId) {
        return jdbc.sql("""
                SELECT (SELECT max(lease_until) FROM run WHERE agent_id = :a AND state IN ('CLAIMED', 'ACKNOWLEDGED')
                            AND lease_until > now()) AS live,
                       (SELECT max(last_seen_at) FROM principal WHERE revoked_at IS NULL AND :a = ANY (agent_ids)) AS seen,
                       (SELECT count(*) FROM run WHERE agent_id = :a AND session_id IS NOT NULL) AS confirmed,
                       o.source, o.observed_at
                FROM (SELECT 1) one LEFT JOIN LATERAL
                    (SELECT source, observed_at FROM observation WHERE subject = :a ORDER BY observed_at DESC LIMIT 1) o ON true
                """).param("a", agentId)
                .query((rs, i) -> new AgentState.Facts(instant(rs, "live"), instant(rs, "seen"), rs.getLong("confirmed"),
                        rs.getString("source"), instant(rs, "observed_at")))
                .single();
    }

    public UUID addRunner(String name, String tokenHash, List<String> agentIds, Instant now) {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO principal (id, name, token_hash, agent_ids, created_at) VALUES (?, ?, ?, ?, ?)")
                .params(id, name, tokenHash, array(agentIds), ts(now)).update();
        return id;
    }

    public boolean runnerExists(String name) {
        return jdbc.sql("SELECT count(*) FROM principal WHERE name = ?").param(name).query(Long.class).single() > 0;
    }

    public int revokeRunner(String name, Instant now) {
        return jdbc.sql("UPDATE principal SET revoked_at = ? WHERE name = ? AND revoked_at IS NULL").params(ts(now), name).update();
    }

    public void runnerSeen(UUID id, String runtimes, Instant now) {
        jdbc.sql("UPDATE principal SET last_seen_at = ?, runtimes = coalesce(?, runtimes) WHERE id = ?")
                .params(ts(now), runtimes, id).update();
    }

    @Override
    public Optional<Caller> byTokenHash(String tokenHash) {
        return jdbc.sql("SELECT id, name, agent_ids FROM principal WHERE token_hash = ? AND revoked_at IS NULL").param(tokenHash)
                .query((rs, i) -> new Caller(false, rs.getObject("id", UUID.class), rs.getString("name"), list(rs, "agent_ids")))
                .optional();
    }

    private static Agent agent(ResultSet rs) throws SQLException {
        return new Agent(rs.getString("id"), rs.getString("display_name"), rs.getString("role"), rs.getString("department"),
                rs.getInt("floor"), rs.getString("manager_id"), rs.getString("description"), list(rs, "competencies"),
                list(rs, "paths"), list(rs, "tools"), rs.getString("runtime"), rs.getBoolean("paused"),
                rs.getInt("instructions_version"));
    }
}
