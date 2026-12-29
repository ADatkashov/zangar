package com.zangar.dbrouting.registry;

import java.util.OptionalLong;
import java.util.UUID;
import javax.sql.DataSource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

/** Reads the platform database. Only the platform owner and orchestration tooling may use this. */
public final class JdbcRegistrySource implements RegistrySource {
    private final JdbcTemplate jdbc;
    private final TransactionTemplate consistentRead;

    public JdbcRegistrySource(DataSource platform) {
        this.jdbc = new JdbcTemplate(platform);
        this.jdbc.setQueryTimeout(5);
        this.consistentRead = new TransactionTemplate(new DataSourceTransactionManager(platform));
        this.consistentRead.setIsolationLevel(TransactionDefinition.ISOLATION_REPEATABLE_READ);
        this.consistentRead.setReadOnly(true);
    }

    @Override
    public RegistrySnapshot load() {
        return consistentRead.execute(tx -> new RegistrySnapshot(version(),
                jdbc.query("SELECT * FROM physical_shard ORDER BY code", (rs, i) -> new RegistrySnapshot.PhysicalShard(
                        rs.getObject("id", UUID.class), rs.getString("domain_code"), rs.getString("code"),
                        rs.getString("jdbc_url"), rs.getString("username_secret_ref"),
                        rs.getString("password_secret_ref"), rs.getInt("pool_max_size"),
                        ShardState.valueOf(rs.getString("state")))),
                jdbc.query("""
                        SELECT r.*, l.physical_shard_id FROM domain_city_route r
                        JOIN logical_shard l ON l.id = r.logical_shard_id ORDER BY r.domain_code, r.city_id""",
                        (rs, i) -> new RegistrySnapshot.Route(rs.getString("domain_code"),
                                rs.getObject("city_id", UUID.class), rs.getObject("logical_shard_id", UUID.class),
                                rs.getObject("physical_shard_id", UUID.class), rs.getLong("routing_version"),
                                ShardState.valueOf(rs.getString("state"))))));
    }

    @Override
    public OptionalLong currentVersion() {
        return OptionalLong.of(version());
    }

    private long version() {
        return jdbc.queryForObject("SELECT version FROM registry_version", Long.class);
    }
}
