package com.zangar.homeservices.config;

import com.zangar.dbrouting.domain.DomainRouting;
import com.zangar.dbrouting.domain.ShardInfrastructure;
import com.zangar.dbrouting.metrics.RoutingMetrics;
import com.zangar.dbrouting.routing.ShardPools;
import java.nio.file.Path;
import java.time.Clock;
import java.time.Duration;
import org.springframework.jdbc.datasource.AbstractDataSource;
import org.springframework.boot.jdbc.health.DataSourceHealthIndicator;
import org.springframework.boot.health.contributor.HealthIndicator;
import java.sql.SQLException;
import java.sql.Connection;
import javax.sql.DataSource;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.boot.flyway.autoconfigure.FlywayMigrationStrategy;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Profile;
import org.springframework.core.env.Environment;

/**
 * Shard routing (ADR-024), OFF unless {@code zangar.routing.enabled=true}. Without it nothing here exists and the
 * service uses {@code spring.datasource} as before. With it the database comes from the signed registry snapshot,
 * whose secret references are read from the process environment.
 */
@Configuration(proxyBeanMethods = false)
@ConditionalOnProperty(name = "zangar.routing.enabled", havingValue = "true")
class RoutingConfiguration {
    private static final String DOMAIN = "home";

    /** The migration job connects with its own credentials and needs no snapshot. */
    @Bean
    @Profile("!migrate")
    DomainRouting domainRouting(Environment environment, Clock clock,
                                @Value("${zangar.routing.snapshot-file}") String snapshotFile,
                                @Value("${zangar.routing.signing-key}") String signingKey,
                                @Value("${zangar.routing.refresh}") Duration refresh,
                                @Value("${zangar.routing.max-staleness}") Duration maxStaleness,
                                @Value("${zangar.routing.shard:}") String shard,
                                @Value("${zangar.routing.primary-shard:}") String primaryShard) {
        var settings = new DomainRouting.Settings(DOMAIN, snapshotFile.isBlank() ? null : Path.of(snapshotFile),
                signingKey, refresh, maxStaleness, ShardPools.Settings.defaults(), shard,
                primaryShard);
        return DomainRouting.open(settings, reference -> {
            String value = reference.startsWith("env:") ? environment.getProperty(reference.substring(4)) : null;
            if (value == null || value.isEmpty()) {
                throw new IllegalStateException("secret reference is not set: " + reference);
            }
            return value;
        }, clock);
    }

    @Bean
    @Profile("!migrate")
    DataSource dataSource(DomainRouting routing) {
        return routing.dataSource();
    }

    /** Bound to the meter registry by Spring Boot (docs/database/MONITORING.md). */
    @Bean
    @Profile("!migrate")
    RoutingMetrics routingMetrics(DomainRouting routing, Clock clock,
                                  @Value("${zangar.routing.metrics-interval:PT60S}") Duration interval) {
        RoutingMetrics metrics = new RoutingMetrics(routing, clock);
        metrics.start(interval);
        return metrics;
    }

    /**
     * The database health of the primary shard. With several shards there is no default connection for the standard
     * check to use; another shard being down fails only the requests that need it.
     */
    @Bean("dbHealthContributor")
    @Profile("!migrate")
    HealthIndicator databaseHealth(DomainRouting routing) {
        return new DataSourceHealthIndicator(new AbstractDataSource() {
            @Override
            public Connection getConnection() throws SQLException {
                return (routing.sharded() ? routing.sideDataSource(routing.primaryShard()) : routing.dataSource())
                        .getConnection();
            }

            @Override
            public Connection getConnection(String username, String password) throws SQLException {
                throw new SQLException("explicit credentials are not supported");
            }
        });
    }

    /** Where Flyway runs, the database also gets the shard's fence tables and domain identity. */
    @Bean
    FlywayMigrationStrategy shardMigration() {
        return flyway -> {
            flyway.migrate();
            ShardInfrastructure.install(flyway.getConfiguration().getDataSource(), DOMAIN);
        };
    }
}
