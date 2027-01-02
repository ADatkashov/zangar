package com.zangar.beauty.clients.infrastructure;

import com.zangar.beauty.clients.domain.ClientBlock;
import com.zangar.beauty.shared.Shards;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

import java.time.OffsetDateTime;
import java.util.List;

/** The control_client_block flag. Global to the client: it lives on the primary shard whatever city they book in. */
@Repository
public class ClientBlockRepository {
    private final JdbcClient jdbc;
    private final Shards shards;

    ClientBlockRepository(JdbcClient jdbc, Shards shards) {
        this.jdbc = jdbc;
        this.shards = shards;
    }

    /** Safe on a request bound to a city shard: reads the primary. */
    public boolean isBlocked(String subject) {
        return shards.global().sql("SELECT EXISTS (SELECT 1 FROM control_client_block WHERE subject = :s)")
                .param("s", subject).query(Boolean.class).single();
    }

    /** Whether the person ever booked here, on any shard. */
    public boolean isKnownClient(String subject) {
        if (!shards.several()) {
            return booked(jdbc, subject);
        }
        return shards.codes().stream().anyMatch(code -> booked(shards.client(code), subject));
    }

    private static boolean booked(JdbcClient db, String subject) {
        return db.sql("SELECT EXISTS (SELECT 1 FROM appointment_request WHERE consumer_subject = :s)")
                .param("s", subject).query(Boolean.class).single();
    }

    /** Returns 0 when the client is already blocked. The writes below need a request routed to the primary. */
    public int insert(String subject, String reason, String blockedBy) {
        return jdbc.sql("INSERT INTO control_client_block (subject, reason, blocked_by) VALUES (:s, :r, :by) "
                        + "ON CONFLICT (subject) DO NOTHING")
                .param("s", subject).param("r", reason).param("by", blockedBy).update();
    }

    public int delete(String subject) {
        return jdbc.sql("DELETE FROM control_client_block WHERE subject = :s").param("s", subject).update();
    }

    public ClientBlock find(String subject) {
        return jdbc.sql(SELECT + " WHERE subject = :s").param("s", subject).query(ClientBlockRepository::row).single();
    }

    public long count() {
        return jdbc.sql("SELECT count(*) FROM control_client_block").query(Long.class).single();
    }

    public List<ClientBlock> page(int limit, long offset) {
        return jdbc.sql(SELECT + " ORDER BY blocked_at DESC, subject LIMIT :l OFFSET :o")
                .param("l", limit).param("o", offset).query(ClientBlockRepository::row).list();
    }

    private static final String SELECT = "SELECT subject, reason, blocked_at, blocked_by FROM control_client_block";

    private static ClientBlock row(java.sql.ResultSet rs, int i) throws java.sql.SQLException {
        return new ClientBlock(rs.getString(1), rs.getString(2),
                rs.getObject(3, OffsetDateTime.class), rs.getString(4));
    }
}
